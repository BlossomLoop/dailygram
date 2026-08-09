import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';

typedef ReminderPlanningCallback =
    Future<ReminderPlanningResult> Function(int platformCapacity);
typedef ReminderModeCallback = Future<NotificationScheduleMode> Function();

final class ReminderCoordinationService {
  factory ReminderCoordinationService({
    required ReminderPlanningRepository repository,
    required ReminderReconciler reconciler,
    required ReminderPlanningCallback plan,
    required ReminderModeCallback preferredMode,
  }) => ReminderCoordinationService._(
    repository,
    reconciler,
    plan,
    preferredMode,
  );

  const ReminderCoordinationService._(
    this._repository,
    this._reconciler,
    this._plan,
    this._preferredMode,
  );

  final ReminderPlanningRepository _repository;
  final ReminderReconciler _reconciler;
  final ReminderPlanningCallback _plan;
  final ReminderModeCallback _preferredMode;

  Future<void> coordinate() async {
    var attemptedSettledRetry = false;
    while (true) {
      final state = await _repository.readRuntimeState();
      if (state.completedGeneration >= state.requestedGeneration) {
        if (state.retryCount == 0 || attemptedSettledRetry) {
          return;
        }
        attemptedSettledRetry = true;
        await _repository.requestRetryGeneration(
          expectedGeneration: state.requestedGeneration,
        );
        continue;
      }
      final capturedGeneration = state.requestedGeneration;
      final expectedCompletedGeneration = state.completedGeneration;
      final capacity = await _reconciler.platformCapacity();
      final planning = await _plan(capacity);
      final mode = await _preferredMode();
      await _reconciler.reconcile(
        generation: capturedGeneration,
        expectedCompletedGeneration: expectedCompletedGeneration,
        planning: planning,
        preferredMode: mode,
      );
    }
  }
}
