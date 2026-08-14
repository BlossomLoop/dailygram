import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/production_database_opener.dart';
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

ProductionDatabaseOpener createReminderHeadlessDatabaseOpener({
  required ReminderHeadlessPlatform platform,
  DateTime Function()? nowUtc,
  AppDatabaseMigrationFactory? databaseFactory,
}) {
  return () async {
    final probe = await platform.probe();
    return openProductionDatabaseForTimezone(
      timezoneId: probe.timezoneId,
      nowUtc: nowUtc,
      databaseFactory: databaseFactory,
    );
  };
}

final class ReminderHeadlessCompositionRoot {
  factory ReminderHeadlessCompositionRoot({
    AppDatabase Function()? databaseFactory,
    AppDatabase Function(DatabaseMigrationContext context)?
    migrationDatabaseFactory,
    required ReminderHeadlessPlatform platform,
    required LocalNotificationScheduler scheduler,
    DateTime Function()? nowUtc,
    bool closeDatabase = true,
  }) {
    if ((databaseFactory == null) == (migrationDatabaseFactory == null)) {
      throw ArgumentError('Provide exactly one database factory.');
    }
    return ReminderHeadlessCompositionRoot._(
      databaseFactory,
      migrationDatabaseFactory,
      platform,
      scheduler,
      nowUtc ?? _systemNowUtc,
      closeDatabase,
    );
  }

  const ReminderHeadlessCompositionRoot._(
    this._databaseFactory,
    this._migrationDatabaseFactory,
    this._platform,
    this._scheduler,
    this._nowUtc,
    this.closeDatabase,
  );

  factory ReminderHeadlessCompositionRoot.production({
    ReminderHeadlessPlatform platform =
        const DailygramReminderHeadlessPlatform(),
  }) => ReminderHeadlessCompositionRoot(
    migrationDatabaseFactory: (context) =>
        AppDatabase.production(migrationContext: context),
    platform: platform,
    scheduler: const MethodChannelNotificationScheduler(),
  );

  final AppDatabase Function()? _databaseFactory;
  final AppDatabase Function(DatabaseMigrationContext context)?
  _migrationDatabaseFactory;
  final ReminderHeadlessPlatform _platform;
  final LocalNotificationScheduler _scheduler;
  final DateTime Function() _nowUtc;
  final bool closeDatabase;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();
  static const _maxConvergencePasses = 8;

  Future<ReminderHeadlessRunResult> run({required int generation}) async {
    AppDatabase? database;
    try {
      ReminderHeadlessPlatformProbe? openingProbe;
      DateTime? openingNow;
      final migrationFactory = _migrationDatabaseFactory;
      if (migrationFactory == null) {
        database = _databaseFactory!();
      } else {
        openingProbe = await _platform.probe();
        openingNow = _nowUtc();
        database = await openProductionDatabaseForTimezone(
          timezoneId: openingProbe.timezoneId,
          nowUtc: () => openingNow!,
          databaseFactory: migrationFactory,
        );
      }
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
        final probe = openingProbe ?? await _platform.probe();
        openingProbe = null;
        final now = openingNow ?? _nowUtc();
        openingNow = null;
        _validatePlatformTime(probe, now);
        final reportedCapacity = await _platform.capacity();
        if (reportedCapacity < 0) {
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

  static void _validatePlatformTime(
    ReminderHeadlessPlatformProbe probe,
    DateTime nowUtc,
  ) {
    if (!nowUtc.isUtc) {
      throw ArgumentError.value(nowUtc, 'nowUtc');
    }
    initializeTimezoneData();
    final timezoneId = probe.timezoneId.trim();
    timezone.getLocation(timezoneId == 'UTC' ? 'Etc/UTC' : timezoneId);
  }
}

final class DailygramReminderHeadlessPlatform
    implements ReminderHeadlessPlatform {
  const DailygramReminderHeadlessPlatform();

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
