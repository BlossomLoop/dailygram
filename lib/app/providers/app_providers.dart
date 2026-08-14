import 'dart:async';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/core/time/method_channel_device_time_context_source.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/data/drift_anniversary_repository.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_repository.dart';
import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/application/habit_schedule_preview.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as schedule_domain;
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/application/reminder_config_initializer.dart';
import 'package:dailygram/features/reminders/application/reminder_diagnostics_controller.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/features/reminders/application/reminder_work_request_service.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_diagnostics_reader.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_launch_source.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_settings_reader.dart';
import 'package:dailygram/features/reminders/data/method_channel_reminder_settings_gateway.dart';
import 'package:dailygram/features/reminders/domain/reminder_config_repository.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/application/habit_statistics_store.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/statistics/data/drift_statistics_read_repository.dart';
import 'package:dailygram/features/statistics/data/statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/today/application/today_projection_service.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/today/data/drift_today_read_repository.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:dailygram/features/today/domain/today_read_repository.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:dailygram/features/widgets/data/method_channel_widget_refresh_gateway.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

typedef AppDatabaseFactory = AppDatabase Function();
typedef UtcNow = DateTime Function();
typedef UuidV4 = String Function();
typedef BusinessDateResolver = Future<BusinessDate> Function();
typedef BusinessTimeSnapshot = ({
  BusinessDate businessDate,
  DateTime capturedAtUtc,
  String timezoneId,
  int rolloverMinute,
});

final appDatabaseFactoryProvider = Provider<AppDatabaseFactory>(
  (ref) =>
      () => throw StateError(
        'The production database must be opened before ProviderScope starts.',
      ),
);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = ref.watch(appDatabaseFactoryProvider)();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>(
  (ref) => DriftAppSettingsRepository(ref.watch(appDatabaseProvider)),
);

final appPreferencesProvider = StreamProvider<AppPreferences>(
  (ref) => ref.watch(appSettingsRepositoryProvider).watch(),
  retry: (_, _) => null,
);

final reminderConfigRepositoryProvider = Provider<ReminderConfigRepository>(
  (ref) => DriftReminderConfigRepository(ref.watch(appDatabaseProvider)),
);

final anniversaryRepositoryProvider = Provider<AnniversaryRepository>(
  (ref) => DriftAnniversaryRepository(ref.watch(appDatabaseProvider)),
);

final allAnniversariesProvider = FutureProvider(
  (ref) => ref.watch(anniversaryRepositoryProvider).list(),
);

final anniversaryByIdProvider = FutureProvider.family(
  (ref, String anniversaryId) =>
      ref.watch(anniversaryRepositoryProvider).getById(anniversaryId),
);

final anniversaryProjectionServiceProvider =
    Provider<AnniversaryProjectionService>(
      (ref) => AnniversaryProjectionService(
        AnniversaryOccurrenceService(
          lunarCalendar: const LunarCalendarAdapter(),
        ),
      ),
    );

final anniversaryLocalTodayProvider = Provider<LocalDate>((ref) {
  final local = ref.watch(utcNowProvider)().toLocal();
  return LocalDate(local.year, local.month, local.day);
});

final anniversaryListProjectionProvider = FutureProvider((ref) async {
  final values = await ref.watch(allAnniversariesProvider.future);
  return ref
      .watch(anniversaryProjectionServiceProvider)
      .list(values, today: ref.watch(anniversaryLocalTodayProvider));
});

final anniversaryDetailProjectionProvider = FutureProvider.family((
  ref,
  String anniversaryId,
) async {
  final value = await ref.watch(anniversaryByIdProvider(anniversaryId).future);
  if (value == null) return null;
  return ref.watch(anniversaryProjectionServiceProvider).list([
    value,
  ], today: ref.watch(anniversaryLocalTodayProvider)).single;
});

