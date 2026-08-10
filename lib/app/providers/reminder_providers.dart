import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/application/reminder_lifecycle_coordinator.dart';
import 'package:dailygram/features/reminders/application/reminder_work_request_service.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef ReminderGenerationEnqueue = Future<void> Function(int generation);

final newHabitReminderDraftProvider = FutureProvider.autoDispose((ref) async {
  final preferences = await ref.watch(appPreferencesProvider.future);
  return ReminderFormDraft.defaults(
    followUpDefault: preferences.followUpDefault,
  );
});

final habitReminderConfigProvider = FutureProvider.autoDispose
    .family<ReminderConfig, String>((ref, habitId) {
      return ref.watch(reminderConfigRepositoryProvider).load(habitId);
    });

final reminderGenerationEnqueueProvider = Provider<ReminderGenerationEnqueue>(
  (ref) =>
      (generation) => enqueueReminderBackgroundWork(generation: generation),
);

final reminderLifecycleCoordinatorProvider = Provider(
  (ref) => ReminderLifecycleCoordinator(
    readCapabilities: ref
        .watch(reminderSettingsGatewayProvider)
        .readCapabilities,
    advanceGeneration: () => DriftReminderPlanningRepository(
      ref.read(appDatabaseProvider),
    ).advanceSystemGeneration(),
    enqueueGeneration: ref.watch(reminderGenerationEnqueueProvider),
  ),
);

final reminderLifecycleResumeProvider = Provider<ReminderLifecycleResume>(
  (ref) => ref.watch(reminderLifecycleCoordinatorProvider).onResumed,
);
