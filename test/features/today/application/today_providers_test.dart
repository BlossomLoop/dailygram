import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/today/domain/today_read_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'today provider reads the exact containing Monday-to-Sunday week',
    () async {
      final repository = _TodayReadRepositoryFake();
      final wednesday = BusinessDate.parse('2026-08-05');
      final container = ProviderContainer.test(
        overrides: [
          currentBusinessDateProvider.overrideWith((ref) async => wednesday),
          todayReadRepositoryProvider.overrideWithValue(repository),
        ],
      );

      expect(await container.read(todayItemsProvider.future), isEmpty);
      expect(repository.requests, [
        (
          weekStartsOn: BusinessDate.parse('2026-08-03'),
          weekEndsOn: BusinessDate.parse('2026-08-09'),
        ),
      ]);
    },
  );

  test('habit management refresh invalidates today when affected', () async {
    final repository = _TodayReadRepositoryFake();
    final container = ProviderContainer.test(
      overrides: [
        currentBusinessDateProvider.overrideWith(
          (ref) async => BusinessDate.parse('2026-08-05'),
        ),
        todayReadRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final subscription = container.listen(todayItemsProvider, (_, _) {});
    addTearDown(subscription.close);

    await container.read(todayItemsProvider.future);
    container.read(habitManagementRefreshProvider)(
      HabitManagementRefresh(affectsToday: true),
    );
    await container.pump();
    await container.read(todayItemsProvider.future);

    expect(repository.requests, hasLength(2));
  });

  test('today record refresh invalidates today and target habit', () async {
    final todayRepository = _TodayReadRepositoryFake();
    final habitRepository = _HabitRepositoryFake(_habit());
    final date = BusinessDate.parse('2026-08-05');
    final container = ProviderContainer.test(
      overrides: [
        currentBusinessDateProvider.overrideWith((ref) async => date),
        todayReadRepositoryProvider.overrideWithValue(todayRepository),
        habitRepositoryProvider.overrideWithValue(habitRepository),
      ],
    );
    final todaySubscription = container.listen(todayItemsProvider, (_, _) {});
    final habitSubscription = container.listen(
      habitByIdProvider('habit-1'),
      (_, _) {},
    );
    addTearDown(todaySubscription.close);
    addTearDown(habitSubscription.close);

    await container.read(todayItemsProvider.future);
    await container.read(habitByIdProvider('habit-1').future);
    container.read(todayRecordRefreshProvider)(
      TodayRecordRefresh(habitId: 'habit-1', businessDate: date),
    );
    await container.pump();
    await container.read(todayItemsProvider.future);
    await container.read(habitByIdProvider('habit-1').future);

    expect(todayRepository.requests, hasLength(2));
    expect(habitRepository.getByIdCalls, 2);
  });

  test(
    'relational schedule corruption is closed as today_read_failed',
    () async {
      final date = BusinessDate.parse('2026-08-05');
      final habit = _habit();
      final repository = _TodayReadRepositoryFake(
        TodayReadSlice(
          habits: [habit],
          schedules: [_schedule('schedule-1'), _schedule('schedule-2')],
          pauses: const [],
          records: const [],
        ),
      );
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          currentBusinessDateProvider.overrideWith((ref) async => date),
          todayReadRepositoryProvider.overrideWithValue(repository),
        ],
      );

      await expectLater(
        container.read(todayItemsProvider.future),
        throwsA(
          isA<StorageFailure>().having(
            (failure) => failure.code,
            'code',
            'today_read_failed',
          ),
        ),
      );
    },
  );

  test('today provider passes reminder time context into projection', () async {
    final habit = _habit();
    final repository = _TodayReadRepositoryFake(
      TodayReadSlice(
        habits: [habit],
        schedules: [_schedule('schedule-1')],
        pauses: const [],
        records: const [],
        reminderConfigs: [_reminder(habit.id, 19 * 60)],
      ),
    );
    final container = ProviderContainer.test(
      overrides: [
        currentBusinessDateProvider.overrideWith(
          (ref) async => BusinessDate.parse('2026-08-05'),
        ),
        todayReadRepositoryProvider.overrideWithValue(repository),
        currentBusinessTimeSnapshotProvider.overrideWith(
          (ref) async => (
            businessDate: BusinessDate.parse('2026-08-05'),
            capturedAtUtc: DateTime.utc(2026, 8, 5, 12),
            timezoneId: 'Asia/Shanghai',
            rolloverMinute: 0,
          ),
        ),
      ],
    );
    final items = await container.read(todayItemsProvider.future);

    expect(items.single.isReminderDue, isTrue);
  });

  test('today provider uses one clock snapshot across rollover', () async {
    final habit = _habit();
    final repository = _TodayReadRepositoryFake(
      TodayReadSlice(
        habits: [habit],
        schedules: [_schedule('schedule-1')],
        pauses: const [],
        records: const [],
        reminderConfigs: [_reminder(habit.id, 2 * 60)],
      ),
    );
    final capturedInstants = [
      DateTime.parse('2026-08-04T19:59:00Z'),
      DateTime.parse('2026-08-04T20:00:00Z'),
    ];
    var utcNowCalls = 0;
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        todayReadRepositoryProvider.overrideWithValue(repository),
        appPreferencesProvider.overrideWith(
          (ref) => Stream.value(
            const AppPreferences(
              themeMode: AppThemePreference.system,
              rolloverMinute: 240,
              onboardingComplete: true,
            ),
          ),
        ),
        deviceTimeContextSourceProvider.overrideWithValue(
          const _TimeSource(
            DeviceTimeContext(
              timezoneId: 'Asia/Shanghai',
              utcOffsetMinutes: 480,
            ),
          ),
        ),
        utcNowProvider.overrideWithValue(() {
          final index = utcNowCalls.clamp(0, capturedInstants.length - 1);
          utcNowCalls += 1;
          return capturedInstants[index];
        }),
      ],
    );
    final subscription = container.listen(todayItemsProvider, (_, _) {});
    addTearDown(subscription.close);

    final items = await container.read(todayItemsProvider.future);

    expect(items, hasLength(1));
    expect(utcNowCalls, 1);
    expect(repository.requests.single, (
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      weekEndsOn: BusinessDate.parse('2026-08-09'),
    ));
  });
}

