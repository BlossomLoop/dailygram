import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';

final class ReminderProjectionIdentity {
  const ReminderProjectionIdentity({required this.id, required this.revision});

  final String id;
  final int revision;
}

final class PreparedReminderPlans {
  PreparedReminderPlans({
    required this.generationAccepted,
    required List<ReminderProjectionIdentity> cancelPending,
    required List<ReminderPlan> readyToSchedule,
  }) : cancelPending = List.unmodifiable(cancelPending),
       readyToSchedule = List.unmodifiable(readyToSchedule);

  final List<ReminderProjectionIdentity> cancelPending;
  final List<ReminderPlan> readyToSchedule;
  final bool generationAccepted;
}

final class ReminderRuntimeSnapshot {
  const ReminderRuntimeSnapshot({
    required this.requestedGeneration,
    required this.completedGeneration,
    required this.retryCount,
  });

  final int requestedGeneration;
  final int completedGeneration;
  final int retryCount;
}

abstract interface class ReminderPlanningRepository {
  Future<ReminderRuntimeSnapshot> readRuntimeState();

  Future<List<ReminderProjectionIdentity>> listCancelPending();

  Future<PreparedReminderPlans> preparePlans({
    required List<ReminderPlan> candidates,
    required Set<String> selectedIds,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    NotificationScheduleMode? expectedMode,
  });

  Future<bool> requestRetryGeneration({required int expectedGeneration});

  Future<bool> markCancelled({
    required String id,
    required int revision,
    required DateTime nowUtc,
  });

  Future<bool> markScheduled({
    required String id,
    required int revision,
    required NotificationScheduleMode mode,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
  });

  Future<bool> markRegistrationCancellationPending({
    required String id,
    required int revision,
    required DateTime nowUtc,
  });

  Future<bool> isScheduledPlanConfirmed({
    required ReminderPlan plan,
    required NotificationScheduleMode mode,
  });

  Future<bool> markFired({
    required String id,
    required int revision,
    required DateTime nowUtc,
  });

  Future<bool> markSuppressed({
    required String id,
    required int revision,
    required String reason,
    required DateTime nowUtc,
  });

  Future<bool> markPlannedPayloadInvalid({
    required String id,
    required int revision,
    required DateTime nowUtc,
  });

  Future<void> suppressExpiredPlanned(DateTime nowUtc);

  Future<void> cleanupTerminal({
    required DateTime nowUtc,
    required Duration retention,
  });

  Future<bool> completeGeneration(
    int generation, {
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    ReminderReconcileStatus result = ReminderReconcileStatus.success,
    String? errorCode,
    int capacityWaiting = 0,
  });
}

enum ReminderReconcileStatus { success, partial, failure }

final class ReminderReconcileResult {
  const ReminderReconcileResult({
    required this.scheduled,
    required this.cancelled,
    required this.retryableFailures,
    required this.capacityWaiting,
  });

  final int scheduled;
  final int cancelled;
  final int retryableFailures;
  final int capacityWaiting;
}

final class ReminderReconciler {
  factory ReminderReconciler({
    required ReminderPlanningRepository repository,
    required LocalNotificationScheduler scheduler,
    DateTime Function()? nowUtc,
  }) => ReminderReconciler._(repository, scheduler, nowUtc ?? _systemNowUtc);

  ReminderReconciler._(this._repository, this._scheduler, this._nowUtc);

  final ReminderPlanningRepository _repository;
  final LocalNotificationScheduler _scheduler;
  final DateTime Function() _nowUtc;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();

  Future<int> platformCapacity() async {
    final value = await _scheduler.capacity();
    return value < 0 ? 0 : value;
  }