final todayAnniversaryProjectionProvider = FutureProvider((ref) async {
  final values = await ref.watch(allAnniversariesProvider.future);
  return ref
      .watch(anniversaryProjectionServiceProvider)
      .today(values, today: ref.watch(anniversaryLocalTodayProvider));
});

final notificationLaunchSourceProvider = Provider<NotificationLaunchSource>((
  ref,
) {
  final source = MethodChannelNotificationLaunchSource();
  ref.onDispose(() => unawaited(source.dispose()));
  return source;
});

final pendingNotificationTargetProvider = Provider<PendingNotificationTarget>((
  ref,
) {
  final coordinator = PendingNotificationTarget(
    source: ref.watch(notificationLaunchSourceProvider),
    habitLookup: (habitId) =>
        ref.read(habitRepositoryProvider).getById(habitId),
    anniversaryLookup: (anniversaryId) =>
        ref.read(anniversaryRepositoryProvider).getById(anniversaryId),
  );
  ref.onDispose(() => unawaited(coordinator.dispose()));
  return coordinator;
});

final reminderConfigInitializerProvider = Provider<ReminderConfigInitializer>(
  (ref) => ReminderConfigInitializer(
    settingsRepository: ref.watch(appSettingsRepositoryProvider),
    configRepository: ref.watch(reminderConfigRepositoryProvider),
  ),
);

final reminderSettingsGatewayProvider = Provider<ReminderSettingsGateway>(
  (ref) => const MethodChannelReminderSettingsGateway(),
);

final reminderSettingsReaderProvider = Provider<DriftReminderSettingsReader>(
  (ref) => DriftReminderSettingsReader(ref.watch(appDatabaseProvider)),
);

final reminderSettingsEnqueueProvider = Provider<ReminderGenerationEnqueue>(
  (ref) =>
      (generation) => enqueueReminderBackgroundWork(generation: generation),
);

final reminderSettingsControllerProvider =
    ChangeNotifierProvider.autoDispose<ReminderSettingsController>((ref) {
      final reader = ref.watch(reminderSettingsReaderProvider);
      return ReminderSettingsController(
        gateway: ref.watch(reminderSettingsGatewayProvider),
        settingsRepository: ref.watch(appSettingsRepositoryProvider),
        readEnabledHabitCount: reader.readEnabledHabitCount,
        readRequestedGeneration: reader.readRequestedGeneration,
        enqueueGeneration: ref.watch(reminderSettingsEnqueueProvider),
      );
    });

final reminderDiagnosticsControllerProvider =
    ChangeNotifierProvider.autoDispose<ReminderDiagnosticsController>((ref) {
      return ReminderDiagnosticsController(
        DriftReminderDiagnosticsReader(ref.watch(appDatabaseProvider)),
      );
    });

final widgetRefreshGatewayProvider = Provider<WidgetRefreshGateway>(
  (ref) => const MethodChannelWidgetRefreshGateway(),
);

final habitRepositoryProvider = Provider<HabitRepository>(
  (ref) => DriftHabitRepository(ref.watch(appDatabaseProvider)),
);

final allHabitsProvider = FutureProvider(
  (ref) => ref.watch(habitRepositoryProvider).list(),
);

final habitByIdProvider = FutureProvider.family(
  (ref, String habitId) => ref.watch(habitRepositoryProvider).getById(habitId),
);

final habitScheduleForEditProvider = FutureProvider.autoDispose
    .family<schedule_domain.HabitScheduleVersion?, String>((
      ref,
      String habitId,
    ) async {
      final habit = await ref.watch(habitByIdProvider(habitId).future);
      if (habit == null) return null;
      final today = await ref.watch(currentBusinessDateProvider.future);
      final onDate = habit.startsOn > today ? habit.startsOn : today;
      return ref
          .watch(scheduleRepositoryProvider)
          .resolveEffective(habitId: habitId, onDate: onDate);
    });

