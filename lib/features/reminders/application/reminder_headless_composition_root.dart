import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_scheduler.dart';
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
    required LocalNotificationScheduler scheduler,
    DateTime Function()? nowUtc,
    bool closeDatabase = true,
  }) => ReminderHeadlessCompositionRoot._(
    databaseFactory,
    platform,
    scheduler,
    nowUtc ?? _systemNowUtc,
    closeDatabase,
  );

  const ReminderHeadlessCompositionRoot._(
    this._databaseFactory,
    this._platform,
    this._scheduler,
    this._nowUtc,
    this.closeDatabase,
  );

  factory ReminderHeadlessCompositionRoot.production() =>
      ReminderHeadlessCompositionRoot(
        databaseFactory: AppDatabase.production,
        platform: const _DailygramReminderHeadlessPlatform(),
        scheduler: const MethodChannelNotificationScheduler(),
      );

  final AppDatabase Function() _databaseFactory;
  final ReminderHeadlessPlatform _platform;
  final LocalNotificationScheduler _scheduler;
  final DateTime Function() _nowUtc;
  final bool closeDatabase;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();
  static const _maxConvergencePasses = 8;

  Future<ReminderHeadlessRunResult> run({required int generation}) async {
    AppDatabase? database;
    try {
      database = _databaseFactory();
      await database.customSelect('SELECT 1').getSingle();
      final repository = DriftReminderPlanningRepository(database);
      var admitted = false;
      var attemptedSettledRetry = false;
      for (var pass = 0; pass < _maxConvergencePasses; pass++) {
        final runtime = await repository.readRuntimeState();
        if (!admitted) {
          if (generation > runtime.requestedGeneration) {
            return ReminderHeadlessRunResult.failure;
          }
          if (runtime.completedGeneration < runtime.requestedGeneration) {
            final resumesPendingRetry =
                generation <= runtime.completedGeneration &&
                runtime.requestedGeneration ==
                    runtime.completedGeneration + 1 &&
                runtime.retryCount > 0;
            if (generation < runtime.requestedGeneration &&
                !resumesPendingRetry) {
              return ReminderHeadlessRunResult.success;
            }
          }
          admitted = true;
        }
        if (runtime.completedGeneration >= runtime.requestedGeneration) {
          if (runtime.retryCount == 0 || attemptedSettledRetry) {
            return ReminderHeadlessRunResult.success;
          }
          if (runtime.requestedGeneration == reminderBackgroundMaxGeneration) {
            return ReminderHeadlessRunResult.failure;
          }
          attemptedSettledRetry = true;
          final advanced = await repository.requestRetryGeneration(
            expectedGeneration: runtime.requestedGeneration,
          );
          if (!advanced) continue;
          continue;
        }

        final processedGeneration = runtime.requestedGeneration;
        final probe = await _platform.probe();
        initializeTimezoneData();
        final timezoneId = probe.timezoneId.trim();
        timezone.getLocation(timezoneId == 'UTC' ? 'Etc/UTC' : timezoneId);
        final reportedCapacity = await _platform.capacity();
        if (reportedCapacity < 0) {
          return ReminderHeadlessRunResult.failure;
        }
        final now = _nowUtc();
        if (!now.isUtc) {
          return ReminderHeadlessRunResult.failure;
        }
        final snapshot = await DriftReminderPlanningSnapshotRepository(database)
            .load(
              capturedAtUtc: now,
              timezoneId: probe.timezoneId,
              platformCapacity: reportedCapacity,
            );
        final planning = const ReminderPlanner(
          anniversaryOccurrenceService: AnniversaryOccurrenceService(
            lunarCalendar: LunarCalendarAdapter(),
          ),
        ).plan(snapshot);
        final preferences = await DriftAppSettingsRepository(database).load();
        final preferredMode = switch (preferences.reminderPrecisionMode) {
          ReminderPrecisionMode.ordinary => NotificationScheduleMode.ordinary,
          ReminderPrecisionMode.exactPreferred =>
            NotificationScheduleMode.exact,
        };
        await _platform.runCanary(generation: processedGeneration);
        final result =
            await ReminderReconciler(
              repository: repository,
              scheduler: _scheduler,
              nowUtc: () => now,
            ).reconcile(
              generation: processedGeneration,
              expectedCompletedGeneration: runtime.completedGeneration,
              planning: planning,
              preferredMode: preferredMode,
            );
        if (result.retryableFailures != 0) {
          return ReminderHeadlessRunResult.retry;
        }
      }
      return ReminderHeadlessRunResult.retry;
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
