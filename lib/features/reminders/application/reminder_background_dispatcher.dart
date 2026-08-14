import 'dart:ui';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/production_database_opener.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_headless_composition_root.dart';
import 'package:dailygram/features/reminders/application/reminder_work_request_service.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_scheduler.dart';
import 'package:dailygram/features/widgets/data/method_channel_widget_refresh_gateway.dart';
import 'package:workmanager/workmanager.dart';

export 'reminder_generation.dart' show reminderBackgroundMaxGeneration;
export 'reminder_headless_composition_root.dart' show ReminderHeadlessRunResult;
export 'reminder_work_request_service.dart';

typedef ReminderHeadlessRun =
    Future<ReminderHeadlessRunResult> Function(int generation);
typedef ReminderPeriodicRun = Future<ReminderHeadlessRunResult> Function();
typedef ReminderReconciledCallback = Future<void> Function();

final class ReminderBackgroundTaskRunner {
  factory ReminderBackgroundTaskRunner({
    required ReminderHeadlessRun run,
    ReminderPeriodicRun? runPeriodic,
    ReminderReconciledCallback? onReconciled,
  }) => ReminderBackgroundTaskRunner._(run, runPeriodic, onReconciled);

  const ReminderBackgroundTaskRunner._(
    this._run,
    this._runPeriodic,
    this._onReconciled,
  );

  final ReminderHeadlessRun _run;
  final ReminderPeriodicRun? _runPeriodic;
  final ReminderReconciledCallback? _onReconciled;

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
      final result = await _run(generation);
      if (result == ReminderHeadlessRunResult.success) {
        try {
          await _onReconciled?.call();
        } on Object {
          // Widget refresh is derived state and cannot invalidate reconciliation.
        }
      }
      return result;
    } on Object {
      return ReminderHeadlessRunResult.retry;
    }
  }
}

final class ReminderBackgroundPermanentFailure implements Exception {
  const ReminderBackgroundPermanentFailure();
}

ReminderBackgroundTaskRunner createReminderBackgroundTaskRunner({
  ReminderHeadlessPlatform platform = const DailygramReminderHeadlessPlatform(),
  AppDatabaseMigrationFactory? migrationDatabaseFactory,
  DateTime Function()? nowUtc,
  LocalNotificationScheduler scheduler =
      const MethodChannelNotificationScheduler(),
  ReminderOneOffWorkRegistrar? registerOneOff,
  ReminderPeriodicWorkRegistrar? registerPeriodic,
}) {
  final effectiveMigrationDatabaseFactory =
      migrationDatabaseFactory ??
      (context) => AppDatabase.production(migrationContext: context);
  final root = ReminderHeadlessCompositionRoot(
    migrationDatabaseFactory: effectiveMigrationDatabaseFactory,
    platform: platform,
    scheduler: scheduler,
    nowUtc: nowUtc,
  );
  final workRequests = ReminderWorkRequestService.production(
    productionDatabaseOpener: createReminderHeadlessDatabaseOpener(
      platform: platform,
      nowUtc: nowUtc,
      databaseFactory: effectiveMigrationDatabaseFactory,
    ),
    registerOneOff: registerOneOff,
    registerPeriodic: registerPeriodic,
  );
  return ReminderBackgroundTaskRunner(
    run: (generation) => workRequests.runOneOff(
      generation: generation,
      reconcile: (value) => root.run(generation: value),
    ),
    runPeriodic: workRequests.runPeriodic,
    onReconciled: const MethodChannelWidgetRefreshGateway().refresh,
  );
}

@pragma('vm:entry-point')
void reminderBackgroundDispatcher() {
  DartPluginRegistrant.ensureInitialized();
  final runner = createReminderBackgroundTaskRunner();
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