final habitScheduleEffectiveDateProvider = FutureProvider.autoDispose.family((
  ref,
  String habitId,
) async {
  final habit = await ref.watch(habitByIdProvider(habitId).future);
  final currentSchedule = await ref.watch(
    habitScheduleForEditProvider(habitId).future,
  );
  if (habit == null || currentSchedule == null) {
    throw StateError('Habit schedule is unavailable.');
  }
  final today = await ref.watch(currentBusinessDateProvider.future);
  final thisMonday = today.addDays(1 - today.weekday);
  var hasCurrentWeekRecord = false;
  if (today.weekday == DateTime.monday) {
    final records = await ref
        .watch(recordRepositoryProvider)
        .listInRange(
          habitId: habitId,
          fromInclusive: thisMonday,
          toInclusive: thisMonday.addDays(6),
        );
    hasCurrentWeekRecord = records.isNotEmpty;
  }
  return previewWeeklyQuotaEffectiveDate(
    today: today,
    habitStartsOn: habit.startsOn,
    currentSchedule: currentSchedule,
    hasCurrentWeekRecord: hasCurrentWeekRecord,
  );
}, retry: (_, _) => null);

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => DriftScheduleRepository(ref.watch(appDatabaseProvider)),
);

final pauseRepositoryProvider = Provider<PauseRepository>(
  (ref) => DriftPauseRepository(ref.watch(appDatabaseProvider)),
);

final recordRepositoryProvider = Provider<RecordRepository>(
  (ref) => DriftRecordRepository(ref.watch(appDatabaseProvider)),
);

final historicalRecordProvider = FutureProvider.autoDispose.family((
  ref,
  HistoricalRecordKey key,
) {
  return ref
      .watch(recordRepositoryProvider)
      .getByDate(habitId: key.habitId, businessDate: key.businessDate);
}, retry: (_, _) => null);

final todayReadRepositoryProvider = Provider<TodayReadRepository>(
  (ref) => DriftTodayReadRepository(ref.watch(appDatabaseProvider)),
);

final statisticsReadRepositoryProvider = Provider<StatisticsReadRepository>(
  (ref) => DriftStatisticsReadRepository(ref.watch(appDatabaseProvider)),
);

final habitStatisticsStoreProvider = Provider<HabitStatisticsStore>((ref) {
  return HabitStatisticsStore(
    readerFactory: () => ref.read(statisticsReadRepositoryProvider),
  );
});

final statisticsProjectionServiceProvider =
    Provider<StatisticsProjectionService>(
      (ref) => const StatisticsProjectionService(),
    );

final calendarProjectionServiceProvider = Provider<CalendarProjectionService>(
  (ref) => const CalendarProjectionService(),
);

final _statisticsRequestGenerationProvider = Provider(
  (ref) => StatisticsRequestGeneration(),
);

final habitProjectionInvalidatorProvider = Provider<HabitProjectionInvalidator>(
  (ref) => DefaultHabitProjectionInvalidator(
    target: ref.watch(habitStatisticsStoreProvider),
    onInvalidate: (key) {
      scheduleMicrotask(() {
        if (!ref.mounted) return;
        switch (key) {
          case CalendarMonthKey value:
            ref.invalidate(calendarMonthProvider(value));
          case StatisticsPeriodKey value:
            ref.invalidate(statisticsPeriodProvider(value));
            ref.invalidate(statisticsOverviewProvider(value));
          case HabitTrendKey value:
            ref.invalidate(habitTrendProvider(value));
          case HabitLifetimeKey value:
            ref.invalidate(habitLifetimeProvider(value));
        }
      });
    },
  ),
);