  Future<ReminderReconcileResult> reconcile({
    required int generation,
    required int expectedCompletedGeneration,
    required ReminderPlanningResult planning,
    required NotificationScheduleMode preferredMode,
  }) async {
    final now = _nowUtc();
    if (!now.isUtc) {
      throw ArgumentError.value(now, 'nowUtc', 'Must return UTC.');
    }

    var cancelled = 0;
    var failures = 0;
    final alreadyAttemptedCancels = <String>{};
    final capacity = await platformCapacity();
    final capabilities = await _scheduler.capabilities();
    final actualPreference =
        preferredMode == NotificationScheduleMode.exact &&
            !capabilities.exactSchedulingAvailable
        ? NotificationScheduleMode.ordinary
        : preferredMode;
    final capacitySelected = planning.withinCapacity.take(capacity).toList();
    final selected = capabilities.canDisplay
        ? capacitySelected
        : const <ReminderPlan>[];
    final selectedIds = <String>{for (final plan in selected) plan.id};
    var prepared = await _repository.preparePlans(
      candidates: planning.candidates,
      selectedIds: selectedIds,
      processedGeneration: generation,
      expectedCompletedGeneration: expectedCompletedGeneration,
      nowUtc: now,
      expectedMode: capabilities.canDisplay ? actualPreference : null,
    );

    if (!prepared.generationAccepted) {
      return const ReminderReconcileResult(
        scheduled: 0,
        cancelled: 0,
        retryableFailures: 0,
        capacityWaiting: 0,
      );
    }

    for (final item in prepared.cancelPending) {
      final key = '${item.id}\u0000${item.revision}';
      if (!alreadyAttemptedCancels.add(key)) {
        continue;
      }
      final success = await _cancel(item, now);
      if (success) {
        cancelled++;
      } else {
        failures++;
      }
    }

    // Successful cancellations may make a higher revision eligible for the
    // same stable ID. Re-read the short-transaction diff before scheduling.
    prepared = await _repository.preparePlans(
      candidates: planning.candidates,
      selectedIds: selectedIds,
      processedGeneration: generation,
      expectedCompletedGeneration: expectedCompletedGeneration,
      nowUtc: now,
      expectedMode: capabilities.canDisplay ? actualPreference : null,
    );
    if (!prepared.generationAccepted) {
      return ReminderReconcileResult(
        scheduled: 0,
        cancelled: cancelled,
        retryableFailures: failures,
        capacityWaiting: 0,
      );
    }

    var scheduled = 0;
    var platformCapacityWaiting = 0;
    var schedulingBlocked = false;
    var blockingErrorCode = capabilities.canDisplay
        ? null
        : capabilities.notificationsAllowed
        ? 'channel_blocked'
        : 'permission_blocked';
    var payloadInvalid = false;
    if (capabilities.canDisplay) {
      for (final plan in prepared.readyToSchedule) {
        NotificationScheduleResult result;
        try {
          result = await _scheduler.schedule(
            NotificationScheduleRequest(
              id: plan.id,
              revision: plan.scheduleRevision,
              fireAtUtc: plan.fireAtUtc,
              expiresAtUtc: plan.expiresAtUtc,
              payloadVersion: plan.payloadVersion,
              payloadJson: plan.payloadJson,
              preferredMode: actualPreference,
            ),
          );
        } on Object {
          failures++;
          continue;
        }
        switch (result.code) {
          case ScheduleResultCode.scheduled:
          case ScheduleResultCode.alreadyExists:
            var persisted = false;
            try {
              persisted = await _repository.markScheduled(
                id: plan.id,
                revision: plan.scheduleRevision,
                mode: result.actualMode!,
                processedGeneration: generation,
                expectedCompletedGeneration: expectedCompletedGeneration,
                nowUtc: now,
              );
            } on Object {
              // The stable platform identity makes the next pass idempotent.
            }
            if (persisted) {
              scheduled++;
            } else if (!await _isScheduledPlanConfirmed(
              plan,
              result.actualMode!,
            )) {
              failures++;
              await _compensateUnconfirmedRegistration(plan, now);
            }
            continue;
          case ScheduleResultCode.payloadRejected:
            try {
              final suppressed = await _repository.markPlannedPayloadInvalid(
                id: plan.id,
                revision: plan.scheduleRevision,
                nowUtc: now,
              );
              if (!suppressed) {
                failures++;
              }
            } on Object {
              failures++;
            }
            payloadInvalid = true;
            continue;
          case ScheduleResultCode.capacityExceeded:
            platformCapacityWaiting++;
            continue;
          case ScheduleResultCode.permissionBlocked:
          case ScheduleResultCode.channelBlocked:
            blockingErrorCode =
                result.code == ScheduleResultCode.permissionBlocked
                ? 'permission_blocked'
                : 'channel_blocked';
            schedulingBlocked = true;
            prepared = await _repository.preparePlans(
              candidates: planning.candidates,
              selectedIds: const {},
              processedGeneration: generation,
              expectedCompletedGeneration: expectedCompletedGeneration,
              nowUtc: now,
            );
            for (final item in prepared.cancelPending) {
              final key = '${item.id}\u0000${item.revision}';
              if (!alreadyAttemptedCancels.add(key)) {
                continue;
              }
              if (await _cancel(item, now)) {
                cancelled++;
              } else {
                failures++;
              }
            }
            await _repository.preparePlans(
              candidates: planning.candidates,
              selectedIds: const {},
              processedGeneration: generation,
              expectedCompletedGeneration: expectedCompletedGeneration,
              nowUtc: now,
            );
            break;
          case ScheduleResultCode.platformFailure:
            failures++;
            continue;
        }
        if (schedulingBlocked) {
          break;
        }
      }
    }

    await _repository.cleanupTerminal(
      nowUtc: now,
      retention: const Duration(days: 14),
    );
    final capacityWaiting =
        planning.candidates.length -
        capacitySelected.length +
        platformCapacityWaiting;
    final errorCode = failures > 0
        ? 'reconcile_retry'
        : blockingErrorCode ??
              (payloadInvalid
                  ? 'payload_invalid'
                  : capacityWaiting > 0
                  ? 'capacity_waiting'
                  : null);
    final status = errorCode == null
        ? ReminderReconcileStatus.success
        : ReminderReconcileStatus.partial;
    await _repository.completeGeneration(
      generation,
      expectedCompletedGeneration: expectedCompletedGeneration,
      nowUtc: now,
      result: status,
      errorCode: errorCode,
      capacityWaiting: capacityWaiting,
    );
    return ReminderReconcileResult(
      scheduled: scheduled,
      cancelled: cancelled,
      retryableFailures: failures,
      capacityWaiting: capacityWaiting,
    );
  }

