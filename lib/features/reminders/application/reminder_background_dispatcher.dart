import 'dart:ui';

import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:dailygram/features/reminders/application/reminder_work_request_service.dart';
import 'package:workmanager/workmanager.dart';

export 'reminder_generation.dart' show reminderBackgroundMaxGeneration;
export 'reminder_headless_composition_root.dart' show ReminderHeadlessRunResult;
export 'reminder_work_request_service.dart';

typedef ReminderHeadlessRun =
    Future<ReminderHeadlessRunResult> Function(int generation);
typedef ReminderPeriodicRun = Future<ReminderHeadlessRunResult> Function();

final class ReminderBackgroundTaskRunner {
  factory ReminderBackgroundTaskRunner({
    required ReminderHeadlessRun run,
    ReminderPeriodicRun? runPeriodic,
  }) => ReminderBackgroundTaskRunner._(run, runPeriodic);

  const ReminderBackgroundTaskRunner._(this._run, this._runPeriodic);

  final ReminderHeadlessRun _run;
  final ReminderPeriodicRun? _runPeriodic;

  Future<ReminderHeadlessRunResult> run(
    String taskName,
    Map<String, dynamic>? inputData,
  ) async {
    if (taskName == reminderBackgroundPeriodicTaskName) {
      if (inputData == null || inputData.isNotEmpty || _runPeriodic == null) {
        return ReminderHeadlessRunResult.failure;
      }
      try {
        return await _runPeriodic();
      } on Object {
        return ReminderHeadlessRunResult.retry;
      }
    }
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
  final workRequests = ReminderWorkRequestService.production();
  final runner = ReminderBackgroundTaskRunner(
    run: (generation) => workRequests.runOneOff(
      generation: generation,
      reconcile: (value) => root.run(generation: value),
    ),
    runPeriodic: workRequests.runPeriodic,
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
