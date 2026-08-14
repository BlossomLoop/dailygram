import 'dart:async';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/application/habit_statistics_store.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/statistics/data/statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final startsOn = BusinessDate.parse('2026-01-30');
  final through = BusinessDate.parse('2026-03-02');

  test(
    'three immutable month segments fold like one full projection',
    () async {
      final snapshot = _withIncompleteRecord(
        _fullSnapshot(startsOn, through),
        BusinessDate.parse('2026-02-10'),
      );
      final reader = _StatisticsReaderFake(snapshot);
      final store = HabitStatisticsStore(reader: reader);

      final result = await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: startsOn,
        throughInclusive: through,
        openBusinessDate: through.addDays(1),
      );
      final expected = const StatisticsProjectionService().projectHabitLifetime(
        snapshot: snapshot,
        habitId: 'habit',
        throughInclusive: through,
        openBusinessDate: through.addDays(1),
      );

      expect(result, isNotNull);
      expect(
        result!.cumulativeAchievedHabitDays,
        expected.cumulativeAchievedHabitDays,
      );
      expect(result.currentContinuity, expected.currentContinuity);
      expect(result.longestContinuity, expected.longestContinuity);
      expect(reader.requests, [
        (from: BusinessDate.parse('2026-01-26'), to: through),
      ]);
      expect(store.cachedMonthsForTests('habit'), [
        CalendarMonthKey(2026, 1),
        CalendarMonthKey(2026, 2),
        CalendarMonthKey(2026, 3),
      ]);

      final builds = store.segmentBuildCountForTests;
      final cached = await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: startsOn,
        throughInclusive: through,
        openBusinessDate: through.addDays(1),
      );
      _expectLifetime(cached!, result);
      expect(reader.requests, hasLength(1));
      expect(store.segmentBuildCountForTests, builds);
    },
  );

  test('a shorter through date rebuilds only the terminal month', () async {
    final longThrough = BusinessDate.parse('2026-03-10');
    final shortThrough = BusinessDate.parse('2026-03-02');
    final reader = _StatisticsReaderFake(_fullSnapshot(startsOn, longThrough));
    final store = HabitStatisticsStore(reader: reader);

    await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: startsOn,
      throughInclusive: longThrough,
      openBusinessDate: longThrough,
    );
    final result = await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: startsOn,
      throughInclusive: shortThrough,
      openBusinessDate: shortThrough,
    );

    expect(result, isNotNull);
    expect(reader.requests.last, (
      from: BusinessDate.parse('2026-03-01'),
      to: shortThrough,
    ));
    expect(store.segmentBuildCountForTests, 4);
  });

  test(
    'mixed schedule month summaries fold like the full projection',
    () async {
      final mixedStartsOn = BusinessDate.parse('2026-08-24');
      final boundary = BusinessDate.parse('2026-09-07');
      final mixedThrough = BusinessDate.parse('2026-09-21');

      for (final transition in <({ScheduleKind from, ScheduleKind to})>[
        (from: ScheduleKind.weeklyQuota, to: ScheduleKind.weekdays),
        (from: ScheduleKind.weekdays, to: ScheduleKind.weeklyQuota),
      ]) {
        final snapshot = _mixedSnapshot(
          from: mixedStartsOn,
          through: mixedThrough,
          boundary: boundary,
          firstKind: transition.from,
          secondKind: transition.to,
        );
        final reader = _StatisticsReaderFake(snapshot);
        final store = HabitStatisticsStore(reader: reader);

        final actual = await store.loadHabitLifetime(
          habitId: 'habit',
          startsOn: mixedStartsOn,
          throughInclusive: mixedThrough,
          openBusinessDate: mixedThrough,
        );
        final expected = const StatisticsProjectionService()
            .projectHabitLifetime(
              snapshot: snapshot,
              habitId: 'habit',
              throughInclusive: mixedThrough,
              openBusinessDate: mixedThrough,
            );

        _expectLifetime(
          actual!,
          expected,
          reason: '${transition.from} -> ${transition.to}',
        );
        expect(reader.requests, hasLength(1));
      }
    },
  );

  test('a midweek quota start includes its Monday-owned first week', () async {
    final habitStartsOn = BusinessDate.parse('2026-08-05');
    final scheduleStartsOn = BusinessDate.parse('2026-08-03');
    final quotaThrough = BusinessDate.parse('2026-08-10');
    final snapshot = _quotaSnapshot(
      habitStartsOn: habitStartsOn,
      scheduleStartsOn: scheduleStartsOn,
      through: quotaThrough,
      weeklyTargetDays: 5,
      completedDates: [
        for (
          var date = habitStartsOn;
          date <= BusinessDate.parse('2026-08-09');
          date = date.addDays(1)
        )
          date,
      ],
    );
    final reader = _StatisticsReaderFake(snapshot);
    final store = HabitStatisticsStore(reader: reader);

    final actual = await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: habitStartsOn,
      throughInclusive: quotaThrough,
      openBusinessDate: quotaThrough,
    );
    final expected = const StatisticsProjectionService().projectHabitLifetime(
      snapshot: snapshot,
      habitId: 'habit',
      throughInclusive: quotaThrough,
      openBusinessDate: quotaThrough,
    );

    _expectLifetime(actual!, expected);
    expect(actual.currentContinuity, 1);
    expect(reader.requests, [(from: scheduleStartsOn, to: quotaThrough)]);
  });

  test('advancing through a quota week end rebuilds its owner month', () async {
    final habitStartsOn = BusinessDate.parse('2026-08-01');
    final scheduleStartsOn = BusinessDate.parse('2026-07-27');
    final firstThrough = BusinessDate.parse('2026-09-01');
    final secondThrough = BusinessDate.parse('2026-09-07');
    final snapshot = _quotaSnapshot(
      habitStartsOn: habitStartsOn,
      scheduleStartsOn: scheduleStartsOn,
      through: secondThrough,
      weeklyTargetDays: 1,
      completedDates: [BusinessDate.parse('2026-09-01')],
    );
    final reader = _StatisticsReaderFake(snapshot);
    final store = HabitStatisticsStore(reader: reader);

    final first = await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: habitStartsOn,
      throughInclusive: firstThrough,
      openBusinessDate: firstThrough,
    );
    final second = await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: habitStartsOn,
      throughInclusive: secondThrough,
      openBusinessDate: secondThrough,
    );
    final expected = const StatisticsProjectionService().projectHabitLifetime(
      snapshot: snapshot,
      habitId: 'habit',
      throughInclusive: secondThrough,
      openBusinessDate: secondThrough,
    );

    expect(first!.currentContinuity, 0);
    _expectLifetime(second!, expected);
    expect(second.currentContinuity, 1);
    expect(reader.requests.last, (
      from: BusinessDate.parse('2026-08-01'),
      to: secondThrough,
    ));

    final regressed = await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: habitStartsOn,
      throughInclusive: firstThrough,
      openBusinessDate: firstThrough,
    );
    expect(regressed!.currentContinuity, 0);
    expect(reader.requests.last, (
      from: BusinessDate.parse('2026-08-01'),
      to: firstThrough,
    ));
  });

  test(
    'record and schedule invalidation reload only affected month ranges',
    () async {
      final quotaStartsOn = BusinessDate.parse('2026-01-26');
      final reader = _StatisticsReaderFake(
        _fullSnapshot(
          quotaStartsOn,
          through,
          scheduleKind: ScheduleKind.weeklyQuota,
        ),
      );
      final store = HabitStatisticsStore(reader: reader);
      await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: quotaStartsOn,
        throughInclusive: through,
        openBusinessDate: through,
      );

      store.invalidateRecord(
        habitId: 'habit',
        date: BusinessDate.parse('2026-01-31'),
        scheduleKind: ScheduleKind.weeklyQuota,
      );
      await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: quotaStartsOn,
        throughInclusive: through,
        openBusinessDate: through,
      );
      expect(reader.requests.last, (
        from: quotaStartsOn,
        to: BusinessDate.parse('2026-02-01'),
      ));

      store.invalidateFrom(
        habitId: 'habit',
        fromInclusive: BusinessDate.parse('2026-02-16'),
      );
      await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: quotaStartsOn,
        throughInclusive: through,
        openBusinessDate: through,
      );
      expect(reader.requests.last, (
        from: BusinessDate.parse('2026-02-01'),
        to: through,
      ));
    },
  );

  test('a stale async generation cannot publish over a newer result', () async {
    final reader = _ControlledStatisticsReader();
    final store = HabitStatisticsStore(reader: reader);
    final first = store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: startsOn,
      throughInclusive: through,
      openBusinessDate: through,
    );
    await reader.waitForRequests(1);
    store.invalidateFrom(habitId: 'habit', fromInclusive: startsOn);
    final second = store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: startsOn,
      throughInclusive: through,
      openBusinessDate: through,
    );
    await reader.waitForRequests(2);

    reader.complete(
      1,
      _slice(
        _fullSnapshot(startsOn, through),
        BusinessDate.parse('2026-01-26'),
        through,
      ),
    );
    expect(await second, isNotNull);
    reader.complete(0, _fullSnapshot(startsOn, through, completed: false));
    expect(await first, isNull);
    expect(store.publishedGenerationForTests('habit'), 3);
  });

  test(
    'disposing a habit drops segments and rejects an in-flight result',
    () async {
      final reader = _ControlledStatisticsReader();
      final store = HabitStatisticsStore(reader: reader);
      final pending = store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: startsOn,
        throughInclusive: through,
        openBusinessDate: through,
      );
      await reader.waitForRequests(1);

      store.disposeHabit('habit');
      reader.complete(0, _fullSnapshot(startsOn, through));

      expect(await pending, isNull);
      expect(store.cachedMonthsForTests('habit'), isEmpty);
    },
  );

  test(
    'external resume fences an initial load before segments publish',
    () async {
      final reader = _ControlledStatisticsReader();
      final store = HabitStatisticsStore(reader: reader);
      final pending = store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: startsOn,
        throughInclusive: through,
        openBusinessDate: through,
      );
      await reader.waitForRequests(1);

      store.invalidateExternalCurrentPeriod(through);
      reader.complete(0, _fullSnapshot(startsOn, through));

      expect(await pending, isNull);
      expect(store.cachedMonthsForTests('habit'), isEmpty);
    },
  );

  test(
    'external resume drops both natural and quota-owner month segments',
    () async {
      final resumeStartsOn = BusinessDate.parse('2026-08-31');
      final resumeThrough = BusinessDate.parse('2026-09-10');
      final reader = _StatisticsReaderFake(
        _fullSnapshot(
          resumeStartsOn,
          resumeThrough,
          scheduleKind: ScheduleKind.weeklyQuota,
        ),
      );
      final store = HabitStatisticsStore(reader: reader);
      await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: resumeStartsOn,
        throughInclusive: resumeThrough,
        openBusinessDate: resumeThrough,
      );
      expect(store.cachedMonthsForTests('habit'), hasLength(2));

      store.invalidateExternalCurrentPeriod(BusinessDate.parse('2026-09-01'));

      expect(store.cachedMonthsForTests('habit'), isEmpty);
    },
  );

  test('closing an open pause invalidates every cached future month', () async {
    final pauseStartsOn = BusinessDate.parse('2026-08-15');
    final pauseEndsOn = BusinessDate.parse('2026-09-01');
    final pauseThrough = BusinessDate.parse('2026-10-10');
    final reader = _StatisticsReaderFake(
      _fullSnapshot(pauseStartsOn, pauseThrough),
    );
    final store = HabitStatisticsStore(reader: reader);
    await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: pauseStartsOn,
      throughInclusive: pauseThrough,
      openBusinessDate: pauseThrough,
    );
    expect(store.cachedMonthsForTests('habit'), hasLength(3));

    reader.snapshot = StatisticsSnapshot(
      coveredFromInclusive: pauseStartsOn,
      coveredToInclusive: pauseThrough,
      habits: reader.snapshot.habits,
      schedules: reader.snapshot.schedules,
      pauses: [
        HabitPause(
          id: 'pause',
          habitId: 'habit',
          startsOn: pauseStartsOn,
          endsOn: pauseEndsOn,
          createdAtUtc: DateTime.utc(2026),
        ),
      ],
      records: reader.snapshot.records,
    );
    store.invalidatePause(
      PauseProjectionCommit(
        habitId: 'habit',
        startsOn: pauseStartsOn,
        previousEndsOn: null,
        currentEndsOn: pauseEndsOn,
      ),
    );

    await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: pauseStartsOn,
      throughInclusive: pauseThrough,
      openBusinessDate: pauseThrough,
    );
    expect(reader.requests.last, (
      from: BusinessDate.parse('2026-08-10'),
      to: pauseThrough,
    ));
    expect(store.cachedMonthsForTests('habit'), hasLength(3));
  });

  test(
    'a cross-month quota pause invalidates its Monday owner month',
    () async {
      final habitStartsOn = BusinessDate.parse('2026-08-01');
      final scheduleStartsOn = BusinessDate.parse('2026-07-27');
      final pauseStartsOn = BusinessDate.parse('2026-09-01');
      final pauseThrough = BusinessDate.parse('2026-09-10');
      final reader = _StatisticsReaderFake(
        _quotaSnapshot(
          habitStartsOn: habitStartsOn,
          scheduleStartsOn: scheduleStartsOn,
          through: pauseThrough,
          weeklyTargetDays: 1,
          completedDates: [pauseStartsOn],
        ),
      );
      final store = HabitStatisticsStore(reader: reader);
      await store.loadHabitLifetime(
        habitId: 'habit',
        startsOn: habitStartsOn,
        throughInclusive: pauseThrough,
        openBusinessDate: pauseThrough,
      );

      store.invalidatePause(
        PauseProjectionCommit(
          habitId: 'habit',
          startsOn: pauseStartsOn,
          previousEndsOn: null,
          currentEndsOn: null,
        ),
      );

      expect(store.cachedMonthsForTests('habit'), [CalendarMonthKey(2026, 7)]);
    },
  );
}

