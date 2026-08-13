import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftReminderPlanningRepository repository;
  final now = DateTime.utc(2026, 8, 3, 1);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftReminderPlanningRepository(database);
    await database.customSelect('SELECT 1').getSingle();
    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 1 '
      'WHERE singleton_id = 1',
    );
  });

  tearDown(() => database.close());

  test(
    'persists every candidate as planned but returns only selected IDs',
    () async {
      final plans = [_plan('a', 2), _plan('b', 1), _plan('c', 3)];
      final prepared = await repository.preparePlans(
        candidates: plans,
        selectedIds: const {'b', 'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(prepared.readyToSchedule.map((item) => item.id), ['b', 'a']);
      final rows = await database.select(database.scheduledNotifications).get();
      expect(rows.map((row) => row.id), unorderedEquals(['a', 'b', 'c']));
      expect(rows.every((row) => row.status == 'planned'), isTrue);
    },
  );

  test(
    'persists anniversary owner with nullable source and remains idempotent',
    () async {
      final plan = _anniversaryPlan('anniversary-plan');

      final first = await repository.preparePlans(
        candidates: [plan],
        selectedIds: {plan.id},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      final second = await repository.preparePlans(
        candidates: [plan],
        selectedIds: {plan.id},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(first.readyToSchedule, [plan]);
      expect(second.readyToSchedule, [plan]);
      final row = await _row(database, plan.id);
      expect(row.ownerType, 'anniversary');
      expect(row.ownerId, 'anniversary-1');
      expect(row.sourceTimeId, isNull);
      expect(row.kind, 'anniversary');
    },
  );

  test(
    'prepare failure rolls back the complete candidate projection',
    () async {
      await database.customStatement('''
      CREATE TRIGGER fail_second_projection
      BEFORE INSERT ON scheduled_notifications
      WHEN NEW.id = 'b'
      BEGIN
        SELECT RAISE(ABORT, 'injected projection failure');
      END
    ''');

      await expectLater(
        repository.preparePlans(
          candidates: [_plan('a', 1), _plan('b', 2)],
          selectedIds: const {'a', 'b'},
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        throwsA(anything),
      );

      expect(
        await database.select(database.scheduledNotifications).get(),
        isEmpty,
      );
    },
  );

  test('stale generation is rejected before any projection write', () async {
    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 2 '
      'WHERE singleton_id = 1',
    );

    final prepared = await repository.preparePlans(
      candidates: [_plan('stale', 1)],
      selectedIds: const {'stale'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );

    expect(prepared.generationAccepted, isFalse);
    expect(
      await database.select(database.scheduledNotifications).get(),
      isEmpty,
    );
  });

  test(
    'only one concurrent settled retry CAS advances the generation',
    () async {
      await database.customStatement('''
      UPDATE reminder_runtime_state
      SET completed_generation = 1, retry_count = 1
      WHERE singleton_id = 1
    ''');

      final results = await Future.wait([
        repository.requestRetryGeneration(expectedGeneration: 1),
        repository.requestRetryGeneration(expectedGeneration: 1),
      ]);

      expect(results, unorderedEquals([true, false]));
      final runtime = await repository.readRuntimeState();
      expect(runtime.requestedGeneration, 2);
      expect(runtime.completedGeneration, 1);
    },
  );

  test('system safety net advances requested generation atomically', () async {
    expect(await repository.advanceSystemGeneration(), 2);

    final runtime = await repository.readRuntimeState();
    expect(runtime.requestedGeneration, 2);
    expect(runtime.completedGeneration, 0);
  });

  test(
    'system safety net rejects signed 64-bit overflow without write',
    () async {
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = ? '
        'WHERE singleton_id = 1',
        [reminderBackgroundMaxGeneration],
      );

      await expectLater(
        repository.advanceSystemGeneration(),
        throwsA(isA<ReminderGenerationOverflow>()),
      );
      expect(
        (await repository.readRuntimeState()).requestedGeneration,
        reminderBackgroundMaxGeneration,
      );
    },
  );

  test('planned same revision content mismatch fails closed', () async {
    final original = _plan('planned-drift', 10);
    await repository.preparePlans(
      candidates: [original],
      selectedIds: const {'planned-drift'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );

    final prepared = await repository.preparePlans(
      candidates: [_plan('planned-drift', 20)],
      selectedIds: const {'planned-drift'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );

    expect(prepared.readyToSchedule, isEmpty);
    final stored = await _row(database, 'planned-drift');
    expect(stored.fireAtUtc, original.fireAtUtc.millisecondsSinceEpoch);
    expect(stored.status, 'planned');
  });

  test(
    'higher revision future plan replaces the same stable ID after past due',
    () async {
      await repository.preparePlans(
        candidates: [_plan('past-due-replacement', -1)],
        selectedIds: const {},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now.subtract(const Duration(minutes: 2)),
      );
      final replacement = _plan('past-due-replacement', 10, revision: 2);

      final prepared = await repository.preparePlans(
        candidates: [replacement],
        selectedIds: const {'past-due-replacement'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(prepared.readyToSchedule, [replacement]);
      final stored = await _row(database, replacement.id);
      expect(stored.status, 'planned');
      expect(stored.terminalReason, isNull);
      expect(stored.scheduleRevision, 2);
      expect(stored.fireAtUtc, replacement.fireAtUtc.millisecondsSinceEpoch);
    },
  );

  test(
    'unselected past-due replacement remains planned for capacity',
    () async {
      await repository.preparePlans(
        candidates: [_plan('capacity-replacement', -1)],
        selectedIds: const {},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now.subtract(const Duration(minutes: 2)),
      );
      final replacement = _plan('capacity-replacement', 10, revision: 2);

      final prepared = await repository.preparePlans(
        candidates: [replacement],
        selectedIds: const {},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(prepared.readyToSchedule, isEmpty);
      final stored = await _row(database, replacement.id);
      expect(stored.status, 'planned');
      expect(stored.terminalReason, isNull);
      expect(stored.scheduleRevision, 2);
    },
  );

  test('past-due replacement rejects same or lower revisions, past fire, '
      'and other suppression reasons', () async {
    await repository.preparePlans(
      candidates: [
        _plan('same-revision', -1, revision: 2),
        _plan('lower-revision', -1, revision: 2),
        _plan('past-replacement', -1),
        _plan('other-suppression', 5),
      ],
      selectedIds: const {},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now.subtract(const Duration(minutes: 2)),
    );
    await database.customStatement(
      "UPDATE scheduled_notifications SET status = 'suppressed', "
      "terminal_reason = 'payload_invalid' "
      "WHERE id = 'other-suppression'",
    );

    final prepared = await repository.preparePlans(
      candidates: [
        _plan('same-revision', 10, revision: 2),
        _plan('lower-revision', 10),
        _plan('past-replacement', -1, revision: 2),
        _plan('other-suppression', 10, revision: 2),
      ],
      selectedIds: const {
        'same-revision',
        'lower-revision',
        'past-replacement',
        'other-suppression',
      },
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );

    expect(prepared.readyToSchedule, isEmpty);
    for (final id in ['same-revision', 'lower-revision', 'past-replacement']) {
      final stored = await _row(database, id);
      expect(stored.status, 'suppressed');
      expect(stored.terminalReason, 'past_due');
    }
    final other = await _row(database, 'other-suppression');
    expect(other.status, 'suppressed');
    expect(other.terminalReason, 'payload_invalid');
    expect(other.scheduleRevision, 1);
  });

  test('changed scheduled projection is locked before replacement', () async {
    await repository.preparePlans(
      candidates: [_plan('a', 1)],
      selectedIds: const {'a'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );
    expect(
      await repository.markScheduled(
        id: 'a',
        revision: 1,
        mode: NotificationScheduleMode.ordinary,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      ),
      isTrue,
    );

    final changed = _plan('a', 4, revision: 2);
    final prepared = await repository.preparePlans(
      candidates: [changed],
      selectedIds: const {'a'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now.add(const Duration(minutes: 1)),
    );

    expect(prepared.readyToSchedule, isEmpty);
    expect(prepared.cancelPending.single.revision, 1);
    final locked = await _row(database, 'a');
    expect(locked.status, 'cancel_pending');
    expect(locked.scheduleRevision, 1);

    expect(
      await repository.markCancelled(id: 'a', revision: 1, nowUtc: now),
      isTrue,
    );
    final retry = await repository.preparePlans(
      candidates: [changed],
      selectedIds: const {'a'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now.add(const Duration(minutes: 2)),
    );
    expect(retry.readyToSchedule.single.scheduleRevision, 2);
    expect((await _row(database, 'a')).status, 'planned');
  });

  test(
    'scheduled mode mismatch is locked for platform re-registration',
    () async {
      await repository.preparePlans(
        candidates: [_plan('exact', 1), _plan('ordinary', 2)],
        selectedIds: const {'exact', 'ordinary'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await repository.markScheduled(
        id: 'exact',
        revision: 1,
        mode: NotificationScheduleMode.exact,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await repository.markScheduled(
        id: 'ordinary',
        revision: 1,
        mode: NotificationScheduleMode.ordinary,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      await repository.preparePlans(
        candidates: [_plan('exact', 1), _plan('ordinary', 2)],
        selectedIds: const {'exact', 'ordinary'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now.add(const Duration(minutes: 1)),
        expectedMode: NotificationScheduleMode.ordinary,
      );

      expect((await _row(database, 'exact')).status, 'cancel_pending');
      expect((await _row(database, 'ordinary')).status, 'scheduled');
      expect((await repository.listCancelPending()).map((item) => item.id), [
        'exact',
      ]);
    },
  );

  test(
    'same revision content mismatch fails closed before replacement',
    () async {
      await repository.preparePlans(
        candidates: [_plan('a', 1)],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await repository.markScheduled(
        id: 'a',
        revision: 1,
        mode: NotificationScheduleMode.ordinary,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      final prepared = await repository.preparePlans(
        candidates: [_plan('a', 2)],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(prepared.readyToSchedule, isEmpty);
      expect(prepared.cancelPending.single.revision, 1);
      expect((await _row(database, 'a')).status, 'cancel_pending');

      await repository.markCancelled(id: 'a', revision: 1, nowUtc: now);
      final retry = await repository.preparePlans(
        candidates: [_plan('a', 2)],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      expect(retry.readyToSchedule, isEmpty);
      expect((await _row(database, 'a')).status, 'cancelled');
    },
  );

  test(
    'same revision unchanged cancelled projection can be restored',
    () async {
      final plan = _plan('a', 1);
      await repository.preparePlans(
        candidates: [plan],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await repository.markScheduled(
        id: 'a',
        revision: 1,
        mode: NotificationScheduleMode.ordinary,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await database.customStatement(
        "UPDATE scheduled_notifications SET status = 'cancel_pending' "
        "WHERE id = 'a'",
      );
      await repository.markCancelled(id: 'a', revision: 1, nowUtc: now);

      final restored = await repository.preparePlans(
        candidates: [plan],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(restored.readyToSchedule.single.id, 'a');
      expect((await _row(database, 'a')).status, 'planned');
    },
  );

  test(
    'conditional transitions reject stale revision and wrong status',
    () async {
      await repository.preparePlans(
        candidates: [_plan('a', 1, revision: 2)],
        selectedIds: const {'a'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );

      expect(
        await repository.markScheduled(
          id: 'a',
          revision: 1,
          mode: NotificationScheduleMode.exact,
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isFalse,
      );
      expect(
        await repository.markScheduled(
          id: 'a',
          revision: 2,
          mode: NotificationScheduleMode.exact,
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isTrue,
      );
      expect(
        await repository.markScheduled(
          id: 'a',
          revision: 2,
          mode: NotificationScheduleMode.ordinary,
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isFalse,
      );
    },
  );

  test(
    'fired and suppressed transitions require scheduled current revision',
    () async {
      final plans = [
        _plan('fired', 5, revision: 2),
        _plan('suppressed', 6, revision: 2),
      ];
      await repository.preparePlans(
        candidates: plans,
        selectedIds: {'fired', 'suppressed'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      for (final id in ['fired', 'suppressed']) {
        await repository.markScheduled(
          id: id,
          revision: 2,
          mode: NotificationScheduleMode.ordinary,
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        );
      }

      expect(
        await repository.markFired(id: 'fired', revision: 1, nowUtc: now),
        isFalse,
      );
      expect(
        await repository.markFired(id: 'fired', revision: 2, nowUtc: now),
        isTrue,
      );
      expect(
        await repository.markSuppressed(
          id: 'suppressed',
          revision: 1,
          reason: 'permission_blocked',
          nowUtc: now,
        ),
        isFalse,
      );
      expect(
        await repository.markSuppressed(
          id: 'suppressed',
          revision: 2,
          reason: 'permission_blocked',
          nowUtc: now,
        ),
        isTrue,
      );
      expect((await _row(database, 'fired')).status, 'fired');
      expect((await _row(database, 'suppressed')).status, 'suppressed');
    },
  );

  test('generic suppression cannot transition a planned projection', () async {
    await repository.preparePlans(
      candidates: [_plan('planned', 10)],
      selectedIds: const {'planned'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );

    expect(
      await repository.markSuppressed(
        id: 'planned',
        revision: 1,
        reason: 'payload_invalid',
        nowUtc: now,
      ),
      isFalse,
    );
    expect((await _row(database, 'planned')).status, 'planned');

    expect(
      await repository.markPlannedPayloadInvalid(
        id: 'planned',
        revision: 1,
        nowUtc: now,
      ),
      isTrue,
    );
    final suppressed = await _row(database, 'planned');
    expect(suppressed.status, 'suppressed');
    expect(suppressed.terminalReason, 'payload_invalid');
  });

  test('orphan debt coexists without overwriting a higher revision', () async {
    await repository.preparePlans(
      candidates: [_plan('newer', 10, revision: 2)],
      selectedIds: const {'newer'},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );
    expect(
      await repository.markScheduled(
        id: 'newer',
        revision: 2,
        mode: NotificationScheduleMode.exact,
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      ),
      isTrue,
    );

    expect(
      await repository.markRegistrationCancellationPending(
        id: 'newer',
        revision: 1,
        nowUtc: now,
      ),
      isTrue,
    );
    final row = await _row(database, 'newer');
    expect(row.scheduleRevision, 2);
    expect(row.status, 'scheduled');
    expect(row.scheduledMode, 'exact');
    expect(
      (await repository.listCancelPending()).map(
        (item) => (item.id, item.revision),
      ),
      [('newer', 1)],
    );
    expect((await repository.readRuntimeState()).requestedGeneration, 2);
  });

  test(
    'compensation debt atomically locks its matching scheduled row',
    () async {
      await repository.preparePlans(
        candidates: [_plan('matching', 10)],
        selectedIds: const {'matching'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      expect(
        await repository.markScheduled(
          id: 'matching',
          revision: 1,
          mode: NotificationScheduleMode.exact,
          processedGeneration: 1,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isTrue,
      );

      expect(
        await repository.markRegistrationCancellationPending(
          id: 'matching',
          revision: 1,
          nowUtc: now,
        ),
        isTrue,
      );

      expect((await _row(database, 'matching')).status, 'cancel_pending');
      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('matching', 1)],
      );
      expect((await repository.readRuntimeState()).requestedGeneration, 2);
    },
  );

  test(
    'cancel pending merges debts with deterministic identity dedup',
    () async {
      await repository.preparePlans(
        candidates: [_plan('b', 10)],
        selectedIds: const {'b'},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await database.customStatement(
        "UPDATE scheduled_notifications SET status = 'cancel_pending' "
        "WHERE id = 'b'",
      );
      for (final identity in [('a', 2), ('b', 1), ('a', 1)]) {
        await database.customStatement(
          '''
          INSERT INTO notification_cancellation_debts
            (stable_id, schedule_revision, created_at_utc, updated_at_utc)
          VALUES (?, ?, ?, ?)
        ''',
          [
            identity.$1,
            identity.$2,
            now.millisecondsSinceEpoch,
            now.millisecondsSinceEpoch,
          ],
        );
      }

      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('a', 1), ('a', 2), ('b', 1)],
      );
    },
  );

  test(
    'cancellation debt survives cleanup and contributes retry count',
    () async {
      await repository.markRegistrationCancellationPending(
        id: 'debt',
        revision: 7,
        nowUtc: now,
      );
      await database.customStatement(
        'UPDATE notification_cancellation_debts '
        'SET created_at_utc = ?, updated_at_utc = ?',
        [
          now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
          now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
        ],
      );

      await repository.cleanupTerminal(
        nowUtc: now,
        retention: const Duration(days: 14),
      );
      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('debt', 7)],
      );
      expect(
        await repository.completeGeneration(
          2,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isTrue,
      );
      expect((await repository.readRuntimeState()).retryCount, 1);
    },
  );

  test(
    'expired planned becomes past_due and terminal cleanup keeps pending',
    () async {
      await repository.preparePlans(
        candidates: [
          _plan('past', -3),
          _plan('old-terminal', -500),
          _plan('pending', -500),
        ],
        selectedIds: const {},
        processedGeneration: 1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
      );
      await database.customStatement(
        "UPDATE scheduled_notifications SET status = 'suppressed', "
        "terminal_reason = 'stale', updated_at_utc = ? WHERE id = 'old-terminal'",
        [now.subtract(const Duration(days: 15)).millisecondsSinceEpoch],
      );
      await database.customStatement(
        "UPDATE scheduled_notifications SET status = 'cancel_pending', "
        "terminal_reason = NULL, updated_at_utc = ? WHERE id = 'pending'",
        [now.subtract(const Duration(days: 15)).millisecondsSinceEpoch],
      );

      await repository.suppressExpiredPlanned(now);
      await repository.cleanupTerminal(
        nowUtc: now,
        retention: const Duration(days: 14),
      );

      expect((await _row(database, 'past')).status, 'suppressed');
      expect((await _row(database, 'past')).terminalReason, 'past_due');
      expect(await _rowOrNull(database, 'old-terminal'), isNull);
      expect((await _row(database, 'pending')).status, 'cancel_pending');
    },
  );

  test(
    'completed generation advances monotonically and never past requested',
    () async {
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 3 '
        'WHERE singleton_id = 1',
      );
      expect(
        await repository.completeGeneration(
          3,
          expectedCompletedGeneration: 0,
          nowUtc: now,
        ),
        isTrue,
      );
      expect(
        await repository.completeGeneration(
          2,
          expectedCompletedGeneration: 3,
          nowUtc: now,
        ),
        isFalse,
      );
      expect(
        await repository.completeGeneration(
          4,
          expectedCompletedGeneration: 3,
          nowUtc: now,
        ),
        isFalse,
      );
      final state = await repository.readRuntimeState();
      expect(state.completedGeneration, 3);
      expect(state.requestedGeneration, 3);
    },
  );

  test(
    'generation completion stores partial result and capacity diagnostics',
    () async {
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 1 '
        'WHERE singleton_id = 1',
      );

      await repository.completeGeneration(
        1,
        expectedCompletedGeneration: 0,
        nowUtc: now,
        result: ReminderReconcileStatus.partial,
        errorCode: 'capacity_waiting',
        capacityWaiting: 7,
      );

      final row = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(row.lastResult, 'partial');
      expect(row.lastErrorCode, 'capacity_waiting');
      expect(row.capacityWaitingCount, 7);
    },
  );

  test('terminal cleanup deletes a stable batch of at most 500', () async {
    final plans = [
      for (var index = 0; index < 501; index++)
        _plan('t${index.toString().padLeft(3, '0')}', index + 1),
      _plan('pending', 600),
    ];
    await repository.preparePlans(
      candidates: plans,
      selectedIds: const {},
      processedGeneration: 1,
      expectedCompletedGeneration: 0,
      nowUtc: now,
    );
    final old = now.subtract(const Duration(days: 15)).millisecondsSinceEpoch;
    await database.customStatement(
      "UPDATE scheduled_notifications SET status = 'cancelled', "
      "updated_at_utc = ? WHERE id LIKE 't%'",
      [old],
    );
    await database.customStatement(
      "UPDATE scheduled_notifications SET status = 'cancel_pending', "
      "updated_at_utc = ? WHERE id = 'pending'",
      [old],
    );

    await repository.cleanupTerminal(
      nowUtc: now,
      retention: const Duration(days: 14),
    );

    final remaining = await database
        .select(database.scheduledNotifications)
        .get();
    expect(
      remaining.map((row) => row.id),
      unorderedEquals(['t500', 'pending']),
    );
  });
}

Future<ScheduledNotification> _row(AppDatabase database, String id) async =>
    (database.select(
      database.scheduledNotifications,
    )..where((row) => row.id.equals(id))).getSingle();

Future<ScheduledNotification?> _rowOrNull(
  AppDatabase database,
  String id,
) async => (database.select(
  database.scheduledNotifications,
)..where((row) => row.id.equals(id))).getSingleOrNull();

ReminderPlan _plan(String id, int minuteOffset, {int revision = 1}) {
  final fire = DateTime.utc(2026, 8, 3, 1).add(Duration(minutes: minuteOffset));
  return ReminderPlan(
    id: id,
    habitId: 'habit-$id',
    sourceTimeId: 'time-$id',
    businessDate: BusinessDate(2026, 8, 3),
    fireAtUtc: fire,
    expiresAtUtc: fire.add(const Duration(hours: 2)),
    kind: ReminderKind.primary,
    sequence: 0,
    scheduleRevision: revision,
    payloadVersion: 1,
    payloadJson:
        '{"id":"$id","habit_id":"habit-$id","habit_name":"H",'
        '"kind":"primary","business_date":"2026-08-03",'
        '"payload_version":1,"schedule_revision":$revision}',
  );
}

ReminderPlan _anniversaryPlan(String id) {
  final fire = DateTime.utc(2026, 8, 3, 2);
  return ReminderPlan(
    id: id,
    owner: const ReminderOwner.anniversary('anniversary-1'),
    sourceTimeId: null,
    businessDate: BusinessDate(2026, 8, 3),
    fireAtUtc: fire,
    expiresAtUtc: fire.add(const Duration(hours: 2)),
    kind: ReminderKind.anniversary,
    sequence: 0,
    scheduleRevision: 2,
    payloadVersion: 2,
    payloadJson:
        '{"ownerType":"anniversary","ownerId":"anniversary-1",'
        '"name":"A","occurrenceDate":"2026-08-03",'
        '"payloadVersion":2,"scheduleRevision":2}',
  );
}