final class _TodayReadRepositoryFake implements TodayReadRepository {
  _TodayReadRepositoryFake([TodayReadSlice? slice])
    : slice =
          slice ??
          TodayReadSlice(
            habits: const [],
            schedules: const [],
            pauses: const [],
            records: const [],
          );

  final TodayReadSlice slice;
  final requests = <({BusinessDate weekStartsOn, BusinessDate weekEndsOn})>[];

  @override
  Future<TodayReadSlice> loadWeek({
    required BusinessDate weekStartsOn,
    required BusinessDate weekEndsOn,
  }) async {
    requests.add((weekStartsOn: weekStartsOn, weekEndsOn: weekEndsOn));
    return slice;
  }
}

final class _HabitRepositoryFake implements HabitRepository {
  _HabitRepositoryFake(this.habit);

  final Habit habit;
  var getByIdCalls = 0;

  @override
  Future<Habit?> getById(String habitId) async {
    getByIdCalls += 1;
    return habit.id == habitId ? habit : null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _TimeSource implements DeviceTimeContextSource {
  const _TimeSource(this.value);

  final DeviceTimeContext value;

  @override
  Future<DeviceTimeContext> current() async => value;
}

Habit _habit() {
  return Habit(
    id: 'habit-1',
    name: 'Read',
    recordType: RecordType.count,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: BusinessDate.parse('2026-08-03'),
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
}

HabitScheduleVersion _schedule(String id) {
  return HabitScheduleVersion(
    id: id,
    habitId: 'habit-1',
    kind: ScheduleKind.weekdays,
    weekdaysMask: 0x7f,
    weeklyTargetDays: 7,
    dailyTargetValueMilli: 1000,
    effectiveFrom: BusinessDate.parse('2026-08-03'),
    createdAtUtc: DateTime.utc(2026),
  );
}

ReminderConfig _reminder(String habitId, int minuteOfDay) {
  final result = ReminderConfig.create(
    habitId: habitId,
    enabled: true,
    minuteOfDays: [minuteOfDay],
  );
  return (result as ReminderConfigSuccess).value;
}