final statisticsPeriodProvider = FutureProvider.autoDispose
    .family<PeriodStatistics, StatisticsPeriodKey>((ref, key) async {
      return _loadStatisticsProjection(ref, key, () async {
        final today = await ref.watch(currentBusinessDateProvider.future);
        final habits = await ref.watch(allHabitsProvider.future);
        final activeHabitIds = habits
            .where((habit) => habit.status == HabitStatus.active)
            .map((habit) => habit.id)
            .toSet();
        final snapshot = await ref
            .watch(statisticsReadRepositoryProvider)
            .loadPeriod(
              habitIds: activeHabitIds,
              fromInclusive: key.projectionFromInclusive,
              toInclusive: key.projectionToInclusive,
            );
        return ref
            .watch(statisticsProjectionServiceProvider)
            .projectPeriod(snapshot: snapshot, key: key, asOf: today);
      });
    }, retry: (_, _) => null);

final statisticsOverviewProvider = FutureProvider.autoDispose
    .family<StatisticsOverview, StatisticsPeriodKey>((ref, key) async {
      return _loadStatisticsProjection(ref, key, () async {
        final today = await ref.watch(currentBusinessDateProvider.future);
        final habits = await ref.watch(allHabitsProvider.future);
        final snapshot = await ref
            .watch(statisticsReadRepositoryProvider)
            .loadPeriod(
              habitIds: habits.map((habit) => habit.id).toSet(),
              fromInclusive: key.projectionFromInclusive,
              toInclusive: key.projectionToInclusive,
            );
        return ref
            .watch(statisticsProjectionServiceProvider)
            .projectOverview(snapshot: snapshot, key: key, asOf: today);
      }, generationKey: (_StatisticsProjectionFamily.overview, key));
    }, retry: (_, _) => null);

final calendarMonthProvider = FutureProvider.autoDispose
    .family<CalendarMonthProjection, CalendarMonthKey>((ref, key) async {
      return _loadStatisticsProjection(ref, key, () async {
        final today = await ref.watch(currentBusinessDateProvider.future);
        final habits = await ref.watch(allHabitsProvider.future);
        final periodKey = StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: key.fromInclusive,
        );
        final snapshot = await ref
            .watch(statisticsReadRepositoryProvider)
            .loadPeriod(
              habitIds: habits.map((habit) => habit.id).toSet(),
              fromInclusive: periodKey.projectionFromInclusive,
              toInclusive: periodKey.projectionToInclusive,
            );
        return ref
            .watch(calendarProjectionServiceProvider)
            .project(snapshot: snapshot, month: key, asOf: today);
      });
    }, retry: (_, _) => null);

final habitTrendProvider = FutureProvider.autoDispose
    .family<List<TrendPoint>?, HabitTrendKey>((ref, key) async {
      return _loadStatisticsProjection(ref, key, () async {
        final today = await ref.watch(currentBusinessDateProvider.future);
        final habit = await ref.watch(habitByIdProvider(key.habitId).future);
        if (habit == null) return null;
        final snapshot = await ref
            .watch(statisticsReadRepositoryProvider)
            .loadHabitHistory(
              habitId: habit.id,
              fromInclusive: key.periodKey.projectionFromInclusive,
              toInclusive: key.periodKey.projectionToInclusive,
            );
        return ref
            .watch(statisticsProjectionServiceProvider)
            .projectTrend(
              snapshot: snapshot,
              habitId: habit.id,
              key: key.periodKey,
              asOf: today,
            );
      });
    }, retry: (_, _) => null);

final habitLifetimeProvider = FutureProvider.autoDispose
    .family<HabitLifetimeStatistics?, HabitLifetimeKey>((ref, key) async {
      return _loadStatisticsProjection(ref, key, () async {
        final today = await ref.watch(currentBusinessDateProvider.future);
        final habit = await ref.watch(habitByIdProvider(key.habitId).future);
        if (habit == null) return null;
        return ref
            .watch(habitStatisticsStoreProvider)
            .loadHabitLifetime(
              habitId: habit.id,
              startsOn: habit.startsOn,
              throughInclusive: today,
              openBusinessDate: today,
            );
      });
    }, retry: (_, _) => null);