StatisticsSnapshot _withIncompleteRecord(
  StatisticsSnapshot source,
  BusinessDate date,
) {
  return StatisticsSnapshot(
    coveredFromInclusive: source.coveredFromInclusive,
    coveredToInclusive: source.coveredToInclusive,
    habits: source.habits,
    schedules: source.schedules,
    pauses: source.pauses,
    records: [
      for (final record in source.records)
        if (record.businessDate == date)
          record.copyWith(valueMilli: 0, isComplete: false)
        else
          record,
    ],
  );
}

void _expectLifetime(
  HabitLifetimeStatistics actual,
  HabitLifetimeStatistics expected, {
  String? reason,
}) {
  expect(actual.habitId, expected.habitId, reason: reason);
  expect(
    actual.cumulativeAchievedHabitDays,
    expected.cumulativeAchievedHabitDays,
    reason: reason,
  );
  expect(actual.currentContinuity, expected.currentContinuity, reason: reason);
  expect(actual.longestContinuity, expected.longestContinuity, reason: reason);
  expect(actual.continuityUnit, expected.continuityUnit, reason: reason);
}

StatisticsSnapshot _mixedSnapshot({
  required BusinessDate from,
  required BusinessDate through,
  required BusinessDate boundary,
  required ScheduleKind firstKind,
  required ScheduleKind secondKind,
}) {
  final base = _fullSnapshot(from, through);
  HabitScheduleVersion schedule({
    required String id,
    required ScheduleKind kind,
    required BusinessDate effectiveFrom,
    BusinessDate? effectiveUntil,
  }) => HabitScheduleVersion(
    id: id,
    habitId: 'habit',
    kind: kind,
    weekdaysMask: kind == ScheduleKind.weekdays ? 0x7f : 0,
    weeklyTargetDays: 7,
    dailyTargetValueMilli: 1000,
    effectiveFrom: effectiveFrom,
    effectiveUntil: effectiveUntil,
    createdAtUtc: DateTime.utc(2026),
  );
  return StatisticsSnapshot(
    coveredFromInclusive: from,
    coveredToInclusive: through,
    habits: base.habits,
    schedules: [
      schedule(
        id: 'first',
        kind: firstKind,
        effectiveFrom: from,
        effectiveUntil: boundary,
      ),
      schedule(id: 'second', kind: secondKind, effectiveFrom: boundary),
    ],
    pauses: const [],
    records: base.records,
  );
}

