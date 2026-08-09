import 'dart:ui';

import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:workmanager/workmanager.dart';

export 'reminder_generation.dart' show reminderBackgroundMaxGeneration;
export 'reminder_headless_composition_root.dart' show ReminderHeadlessRunResult;

const reminderBackgroundTaskName = 'dailygram.reminder.reconcile.v1';
const reminderBackgroundUniqueWorkName = 'dailygram.reminder.reconcile';
const reminderBackgroundGenerationInputKey = 'generation';

final class ReminderBackgroundWorkRequest {
  ReminderBackgroundWorkRequest({
    required this.uniqueName,
    required this.taskName,
    required Map<String, dynamic> inputData,
    required this.updateExisting,
  }) : inputData = Map.unmodifiable(inputData);

  final String uniqueName;
  final String taskName;
  final Map<String, dynamic> inputData;
  final bool updateExisting;
}

typedef ReminderOneOffWorkRegistrar =
    Future<void> Function(ReminderBackgroundWorkRequest request);

Future<void> enqueueReminderBackgroundWork({
  required int generation,
  ReminderOneOffWorkRegistrar? register,
}) {
  if (generation < 0 || generation > reminderBackgroundMaxGeneration) {
    throw ArgumentError.value(generation, 'generation');
  }
  final request = ReminderBackgroundWorkRequest(
    uniqueName: reminderBackgroundUniqueWorkName,
    taskName: reminderBackgroundTaskName,
    inputData: {reminderBackgroundGenerationInputKey: generation},
    updateExisting: true,
  );
  return (register ?? _registerReminderOneOffWork)(request);
}

Future<void> _registerReminderOneOffWork(
  ReminderBackgroundWorkRequest request,
) => Workmanager().registerOneOffTask(
  request.uniqueName,
  request.taskName,
  inputData: request.inputData,
  existingWorkPolicy: ExistingWorkPolicy.update,
);

typedef ReminderHeadlessRun =
    Future<ReminderHeadlessRunResult> Function(int generation);

final class ReminderBackgroundTaskRunner {
  factory ReminderBackgroundTaskRunner({required ReminderHeadlessRun run}) =>
      ReminderBackgroundTaskRunner._(run);

  const ReminderBackgroundTaskRunner._(this._run);

  final ReminderHeadlessRun _run;

  Future<ReminderHeadlessRunResult> run(
    String taskName,
    Map<String, dynamic>? inputData,
  ) async {
    if (taskName != reminderBackgroundTaskName ||
        inputData == null ||
        inputData.keys.toSet().difference(const {
          reminderBackgroundGenerationInputKey,
        }).isNotEmpty) {
      return ReminderHeadlessRunResult.failure;
    }
    final generation = inputData[reminderBackgroundGenerationInputKey];
    if (generation is! int ||
        generation < 0 ||
        generation > reminderBackgroundMaxGeneration) {
      return ReminderHeadlessRunResult.failure;
    }
    try {
      return await _run(generation);
    } on Object {
      return ReminderHeadlessRunResult.retry;
    }
  }
}

final class ReminderBackgroundPermanentFailure implements Exception {
  const ReminderBackgroundPermanentFailure();
}

@pragma('vm:entry-point')
void reminderBackgroundDispatcher() {
  DartPluginRegistrant.ensureInitialized();
  final root = ReminderHeadlessCompositionRoot.production();
  final runner = ReminderBackgroundTaskRunner(
    run: (generation) => root.run(generation: generation),
  );
  Workmanager().executeTask((taskName, inputData) async {
    final result = await runner.run(taskName, inputData);
    return switch (result) {
      ReminderHeadlessRunResult.success => true,
      ReminderHeadlessRunResult.retry => false,
      ReminderHeadlessRunResult.failure =>
        throw const ReminderBackgroundPermanentFailure(),
    };
  });
}