final statisticsExternalResumeProvider = Provider<Future<void> Function()>((
  ref,
) {
  final resolveBusinessDate = ref.watch(businessDateResolverProvider);
  final invalidator = ref.watch(habitProjectionInvalidatorProvider);
  return () async {
    try {
      final today = await resolveBusinessDate();
      invalidator.externalCurrentPeriodChanged(today);
    } catch (error, stackTrace) {
      _reportStatisticsInvalidationError(error, stackTrace);
    }
  };
});

Future<T> _loadStatisticsProjection<T>(
  Ref ref,
  Object key,
  Future<T> Function() load, {
  Object? generationKey,
}) async {
  final invalidator = ref.read(habitProjectionInvalidatorProvider);
  final generations = ref.read(_statisticsRequestGenerationProvider);
  final effectiveGenerationKey = generationKey ?? key;
  invalidator.observe(key);
  final generation = generations.begin(effectiveGenerationKey);
  ref.onDispose(() {
    invalidator.unobserve(key);
    generations.cancel(effectiveGenerationKey, generation);
  });
  try {
    final result = await load();
    if (!generations.isCurrent(effectiveGenerationKey, generation)) {
      throw StateError('Statistics projection request was superseded.');
    }
    return result;
  } on AppFailure {
    rethrow;
  } catch (error) {
    throw StorageFailure(
      code: 'statistics_projection_failed',
      userMessage: '无法读取统计数据，请重试',
      cause: error,
    );
  }
}

enum _StatisticsProjectionFamily { overview }

@visibleForTesting
final class StatisticsRequestGeneration {
  final Map<Object, Object> _latest = {};

  Object begin(Object key) {
    final token = Object();
    _latest[key] = token;
    return token;
  }

  bool isCurrent(Object key, Object token) => identical(_latest[key], token);

  void cancel(Object key, Object token) {
    if (identical(_latest[key], token)) {
      _latest.remove(key);
    }
  }

  int get entryCountForTests => _latest.length;
}

@visibleForTesting
int statisticsRequestGenerationEntryCountForTests(
  ProviderContainer container,
) => container.read(_statisticsRequestGenerationProvider).entryCountForTests;

final todayProjectionServiceProvider = Provider<TodayProjectionService>(
  (ref) => const TodayProjectionService(),
);

final todayItemsProvider = FutureProvider.autoDispose<List<TodayHabitItem>>((
  ref,
) async {
  try {
    final businessDate = await ref.watch(currentBusinessDateProvider.future);
    final weekStartsOn = businessDate.addDays(1 - businessDate.weekday);
    final slice = await ref
        .watch(todayReadRepositoryProvider)
        .loadWeek(
          weekStartsOn: weekStartsOn,
          weekEndsOn: weekStartsOn.addDays(6),
        );
    final hasEnabledReminder = slice.reminderConfigs.any(
      (config) => config.enabled,
    );
    final timeSnapshot = hasEnabledReminder
        ? await ref.watch(currentBusinessTimeSnapshotProvider.future)
        : null;
    if (timeSnapshot != null && timeSnapshot.businessDate != businessDate) {
      throw StateError('Today projection clock snapshot is inconsistent.');
    }
    return ref
        .watch(todayProjectionServiceProvider)
        .project(
          businessDate: businessDate,
          habits: slice.habits,
          schedules: slice.schedules,
          pauses: slice.pauses,
          records: slice.records,
          reminderConfigs: slice.reminderConfigs,
          capturedAtUtc: timeSnapshot?.capturedAtUtc,
          timezoneId: timeSnapshot?.timezoneId ?? 'UTC',
          rolloverMinute: timeSnapshot?.rolloverMinute ?? 0,
        );
  } on AppFailure {
    rethrow;
  } on ArgumentError catch (error) {
    throw _todayReadFailure(error);
  } on StateError catch (error) {
    throw _todayReadFailure(error);
  }
}, retry: (_, _) => null);

final deviceTimeContextSourceProvider = Provider<DeviceTimeContextSource>(
  (ref) => const MethodChannelDeviceTimeContextSource(),
);

