import 'dart:async';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/core/time/method_channel_device_time_context_source.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/application/habit_schedule_preview.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as schedule_domain;
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

typedef AppDatabaseFactory = AppDatabase Function();
typedef UtcNow = DateTime Function();
typedef UuidV4 = String Function();
typedef BusinessDateResolver = Future<BusinessDate> Function();

final appDatabaseFactoryProvider = Provider<AppDatabaseFactory>(
  (ref) => AppDatabase.production,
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
  ref.watch(businessDateRefreshProvider).requireValue;
  final preferences = await ref.watch(appPreferencesProvider.future);
  final deviceTime = await ref.watch(deviceTimeContextSourceProvider).current();
  return _calculateBusinessDate(
    calculator: ref.watch(businessDateCalculatorProvider),
    utc: ref.watch(utcNowProvider)(),
    timezoneId: deviceTime.timezoneId,
    rolloverMinute: preferences.rolloverMinute,
  );
});

final habitTransactionServiceProvider = Provider<HabitTransactionService>((
  ref,
) {
  return HabitTransactionService(
    database: ref.watch(appDatabaseProvider),
    habitRepository: ref.watch(habitRepositoryProvider),
    pauseRepository: ref.watch(pauseRepositoryProvider),
    scheduleRepository: ref.watch(scheduleRepositoryProvider),
    recordRepository: ref.watch(recordRepositoryProvider),
    nowUtc: ref.watch(utcNowProvider),
    currentBusinessDate: ref.watch(businessDateResolverProvider),
    nextId: ref.watch(uuidV4Provider),
  );
});

final habitManagementCommandsProvider = Provider<HabitManagementCommands>(
  (ref) => HabitTransactionCommands(ref.watch(habitTransactionServiceProvider)),
);

final habitManagementRefreshProvider = Provider<HabitManagementRefreshCallback>(
  (ref) {
    return (refresh) {
      ref.invalidate(allHabitsProvider);
      for (final habitId in refresh.habitIds) {
        ref.invalidate(habitByIdProvider(habitId));
      }
      // M3C can consume affectsToday here after its today provider exists.
    };
  },
);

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