  Future<bool> _cancel(ReminderProjectionIdentity item, DateTime now) async {
    NotificationCancelResult result;
    try {
      result = await _scheduler.cancel(
        NotificationCancelRequest(id: item.id, revision: item.revision),
      );
    } on Object {
      return false;
    }
    if (!result.succeeded) {
      return false;
    }
    return _repository.markCancelled(
      id: item.id,
      revision: item.revision,
      nowUtc: now,
    );
  }

  Future<void> _compensateUnconfirmedRegistration(
    ReminderPlan plan,
    DateTime now,
  ) async {
    await _repository.markRegistrationCancellationPending(
      id: plan.id,
      revision: plan.scheduleRevision,
      nowUtc: now,
    );
    NotificationCancelResult result;
    try {
      result = await _scheduler.cancel(
        NotificationCancelRequest(id: plan.id, revision: plan.scheduleRevision),
      );
    } on Object {
      result = const NotificationCancelResult(
        code: CancelResultCode.platformFailure,
      );
    }
    if (!result.succeeded) {
      return;
    }
    await _repository.markCancelled(
      id: plan.id,
      revision: plan.scheduleRevision,
      nowUtc: now,
    );
  }

  Future<bool> _isScheduledPlanConfirmed(
    ReminderPlan plan,
    NotificationScheduleMode mode,
  ) async {
    try {
      return await _repository.isScheduledPlanConfirmed(plan: plan, mode: mode);
    } on Object {
      return false;
    }
  }
}