final deviceTimeContextProvider = FutureProvider<DeviceTimeContext>(
  (ref) => ref.watch(deviceTimeContextSourceProvider).current(),
);

final businessDateCalculatorProvider = Provider<BusinessDateCalculator>(
  (ref) => const BusinessDateCalculator(),
);

final utcNowProvider = Provider<UtcNow>(
  (ref) =>
      () => DateTime.now().toUtc(),
);

final uuidV4Provider = Provider<UuidV4>((ref) {
  const uuid = Uuid();
  return uuid.v4;
});

final businessDateRefreshProvider = StreamProvider.autoDispose<int>(
  _minuteBoundaryRefreshTicks,
);

final currentBusinessTimeSnapshotProvider =
    FutureProvider.autoDispose<BusinessTimeSnapshot>((ref) async {
      ref.watch(businessDateRefreshProvider).requireValue;
      final preferences = await ref.watch(appPreferencesProvider.future);
      final deviceTime = await ref
          .watch(deviceTimeContextSourceProvider)
          .current();
      final capturedAtUtc = ref.watch(utcNowProvider)();
      return (
        businessDate: _calculateBusinessDate(
          calculator: ref.watch(businessDateCalculatorProvider),
          utc: capturedAtUtc,
          timezoneId: deviceTime.timezoneId,
          rolloverMinute: preferences.rolloverMinute,
        ),
        capturedAtUtc: capturedAtUtc,
        timezoneId: deviceTime.timezoneId,
        rolloverMinute: preferences.rolloverMinute,
      );
    });

final businessDateResolverProvider = Provider<BusinessDateResolver>((ref) {
  final settingsRepository = ref.watch(appSettingsRepositoryProvider);
  final deviceTimeSource = ref.watch(deviceTimeContextSourceProvider);
  final utcNow = ref.watch(utcNowProvider);
  final calculator = ref.watch(businessDateCalculatorProvider);

  return () async {
    final preferences = await settingsRepository.load();
    final deviceTime = await deviceTimeSource.current();
    return _calculateBusinessDate(
      calculator: calculator,
      utc: utcNow(),
      timezoneId: deviceTime.timezoneId,
      rolloverMinute: preferences.rolloverMinute,
    );
  };
});

final currentBusinessDateProvider = FutureProvider.autoDispose<BusinessDate>((
  ref,
) async {
  return (await ref.watch(
    currentBusinessTimeSnapshotProvider.future,
  )).businessDate;
});

final habitTransactionServiceProvider = Provider<HabitTransactionService>((
  ref,
) {
  return HabitTransactionService(
    database: ref.watch(appDatabaseProvider),
    settingsRepository: ref.watch(appSettingsRepositoryProvider),
    reminderConfigRepository: ref.watch(reminderConfigRepositoryProvider),
    habitRepository: ref.watch(habitRepositoryProvider),
    pauseRepository: ref.watch(pauseRepositoryProvider),
    scheduleRepository: ref.watch(scheduleRepositoryProvider),
    recordRepository: ref.watch(recordRepositoryProvider),
    nowUtc: ref.watch(utcNowProvider),
    currentBusinessDate: ref.watch(businessDateResolverProvider),
    nextId: ref.watch(uuidV4Provider),
  );
});

final anniversaryTransactionServiceProvider =
    Provider<AnniversaryTransactionService>((ref) {
      return AnniversaryTransactionService(
        database: ref.watch(appDatabaseProvider),
        repository: ref.watch(anniversaryRepositoryProvider),
        lunarCalendar: const LunarCalendarAdapter(),
        nowUtc: ref.watch(utcNowProvider),
        nextId: ref.watch(uuidV4Provider),
        enqueueGeneration: ref.watch(reminderSettingsEnqueueProvider),
      );
    });

final anniversaryManagementCommandsProvider =
    Provider<AnniversaryManagementCommands>(
      (ref) => ref.watch(anniversaryTransactionServiceProvider),
    );