StatisticsSnapshot _fullSnapshot(
  BusinessDate from,
  BusinessDate to, {
  bool completed = true,
  ScheduleKind scheduleKind = ScheduleKind.weekdays,
}) {
  final habit = Habit(
    id: 'habit',
    name: '习惯',
    recordType: RecordType.boolean,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: from,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
  final schedule = HabitScheduleVersion(
    id: 'schedule',
    habitId: habit.id,
    kind: scheduleKind,
    weekdaysMask: scheduleKind == ScheduleKind.weekdays ? 0x7f : 0,
    weeklyTargetDays: 7,
    dailyTargetValueMilli: 1000,
    effectiveFrom: from,
    createdAtUtc: DateTime.utc(2026),
  );
  final records = <HabitRecord>[];
  var date = from;
  while (true) {
    records.add(
      HabitRecord(
        habitId: habit.id,
        businessDate: date,
        valueMilli: completed ? 1000 : 0,
        isComplete: completed,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        createdAtUtc: DateTime.utc(2026),
        updatedAtUtc: DateTime.utc(2026),
        writeSource: WriteSource.app,
      ),
    );
    if (date == to) break;
    date = date.addDays(1);
  }
  return StatisticsSnapshot(
    coveredFromInclusive: from,
    coveredToInclusive: to,
    habits: [habit],
    schedules: [schedule],
    pauses: const [],
    records: records,
  );
}

StatisticsSnapshot _quotaSnapshot({
  required BusinessDate habitStartsOn,
  required BusinessDate scheduleStartsOn,
  required BusinessDate through,
  required int weeklyTargetDays,
  required List<BusinessDate> completedDates,
}) {
  final habit = Habit(
    id: 'habit',
    name: '习惯',
    recordType: RecordType.boolean,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: habitStartsOn,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
  return StatisticsSnapshot(
    coveredFromInclusive: scheduleStartsOn,
    coveredToInclusive: through,
    habits: [habit],
    schedules: [
      HabitScheduleVersion(
        id: 'schedule',
        habitId: habit.id,
        kind: ScheduleKind.weeklyQuota,
        weekdaysMask: 0,
        weeklyTargetDays: weeklyTargetDays,
        dailyTargetValueMilli: 1000,
        effectiveFrom: scheduleStartsOn,
        createdAtUtc: DateTime.utc(2026),
      ),
    ],
    pauses: const [],
    records: [
      for (final date in completedDates)
        HabitRecord(
          habitId: habit.id,
          businessDate: date,
          valueMilli: 1000,
          isComplete: true,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          createdAtUtc: DateTime.utc(2026),
          updatedAtUtc: DateTime.utc(2026),
          writeSource: WriteSource.app,
        ),
    ],
  );
}

final class _StatisticsReaderFake implements StatisticsReadRepository {
  _StatisticsReaderFake(this.snapshot);

  StatisticsSnapshot snapshot;
  final requests = <({BusinessDate from, BusinessDate to})>[];

  @override
  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    requests.add((from: fromInclusive, to: toInclusive));
    return _slice(snapshot, fromInclusive, toInclusive);
  }

  @override
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) => throw UnimplementedError();
}

final class _ControlledStatisticsReader implements StatisticsReadRepository {
  final requests = <Completer<StatisticsSnapshot>>[];

  Future<void> waitForRequests(int count) async {
    while (requests.length < count) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void complete(int index, StatisticsSnapshot snapshot) {
    requests[index].complete(snapshot);
  }

  @override
  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    final completer = Completer<StatisticsSnapshot>();
    requests.add(completer);
    return completer.future;
  }

  @override
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) => throw UnimplementedError();
}

StatisticsSnapshot _slice(
  StatisticsSnapshot source,
  BusinessDate from,
  BusinessDate to,
) {
  return StatisticsSnapshot(
    coveredFromInclusive: from,
    coveredToInclusive: to,
    habits: source.habits,
    schedules: source.schedules
        .where(
          (value) =>
              value.effectiveFrom <= to &&
              (value.effectiveUntil == null || value.effectiveUntil! > from),
        )
        .toList(),
    pauses: source.pauses
        .where(
          (value) =>
              value.startsOn <= to &&
              (value.endsOn == null || value.endsOn! >= from),
        )
        .toList(),
    records: source.records
        .where(
          (value) => value.businessDate >= from && value.businessDate <= to,
        )
        .toList(),
  );
}
