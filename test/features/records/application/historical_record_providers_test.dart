import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/today/domain/today_read_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('historical record provider reads the exact habit-date key', () async {
    final repository = _RecordRepositoryFake(_record());
    final container = ProviderContainer.test(
      overrides: [recordRepositoryProvider.overrideWithValue(repository)],
    );

    expect(
      await container.read(historicalRecordProvider(_key).future),
      _record(),
    );
    expect(repository.keys, [_key]);
  });

  test(
    'historical refresh invalidates date, today, and habit detail',
    () async {
      final recordRepository = _RecordRepositoryFake(_record());
      final todayRepository = _TodayRepositoryFake();
      final habitRepository = _HabitRepositoryFake(_habit());
      final container = ProviderContainer.test(
        overrides: [
          recordRepositoryProvider.overrideWithValue(recordRepository),
          currentBusinessDateProvider.overrideWith(
            (ref) async => _key.businessDate,
          ),
          todayReadRepositoryProvider.overrideWithValue(todayRepository),
          habitRepositoryProvider.overrideWithValue(habitRepository),
        ],
      );
      final historySubscription = container.listen(
        historicalRecordProvider(_key),
        (_, _) {},
      );
      final todaySubscription = container.listen(todayItemsProvider, (_, _) {});
      final habitSubscription = container.listen(
        habitByIdProvider(_key.habitId),
        (_, _) {},
      );
      addTearDown(historySubscription.close);
      addTearDown(todaySubscription.close);
      addTearDown(habitSubscription.close);

      await container.read(historicalRecordProvider(_key).future);
      await container.read(todayItemsProvider.future);
      await container.read(habitByIdProvider(_key.habitId).future);
      container.read(historicalRecordRefreshProvider)(
        HistoricalRecordRefresh(key: _key),
      );
      await container.pump();
      await container.read(historicalRecordProvider(_key).future);
      await container.read(todayItemsProvider.future);
      await container.read(habitByIdProvider(_key.habitId).future);

      expect(recordRepository.keys, hasLength(2));
      expect(todayRepository.calls, 2);
      expect(habitRepository.calls, 2);
    },
  );
}

final _key = HistoricalRecordKey(
  habitId: 'habit-1',
  businessDate: BusinessDate(2026, 8, 1),
);

HabitRecord _record() {
  final now = DateTime.utc(2026, 8, 1);
  return HabitRecord(
    habitId: 'habit-1',
    businessDate: _key.businessDate,
    valueMilli: 1000,
    isComplete: false,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: now,
    updatedAtUtc: now,
    writeSource: WriteSource.app,
  );
}

Habit _habit() {
  final now = DateTime.utc(2026, 8, 1);
  return Habit(
    id: _key.habitId,
    name: '阅读',
    recordType: RecordType.count,
    unit: '页',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: _key.businessDate,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

final class _RecordRepositoryFake implements RecordRepository {
  _RecordRepositoryFake(this.record);

  final HabitRecord? record;
  final List<HistoricalRecordKey> keys = [];

  @override
  Future<HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  }) async {
    keys.add(HistoricalRecordKey(habitId: habitId, businessDate: businessDate));
    return record;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _TodayRepositoryFake implements TodayReadRepository {
  var calls = 0;

  @override
  Future<TodayReadSlice> loadWeek({
    required BusinessDate weekStartsOn,
    required BusinessDate weekEndsOn,
  }) async {
    calls += 1;
    return TodayReadSlice(
      habits: const [],
      schedules: const [],
      pauses: const [],
      records: const [],
    );
  }
}

final class _HabitRepositoryFake implements HabitRepository {
  _HabitRepositoryFake(this.habit);

  final Habit habit;
  var calls = 0;

  @override
  Future<Habit?> getById(String habitId) async {
    calls += 1;
    return habitId == habit.id ? habit : null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
