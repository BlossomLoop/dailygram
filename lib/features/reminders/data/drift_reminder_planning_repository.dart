import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:drift/drift.dart';

final class DriftReminderPlanningRepository
    implements ReminderPlanningRepository {
  const DriftReminderPlanningRepository(this._database);

  final AppDatabase _database;

  @override
  Future<ReminderRuntimeSnapshot> readRuntimeState() async {
    final row = await (_database.select(
      _database.reminderRuntimeState,
    )..where((table) => table.singletonId.equals(1))).getSingle();
    return ReminderRuntimeSnapshot(
      requestedGeneration: row.requestedGeneration,
      completedGeneration: row.completedGeneration,
      retryCount: row.retryCount,
    );
  }

  Future<int> advanceSystemGeneration() => _database.transaction(() async {
    final runtime = await (_database.select(
      _database.reminderRuntimeState,
    )..where((row) => row.singletonId.equals(1))).getSingle();
    final expected = runtime.requestedGeneration;
    if (expected == reminderBackgroundMaxGeneration) {
      throw const ReminderGenerationOverflow();
    }
    final next = expected + 1;
    final changed = await _database.customUpdate(
      '''
        UPDATE reminder_runtime_state
        SET requested_generation = ?
        WHERE singleton_id = 1
          AND requested_generation = ?
          AND requested_generation < ?
      ''',
      variables: [
        Variable<int>(next),
        Variable<int>(expected),
        Variable<int>(reminderBackgroundMaxGeneration),
      ],
      updates: {_database.reminderRuntimeState},
    );
    if (changed != 1) {
      throw const ReminderGenerationConflict();
    }
    return next;
  });

  @override
  Future<List<ReminderProjectionIdentity>> listCancelPending() =>
      _database.transaction(_readCancellationIdentities);

  @override
  Future<PreparedReminderPlans> preparePlans({
    required List<ReminderPlan> candidates,
    required Set<String> selectedIds,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    NotificationScheduleMode? expectedMode,
  }) {
    _requireUtc(nowUtc);
    final candidateById = <String, ReminderPlan>{};
    for (final candidate in candidates) {
      if (candidateById[candidate.id] != null) {
        throw StateError('Reminder candidates contain duplicate IDs.');
      }
      candidateById[candidate.id] = candidate;
    }
    if (!candidateById.keys.toSet().containsAll(selectedIds)) {
      throw ArgumentError('Selected reminder IDs must be candidates.');
    }
    final now = nowUtc.millisecondsSinceEpoch;
    return _database.transaction(() async {
      final runtime = await (_database.select(
        _database.reminderRuntimeState,
      )..where((row) => row.singletonId.equals(1))).getSingle();
      if (runtime.requestedGeneration != processedGeneration ||
          runtime.completedGeneration != expectedCompletedGeneration ||
          expectedCompletedGeneration >= processedGeneration) {
        return PreparedReminderPlans(
          generationAccepted: false,
          cancelPending: const [],
          readyToSchedule: const [],
        );
      }
      if (expectedMode != null) {
        await _database.customUpdate(
          '''
            UPDATE scheduled_notifications
            SET status = 'cancel_pending', updated_at_utc = ?
            WHERE status = 'scheduled' AND scheduled_mode <> ?
          ''',
          variables: [Variable<int>(now), Variable<String>(expectedMode.name)],
          updates: {_database.scheduledNotifications},
        );
      }
      await _database.customStatement(
        '''
          UPDATE scheduled_notifications
          SET status = 'suppressed', terminal_reason = 'past_due',
              updated_at_utc = ?
          WHERE status = 'planned' AND fire_at_utc <= ?
        ''',
        [now, now],
      );
      final storedRows = await _database
          .select(_database.scheduledNotifications)
          .get();
      final storedById = {for (final row in storedRows) row.id: row};
      final finalStatuses = {for (final row in storedRows) row.id: row.status};
      final rowsToCancel = <ScheduledNotification>[];
      final staleRows = <ScheduledNotification>[];
      final pastDueRows = <ScheduledNotification>[];
      final plansToUpsert = <ReminderPlan>[];
      final upsertedIds = <String>{};

      for (final stored in storedRows) {
        final desired = candidateById[stored.id];
        if (desired != null) {
          if (stored.status == 'scheduled' &&
              !selectedIds.contains(stored.id)) {
            rowsToCancel.add(stored);
            finalStatuses[stored.id] = 'cancel_pending';
          } else if (stored.status == 'scheduled' &&
              !_matches(stored, desired) &&
              desired.scheduleRevision >= stored.scheduleRevision) {
            rowsToCancel.add(stored);
            finalStatuses[stored.id] = 'cancel_pending';
          }
          continue;
        }
        if (stored.status == 'scheduled') {
          rowsToCancel.add(stored);
          finalStatuses[stored.id] = 'cancel_pending';
        } else if (stored.status == 'planned') {
          final target = stored.fireAtUtc <= now ? pastDueRows : staleRows;
          target.add(stored);
          finalStatuses[stored.id] = 'suppressed';
        }
      }

      for (final desired in candidates) {
        final stored = storedById[desired.id];
        if (stored == null) {
          plansToUpsert.add(desired);
          upsertedIds.add(desired.id);
          finalStatuses[desired.id] = 'planned';
          continue;
        }
        if (stored.status == 'scheduled') {
          continue;
        }
        if (stored.status == 'cancel_pending') {
          continue;
        }
        if (stored.status == 'planned') {
          if (stored.fireAtUtc <= now) {
            if (!pastDueRows.contains(stored)) {
              pastDueRows.add(stored);
            }
            finalStatuses[stored.id] = 'suppressed';
          } else if (desired.scheduleRevision > stored.scheduleRevision &&
              !_matches(stored, desired)) {
            plansToUpsert.add(desired);
            upsertedIds.add(desired.id);
            finalStatuses[desired.id] = 'planned';
          }
          continue;
        }
        if (stored.status == 'suppressed') {
          if (stored.terminalReason == 'past_due' &&
              desired.scheduleRevision > stored.scheduleRevision &&
              desired.fireAtUtc.millisecondsSinceEpoch > now) {
            plansToUpsert.add(desired);
            upsertedIds.add(desired.id);
            finalStatuses[desired.id] = 'planned';
          }
          continue;
        }
        if (stored.status == 'cancelled' &&
            (desired.scheduleRevision > stored.scheduleRevision ||
                (desired.scheduleRevision == stored.scheduleRevision &&
                    _matches(stored, desired))) &&
            desired.fireAtUtc.millisecondsSinceEpoch > now) {
          plansToUpsert.add(desired);
          upsertedIds.add(desired.id);
          finalStatuses[desired.id] = 'planned';
        }
      }

      await _bulkLockForCancellation(rowsToCancel, now);
      await _bulkSuppressPlanned(staleRows, 'stale', now);
      await _bulkSuppressPlanned(pastDueRows, 'past_due', now);
      await _bulkUpsertPlanned(plansToUpsert, now);

      final debts = await _database
          .select(_database.notificationCancellationDebts)
          .get();
      final cancelPendingByIdentity =
          <(String, int), ReminderProjectionIdentity>{};
      for (final stored in storedRows) {
        if (finalStatuses[stored.id] == 'cancel_pending') {
          cancelPendingByIdentity[(
            stored.id,
            stored.scheduleRevision,
          )] = ReminderProjectionIdentity(
            id: stored.id,
            revision: stored.scheduleRevision,
          );
        }
      }
      for (final debt in debts) {
        cancelPendingByIdentity[(
          debt.stableId,
          debt.scheduleRevision,
        )] = ReminderProjectionIdentity(
          id: debt.stableId,
          revision: debt.scheduleRevision,
        );
      }
      final cancelPending = cancelPendingByIdentity.values.toList()
        ..sort((left, right) {
          final byId = left.id.compareTo(right.id);
          return byId != 0 ? byId : left.revision.compareTo(right.revision);
        });
      final ready = <ReminderPlan>[];
      for (final id in selectedIds) {
        final desired = candidateById[id]!;
        final stored = storedById[id];
        if (finalStatuses[id] == 'planned' &&
            desired.fireAtUtc.millisecondsSinceEpoch > now &&
            (upsertedIds.contains(id) ||
                (stored != null && _matches(stored, desired)))) {
          ready.add(desired);
        }
      }
      return PreparedReminderPlans(
        generationAccepted: true,
        cancelPending: cancelPending,
        readyToSchedule: ready,
      );
    });
  }

  @override
  Future<bool> requestRetryGeneration({required int expectedGeneration}) async {
    final changed = await _database.customUpdate(
      '''
        UPDATE reminder_runtime_state
        SET requested_generation = requested_generation + 1
        WHERE singleton_id = 1
          AND requested_generation = ?
          AND completed_generation = ?
          AND retry_count > 0
      ''',
      variables: [
        Variable<int>(expectedGeneration),
        Variable<int>(expectedGeneration),
      ],
      updates: {_database.reminderRuntimeState},
    );
    return changed == 1;
  }

  static const _maxVariablesPerStatement = 999;
  static const _upsertVariablesPerPlan = 13;
  static const _upsertChunkSize =
      _maxVariablesPerStatement ~/ _upsertVariablesPerPlan;
  Future<void> _bulkUpsertPlanned(List<ReminderPlan> plans, int now) async {
    for (var start = 0; start < plans.length; start += _upsertChunkSize) {
      final end = (start + _upsertChunkSize).clamp(0, plans.length);
      final chunk = plans.sublist(start, end);
      final values = List.filled(
        chunk.length,
        "(?, ?, ?, ?, ?, ?, ?, ?, ?, 'planned', ?, NULL, NULL, ?, ?, ?)",
      ).join(', ');
      final arguments = <Object?>[];
      for (final plan in chunk) {
        arguments.addAll([
          plan.id,
          plan.owner.type.name,
          plan.owner.id,
          plan.sourceTimeId,
          plan.businessDate.toString(),
          plan.fireAtUtc.millisecondsSinceEpoch,
          plan.expiresAtUtc.millisecondsSinceEpoch,
          plan.kind.code,
          plan.sequence,
          plan.scheduleRevision,
          plan.payloadVersion,
          plan.payloadJson,
          now,
        ]);
      }
      await _database.customStatement('''
          INSERT INTO scheduled_notifications
            (id, owner_type, owner_id, source_time_id, business_date,
             fire_at_utc, expires_at_utc, kind, sequence, status,
             schedule_revision, terminal_reason, scheduled_mode,
             payload_version, payload, updated_at_utc)
          VALUES $values
          ON CONFLICT(id) DO UPDATE SET
            owner_type = excluded.owner_type,
            owner_id = excluded.owner_id,
            source_time_id = excluded.source_time_id,
            business_date = excluded.business_date,
            fire_at_utc = excluded.fire_at_utc,
            expires_at_utc = excluded.expires_at_utc,
            kind = excluded.kind,
            sequence = excluded.sequence,
            status = excluded.status,
            schedule_revision = excluded.schedule_revision,
            terminal_reason = NULL,
            scheduled_mode = NULL,
            payload_version = excluded.payload_version,
            payload = excluded.payload,
            updated_at_utc = excluded.updated_at_utc
        ''', arguments);
    }
  }

  Future<void> _bulkLockForCancellation(
    List<ScheduledNotification> rows,
    int now,
  ) => _bulkUpdateIdentities(
    rows: rows,
    sqlPrefix:
        "UPDATE scheduled_notifications SET status = 'cancel_pending', "
        'updated_at_utc = ? WHERE status = \'scheduled\' AND ',
    leadingArguments: [now],
  );

  Future<void> _bulkSuppressPlanned(
    List<ScheduledNotification> rows,
    String reason,
    int now,
  ) => _bulkUpdateIdentities(
    rows: rows,
    sqlPrefix:
        'UPDATE scheduled_notifications SET status = \'suppressed\', '
        'terminal_reason = ?, updated_at_utc = ? '
        'WHERE status = \'planned\' AND ',
    leadingArguments: [reason, now],
  );

  Future<void> _bulkUpdateIdentities({
    required List<ScheduledNotification> rows,
    required String sqlPrefix,
    required List<Object?> leadingArguments,
  }) async {
    final availableVariables =
        _maxVariablesPerStatement - leadingArguments.length;
    final chunkSize = availableVariables ~/ 2;
    for (var start = 0; start < rows.length; start += chunkSize) {
      final end = (start + chunkSize).clamp(0, rows.length);
      final chunk = rows.sublist(start, end);
      final predicates = List.filled(
        chunk.length,
        '(id = ? AND schedule_revision = ?)',
      ).join(' OR ');
      final arguments = <Object?>[...leadingArguments];
      for (final row in chunk) {
        arguments.addAll([row.id, row.scheduleRevision]);
      }
      await _database.customStatement('$sqlPrefix($predicates)', arguments);
    }
  }

  @override
  Future<bool> markCancelled({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) {
    _requireUtc(nowUtc);
    return _database.transaction(() async {
      final removedDebt = await _database.customUpdate(
        '''
          DELETE FROM notification_cancellation_debts
          WHERE stable_id = ? AND schedule_revision = ?
        ''',
        variables: [Variable<String>(id), Variable<int>(revision)],
        updates: {_database.notificationCancellationDebts},
      );
      final changedProjection = await _database.customUpdate(
        '''
          UPDATE scheduled_notifications
          SET status = 'cancelled', updated_at_utc = ?
          WHERE id = ? AND schedule_revision = ? AND status = 'cancel_pending'
        ''',
        variables: [
          Variable<int>(nowUtc.millisecondsSinceEpoch),
          Variable<String>(id),
          Variable<int>(revision),
        ],
        updates: {_database.scheduledNotifications},
      );
      return removedDebt == 1 || changedProjection == 1;
    });
  }

  @override
  Future<bool> markScheduled({
    required String id,
    required int revision,
    required NotificationScheduleMode mode,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
  }) async {
    _requireUtc(nowUtc);
    final changed = await _database.customUpdate(
      '''
        UPDATE scheduled_notifications
        SET status = 'scheduled', scheduled_mode = ?, updated_at_utc = ?
        WHERE id = ? AND schedule_revision = ?
          AND (status = 'planned'
               OR (status = 'scheduled' AND scheduled_mode = ?))
          AND EXISTS (
            SELECT 1 FROM reminder_runtime_state
            WHERE singleton_id = 1
              AND requested_generation = ?
              AND completed_generation = ?
              AND completed_generation < ?
          )
      ''',
      variables: [
        Variable<String>(mode.name),
        Variable<int>(nowUtc.millisecondsSinceEpoch),
        Variable<String>(id),
        Variable<int>(revision),
        Variable<String>(mode.name),
        Variable<int>(processedGeneration),
        Variable<int>(expectedCompletedGeneration),
        Variable<int>(processedGeneration),
      ],
      updates: {_database.scheduledNotifications},
    );
    return changed == 1;
  }

  @override
  Future<bool> markRegistrationCancellationPending({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) {
    _requireUtc(nowUtc);
    return _database.transaction(() async {
      final now = nowUtc.millisecondsSinceEpoch;
      final insertedDebt = await _database.customUpdate(
        '''
          INSERT OR IGNORE INTO notification_cancellation_debts
            (stable_id, schedule_revision, created_at_utc, updated_at_utc)
          VALUES (?, ?, ?, ?)
        ''',
        variables: [
          Variable<String>(id),
          Variable<int>(revision),
          Variable<int>(now),
          Variable<int>(now),
        ],
        updates: {_database.notificationCancellationDebts},
      );
      final lockedProjection = await _database.customUpdate(
        '''
          UPDATE scheduled_notifications
          SET status = 'cancel_pending', updated_at_utc = ?
          WHERE id = ? AND schedule_revision = ? AND status = 'scheduled'
        ''',
        variables: [
          Variable<int>(now),
          Variable<String>(id),
          Variable<int>(revision),
        ],
        updates: {_database.scheduledNotifications},
      );
      final changed = insertedDebt == 1 || lockedProjection == 1;
      if (changed) {
        await _database.customUpdate(
          '''
          UPDATE reminder_runtime_state
          SET requested_generation = requested_generation + 1
          WHERE singleton_id = 1
        ''',
          updates: {_database.reminderRuntimeState},
        );
      }
      return changed;
    });
  }

  @override
  Future<bool> isScheduledPlanConfirmed({
    required ReminderPlan plan,
    required NotificationScheduleMode mode,
  }) async {
    final row = await (_database.select(
      _database.scheduledNotifications,
    )..where((stored) => stored.id.equals(plan.id))).getSingleOrNull();
    return row != null &&
        row.status == 'scheduled' &&
        row.scheduledMode == mode.name &&
        _matches(row, plan);
  }

  @override
  Future<bool> markFired({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) {
    return _markScheduledTerminal(
      id: id,
      revision: revision,
      status: 'fired',
      reason: null,
      nowUtc: nowUtc,
    );
  }

  @override
  Future<bool> markSuppressed({
    required String id,
    required int revision,
    required String reason,
    required DateTime nowUtc,
  }) {
    const allowedReasons = {
      'permission_blocked',
      'channel_blocked',
      'stale',
      'superseded',
      'past_due',
      'payload_invalid',
    };
    if (!allowedReasons.contains(reason)) {
      throw ArgumentError.value(reason, 'reason', 'Unknown terminal reason.');
    }
    return _markScheduledTerminal(
      id: id,
      revision: revision,
      status: 'suppressed',
      reason: reason,
      nowUtc: nowUtc,
    );
  }

  @override
  Future<bool> markPlannedPayloadInvalid({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) async {
    _requireUtc(nowUtc);
    final changed = await _database.customUpdate(
      '''
        UPDATE scheduled_notifications
        SET status = 'suppressed', terminal_reason = 'payload_invalid',
            updated_at_utc = ?
        WHERE id = ? AND schedule_revision = ? AND status = 'planned'
      ''',
      variables: [
        Variable<int>(nowUtc.millisecondsSinceEpoch),
        Variable<String>(id),
        Variable<int>(revision),
      ],
      updates: {_database.scheduledNotifications},
    );
    return changed == 1;
  }

  Future<bool> _markScheduledTerminal({
    required String id,
    required int revision,
    required String status,
    required String? reason,
    required DateTime nowUtc,
  }) async {
    _requireUtc(nowUtc);
    final changed = await _database.customUpdate(
      '''
        UPDATE scheduled_notifications
        SET status = ?, terminal_reason = ?, updated_at_utc = ?
        WHERE id = ? AND schedule_revision = ? AND status = 'scheduled'
      ''',
      variables: [
        Variable<String>(status),
        Variable<String>(reason),
        Variable<int>(nowUtc.millisecondsSinceEpoch),
        Variable<String>(id),
        Variable<int>(revision),
      ],
      updates: {_database.scheduledNotifications},
    );
    return changed == 1;
  }

  @override
  Future<void> suppressExpiredPlanned(DateTime nowUtc) {
    _requireUtc(nowUtc);
    return _database.customStatement(
      '''
        UPDATE scheduled_notifications
        SET status = 'suppressed', terminal_reason = 'past_due',
            updated_at_utc = ?
        WHERE status = 'planned' AND fire_at_utc <= ?
      ''',
      [nowUtc.millisecondsSinceEpoch, nowUtc.millisecondsSinceEpoch],
    );
  }

  @override
  Future<void> cleanupTerminal({
    required DateTime nowUtc,
    required Duration retention,
  }) {
    _requireUtc(nowUtc);
    if (retention.isNegative) {
      throw ArgumentError.value(retention, 'retention');
    }
    final cutoff = nowUtc.subtract(retention).millisecondsSinceEpoch;
    return _database.customStatement(
      '''
        DELETE FROM scheduled_notifications
        WHERE id IN (
          SELECT id
          FROM scheduled_notifications
          WHERE status IN ('cancelled', 'fired', 'suppressed')
            AND updated_at_utc <= ?
          ORDER BY updated_at_utc ASC, id ASC
          LIMIT 500
        )
      ''',
      [cutoff],
    );
  }

  @override
  Future<bool> completeGeneration(
    int generation, {
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    ReminderReconcileStatus result = ReminderReconcileStatus.success,
    String? errorCode,
    int capacityWaiting = 0,
  }) async {
    _requireUtc(nowUtc);
    if (generation < 0) {
      throw ArgumentError.value(generation, 'generation');
    }
    if (capacityWaiting < 0) {
      throw ArgumentError.value(capacityWaiting, 'capacityWaiting');
    }
    final changed = await _database.customUpdate(
      '''
        UPDATE reminder_runtime_state
        SET completed_generation = ?, last_reconciled_at_utc = ?,
            last_result = ?, last_error_code = ?,
            scheduled_count = (
              SELECT COUNT(*) FROM scheduled_notifications
              WHERE status = 'scheduled'
            ),
            retry_count = (
              SELECT COUNT(*) FROM (
                SELECT id AS stable_id, schedule_revision
                FROM scheduled_notifications
                WHERE status IN ('planned', 'cancel_pending')
                UNION
                SELECT stable_id, schedule_revision
                FROM notification_cancellation_debts
              )
            ), capacity_waiting_count = ?
        WHERE singleton_id = 1
          AND requested_generation = ?
          AND completed_generation = ?
          AND completed_generation < ?
      ''',
      variables: [
        Variable<int>(generation),
        Variable<int>(nowUtc.millisecondsSinceEpoch),
        Variable<String>(result.name),
        Variable<String>(errorCode),
        Variable<int>(capacityWaiting),
        Variable<int>(generation),
        Variable<int>(expectedCompletedGeneration),
        Variable<int>(generation),
      ],
      updates: {_database.reminderRuntimeState},
    );
    return changed == 1;
  }

  Future<List<ReminderProjectionIdentity>> _readCancellationIdentities({
    List<ScheduledNotification>? scheduledRows,
  }) async {
    final rows =
        scheduledRows ??
        await (_database.select(
          _database.scheduledNotifications,
        )..where((table) => table.status.equals('cancel_pending'))).get();
    final debts = await _database
        .select(_database.notificationCancellationDebts)
        .get();
    final identities = <(String, int), ReminderProjectionIdentity>{};
    for (final row in rows) {
      if (row.status == 'cancel_pending') {
        identities[(row.id, row.scheduleRevision)] = ReminderProjectionIdentity(
          id: row.id,
          revision: row.scheduleRevision,
        );
      }
    }
    for (final debt in debts) {
      identities[(
        debt.stableId,
        debt.scheduleRevision,
      )] = ReminderProjectionIdentity(
        id: debt.stableId,
        revision: debt.scheduleRevision,
      );
    }
    final result = identities.values.toList();
    result.sort((left, right) {
      final byId = left.id.compareTo(right.id);
      return byId != 0 ? byId : left.revision.compareTo(right.revision);
    });
    return result;
  }

  bool _matches(ScheduledNotification stored, ReminderPlan desired) =>
      stored.ownerType == desired.owner.type.name &&
      stored.ownerId == desired.owner.id &&
      stored.sourceTimeId == desired.sourceTimeId &&
      stored.businessDate == desired.businessDate.toString() &&
      stored.fireAtUtc == desired.fireAtUtc.millisecondsSinceEpoch &&
      stored.expiresAtUtc == desired.expiresAtUtc.millisecondsSinceEpoch &&
      stored.kind == desired.kind.code &&
      stored.sequence == desired.sequence &&
      stored.scheduleRevision == desired.scheduleRevision &&
      stored.payloadVersion == desired.payloadVersion &&
      stored.payload == desired.payloadJson;

  void _requireUtc(DateTime value) {
    if (!value.isUtc) {
      throw ArgumentError.value(value, 'nowUtc', 'Must be UTC.');
    }
  }
}
