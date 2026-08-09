import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:dailygram_reminder_android/dailygram_reminder_android.dart';
import 'package:timezone/timezone.dart' as timezone;

enum ReminderHeadlessRunResult { success, retry, failure }

final class ReminderHeadlessPlatformProbe {
  const ReminderHeadlessPlatformProbe({required this.timezoneId});

  final String timezoneId;
}

abstract interface class ReminderHeadlessPlatform {
  Future<ReminderHeadlessPlatformProbe> probe();

  Future<int> capacity();

  Future<void> runCanary({required int generation});
}

final class ReminderHeadlessCompositionRoot {
  factory ReminderHeadlessCompositionRoot({
    required AppDatabase Function() databaseFactory,
    required ReminderHeadlessPlatform platform,
    DateTime Function()? nowUtc,
    bool closeDatabase = true,
  }) => ReminderHeadlessCompositionRoot._(
    databaseFactory,
    platform,
    nowUtc ?? _systemNowUtc,
    closeDatabase,
  );

  const ReminderHeadlessCompositionRoot._(
    this._databaseFactory,
    this._platform,
    this._nowUtc,
    this.closeDatabase,
  );

  factory ReminderHeadlessCompositionRoot.production() =>
      ReminderHeadlessCompositionRoot(
        databaseFactory: AppDatabase.production,
        platform: const _DailygramReminderHeadlessPlatform(),
      );

  final AppDatabase Function() _databaseFactory;
  final ReminderHeadlessPlatform _platform;
  final DateTime Function() _nowUtc;
  final bool closeDatabase;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();

  Future<ReminderHeadlessRunResult> run({required int generation}) async {
    AppDatabase? database;
    try {
      database = _databaseFactory();
      await database.customSelect('SELECT 1').getSingle();
      final repository = DriftReminderPlanningRepository(database);
      final runtime = await repository.readRuntimeState();
      var processedGeneration = generation;
      var expectedCompletedGeneration = runtime.completedGeneration;
      if (runtime.completedGeneration >= runtime.requestedGeneration) {
        if (generation > runtime.requestedGeneration) {
          return ReminderHeadlessRunResult.failure;
        }
        if (runtime.retryCount == 0) {
          return ReminderHeadlessRunResult.success;
        }
        if (runtime.requestedGeneration == reminderBackgroundMaxGeneration) {
          return ReminderHeadlessRunResult.failure;
        }
        final advanced = await repository.requestRetryGeneration(
          expectedGeneration: runtime.requestedGeneration,
        );
        if (!advanced) {
          return ReminderHeadlessRunResult.success;
        }
        expectedCompletedGeneration = runtime.requestedGeneration;
        processedGeneration = runtime.requestedGeneration + 1;
      } else {
        final resumesPendingRetry =
            generation <= runtime.completedGeneration &&
            runtime.requestedGeneration == runtime.completedGeneration + 1 &&
            runtime.retryCount > 0;
        if (generation < runtime.requestedGeneration && !resumesPendingRetry) {
          return ReminderHeadlessRunResult.success;
        }
        if (generation > runtime.requestedGeneration) {
          return ReminderHeadlessRunResult.failure;
        }
        if (resumesPendingRetry) {
          processedGeneration = runtime.requestedGeneration;
        }
      }

      final probe = await _platform.probe();
      final now = _nowUtc();
      if (!now.isUtc) {
        return ReminderHeadlessRunResult.failure;
      }
      final snapshot = await DriftReminderPlanningSnapshotRepository(database)
          .load(
            capturedAtUtc: now,
            timezoneId: probe.timezoneId,
            platformCapacity: 0,
          );
      final planning = const ReminderPlanner().plan(snapshot);
      final reportedCapacity = await _platform.capacity();
      if (reportedCapacity < 0) {
        return ReminderHeadlessRunResult.failure;
      }
      await _platform.runCanary(generation: processedGeneration);
      final result =
          await ReminderReconciler(
            repository: repository,
            scheduler: const _TaskZeroScheduler(),
            nowUtc: () => now,
          ).reconcile(
            generation: processedGeneration,
            expectedCompletedGeneration: expectedCompletedGeneration,
            planning: planning,
            preferredMode: NotificationScheduleMode.ordinary,
          );
      return result.retryableFailures == 0
          ? ReminderHeadlessRunResult.success
          : ReminderHeadlessRunResult.retry;
    } on UnsupportedDatabaseVersionException {
      return ReminderHeadlessRunResult.failure;
    } on FormatException {
      return ReminderHeadlessRunResult.failure;
    } on timezone.LocationNotFoundException {
      return ReminderHeadlessRunResult.failure;
    } on ArgumentError {
      return ReminderHeadlessRunResult.failure;
    } on Object {
      return ReminderHeadlessRunResult.retry;
    } finally {
      if (closeDatabase) {
        await database?.close();
      }
    }
  }
}

final class _DailygramReminderHeadlessPlatform
    implements ReminderHeadlessPlatform {
  const _DailygramReminderHeadlessPlatform();

  static const DailygramReminderAndroid _plugin = DailygramReminderAndroid();

  @override
  Future<ReminderHeadlessPlatformProbe> probe() async {
    final value = await _plugin.probe();
    return ReminderHeadlessPlatformProbe(timezoneId: value.timezoneId);
  }

  @override
  Future<int> capacity() => _plugin.capacity();

  @override
  Future<void> runCanary({required int generation}) =>
      _plugin.runCanary(generation: generation);
}

final class _TaskZeroScheduler implements LocalNotificationScheduler {
  const _TaskZeroScheduler();

  @override
  Future<int> capacity() async => 0;

  @override
  Future<NotificationSchedulerCapabilities> capabilities() async =>
      const NotificationSchedulerCapabilities(
        notificationsAllowed: true,
        channelEnabled: true,
        exactSchedulingAvailable: false,
      );

  @override
  Future<NotificationScheduleResult> schedule(
    NotificationScheduleRequest request,
  ) async =>
      NotificationScheduleResult(code: ScheduleResultCode.platformFailure);

  @override
  Future<NotificationCancelResult> cancel(
    NotificationCancelRequest request,
  ) async =>
      const NotificationCancelResult(code: CancelResultCode.platformFailure);
}