final anniversaryManagementRefreshProvider =
    Provider<AnniversaryManagementRefreshCallback>((ref) {
      return (anniversaryId) {
        ref.invalidate(allAnniversariesProvider);
        if (anniversaryId != null) {
          ref.invalidate(anniversaryByIdProvider(anniversaryId));
          ref.invalidate(anniversaryDetailProjectionProvider(anniversaryId));
        }
        ref.invalidate(anniversaryListProjectionProvider);
        ref.invalidate(todayAnniversaryProjectionProvider);
      };
    });

final anniversaryManagementControllerProvider =
    ChangeNotifierProvider.autoDispose<AnniversaryManagementController>((ref) {
      return AnniversaryManagementController(
        ref.watch(anniversaryManagementCommandsProvider),
        ref.watch(anniversaryManagementRefreshProvider),
      );
    });

final todayRecordCommandsProvider = Provider<TodayRecordCommands>(
  (ref) => HabitTransactionTodayRecordCommands(
    ref.watch(habitTransactionServiceProvider),
  ),
);

final todayRecordRefreshProvider = Provider<TodayRecordRefreshCallback>((ref) {
  final widgetRefreshGateway = ref.watch(widgetRefreshGatewayProvider);
  final projectionInvalidator = ref.watch(habitProjectionInvalidatorProvider);
  return (refresh) {
    ref.invalidate(todayItemsProvider);
    ref.invalidate(habitByIdProvider(refresh.habitId));
    final businessDate = refresh.businessDate;
    final scheduleKind = refresh.scheduleKind;
    if (businessDate != null && scheduleKind != null) {
      projectionInvalidator.recordCommitted(
        habitId: refresh.habitId,
        date: businessDate,
        scheduleKind: scheduleKind,
      );
    }
    refreshWidgetsBestEffort(widgetRefreshGateway);
  };
});

final todayRecordControllerProvider =
    ChangeNotifierProvider<TodayRecordController>((ref) {
      return TodayRecordController(
        commands: ref.watch(todayRecordCommandsProvider),
        deviceTimeContextSource: ref.watch(deviceTimeContextSourceProvider),
        nextOperationId: ref.watch(uuidV4Provider),
        refresh: ref.watch(todayRecordRefreshProvider),
      );
    });

final historicalRecordCommandsProvider = Provider<HistoricalRecordCommands>(
  (ref) => HabitTransactionHistoricalRecordCommands(
    ref.watch(habitTransactionServiceProvider),
  ),
);

final historicalRecordRefreshProvider =
    Provider<HistoricalRecordRefreshCallback>((ref) {
      final widgetRefreshGateway = ref.watch(widgetRefreshGatewayProvider);
      final projectionInvalidator = ref.watch(
        habitProjectionInvalidatorProvider,
      );
      return (refresh) {
        ref.invalidate(historicalRecordProvider(refresh.key));
        ref.invalidate(todayItemsProvider);
        ref.invalidate(habitByIdProvider(refresh.key.habitId));
        projectionInvalidator.recordCommitted(
          habitId: refresh.key.habitId,
          date: refresh.key.businessDate,
          scheduleKind: refresh.scheduleKind,
        );
        refreshWidgetsBestEffort(widgetRefreshGateway);
      };
    });

final historicalRecordControllerProvider =
    ChangeNotifierProvider<HistoricalRecordController>((ref) {
      return HistoricalRecordController(
        commands: ref.watch(historicalRecordCommandsProvider),
        deviceTimeContextSource: ref.watch(deviceTimeContextSourceProvider),
        refresh: ref.watch(historicalRecordRefreshProvider),
      );
    });

final habitManagementCommandsProvider = Provider<HabitManagementCommands>(
  (ref) => HabitTransactionCommands(ref.watch(habitTransactionServiceProvider)),
);

final habitManagementRefreshProvider = Provider<HabitManagementRefreshCallback>(
  (ref) {
    final widgetRefreshGateway = ref.watch(widgetRefreshGatewayProvider);
    final projectionInvalidator = ref.watch(habitProjectionInvalidatorProvider);
    return (refresh) {
      ref.invalidate(allHabitsProvider);
      for (final habitId in refresh.habitIds) {
        ref.invalidate(habitByIdProvider(habitId));
      }
      if (refresh.affectsToday) {
        ref.invalidate(todayItemsProvider);
      }
      switch (refresh.projectionChange) {
        case HabitManagementProjectionChange.none:
          break;
        case HabitManagementProjectionChange.schedule:
          final boundary = refresh.projectionBoundary;
          if (boundary != null) {
            for (final habitId in refresh.habitIds) {
              projectionInvalidator.scheduleCommitted(
                habitId: habitId,
                effectiveFrom: boundary,
              );
            }
          }
        case HabitManagementProjectionChange.pause:
          final commit = refresh.pauseProjectionCommit;
          if (commit != null) {
            projectionInvalidator.pauseCommitted(commit);
          }
        case HabitManagementProjectionChange.lifecycle:
          final boundary = refresh.projectionBoundary;
          if (boundary != null) {
            for (final habitId in refresh.habitIds) {
              projectionInvalidator.lifecycleCommitted(
                habitId: habitId,
                from: boundary,
              );
            }
          }
        case HabitManagementProjectionChange.delete:
          for (final habitId in refresh.habitIds) {
            projectionInvalidator.habitDeleted(habitId);
          }
      }
      refreshWidgetsBestEffort(widgetRefreshGateway);
    };
  },
);

void _reportStatisticsInvalidationError(Object _, StackTrace stackTrace) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: StateError('Statistics invalidation failed.'),
      stack: stackTrace,
      library: 'DailyGram statistics',
      context: ErrorDescription(
        'while invalidating committed habit projections',
      ),
    ),
  );
}

final habitManagementControllerProvider =
    ChangeNotifierProvider<HabitManagementController>((ref) {
      return HabitManagementController(
        ref.watch(habitManagementCommandsProvider),
        ref.watch(habitManagementRefreshProvider),
      );
    });

final historyProjectionServiceProvider = Provider<HistoryProjectionService>((
  ref,
) {
  return HistoryProjectionService(
    scheduleRepository: ref.watch(scheduleRepositoryProvider),
    pauseRepository: ref.watch(pauseRepositoryProvider),
    recordRepository: ref.watch(recordRepositoryProvider),
  );
});

BusinessDate _calculateBusinessDate({
  required BusinessDateCalculator calculator,
  required DateTime utc,
  required String timezoneId,
  required int rolloverMinute,
}) {
  if (!utc.isUtc) {
    throw ArgumentError.value(utc, 'utc', 'Must be a UTC DateTime.');
  }
  return calculator.fromUtc(
    utc: utc,
    timezoneId: timezoneId,
    rolloverMinute: rolloverMinute,
  );
}

AppFailure _todayReadFailure(Object error) {
  return AppFailure.storage(
    code: 'today_read_failed',
    userMessage: '无法读取今天的数据，请重试',
    cause: error,
  );
}

Stream<int> _minuteBoundaryRefreshTicks(Ref ref) {
  final controller = StreamController<int>();
  Timer? timer;
  var tick = 0;

  void scheduleNextMinute() {
    final now = DateTime.now();
    final elapsedInMinute = Duration(
      seconds: now.second,
      milliseconds: now.millisecond,
      microseconds: now.microsecond,
    );
    timer = Timer(const Duration(minutes: 1) - elapsedInMinute, () {
      if (controller.isClosed) {
        return;
      }
      controller.add(++tick);
      scheduleNextMinute();
    });
  }

  ref.onDispose(() {
    timer?.cancel();
    unawaited(controller.close());
  });
  controller.add(tick);
  scheduleNextMinute();
  return controller.stream;
}
