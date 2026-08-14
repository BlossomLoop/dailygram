import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/statistics/statistics_cases_loader.dart';

void main() {
  final cases = loadStatisticsCases(
    'test/fixtures/statistics/statistics_cases_v1.json',
  );
  const service = StatisticsProjectionService();

  for (final fixtureCase in cases) {
    test('projects ${fixtureCase.id}', () {
      final expected = fixtureCase.expected;
      final result = service.projectPeriod(
        snapshot: fixtureCase.snapshot,
        key: StatisticsPeriodKey(
          period: expected.period,
          anchorBusinessDate: expected.anchor,
        ),
        asOf: fixtureCase.asOf,
      );

      expect(result.completedUnits, expected.completedUnits);
      expect(result.targetUnits, expected.targetUnits);
      expect(result.eligibleHabitCount, expected.eligibleHabitCount);
      expect(result.provisional, expected.provisional);
      final cumulative = fixtureCase.snapshot.habits.fold<int>(
        0,
        (sum, habit) =>
            sum +
            service
                .projectHabitLifetime(
                  snapshot: fixtureCase.snapshot,
                  habitId: habit.id,
                  throughInclusive: fixtureCase.asOf,
                  openBusinessDate: fixtureCase.asOf,
                )
                .cumulativeAchievedHabitDays,
      );
      expect(cumulative, expected.cumulativeAchievedHabitDays);
    });
  }

  test(
    'period outputs expose null rate for no target and immutable values',
    () {
      final skipped = cases.singleWhere((value) => value.id == 'quota_skipped');
      final result = service.projectPeriod(
        snapshot: skipped.snapshot,
        key: StatisticsPeriodKey(
          period: skipped.expected.period,
          anchorBusinessDate: skipped.expected.anchor,
        ),
        asOf: skipped.asOf,
      );

      expect(result.completionRate, isNull);
      expect(const TrendPoint.empty().rawValueMilli, isNull);
      expect(
        const CalendarDayProjection.empty().completedEligibleRecordCount,
        0,
      );
      expect(
        const HabitLifetimeStatistics.empty().cumulativeAchievedHabitDays,
        0,
      );
    },
  );

  test('calendar separates hard goals from completed quota records', () {
    final quota = cases.singleWhere(
      (value) => value.id == 'quota_achieved_week',
    );
    final days = service.projectCalendarDays(
      snapshot: quota.snapshot,
      key: StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: quota.expected.anchor,
      ),
      asOf: quota.asOf,
    );
    final monday = days.first;

    expect(monday.hardGoalStatus, CalendarHardGoalStatus.noGoal);
    expect(monday.requiredCount, 0);
    expect(monday.completedEligibleRecordCount, 1);
    expect(() => days.clear(), throwsUnsupportedError);
  });

  test('calendar emits partial weekdays and future as closed statuses', () {
    final weekdays = cases.first;
    final days = service.projectCalendarDays(
      snapshot: weekdays.snapshot,
      key: StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: weekdays.expected.anchor,
      ),
      asOf: weekdays.asOf,
    );

    final augustThird = days.singleWhere(
      (day) => day.businessDate.toString() == '2026-08-03',
    );
    final augustThirteenth = days.singleWhere(
      (day) => day.businessDate.toString() == '2026-08-13',
    );
    expect(augustThird.requiredCount, 4);
    expect(augustThird.completedRequiredCount, 2);
    expect(augustThird.hardGoalStatus, CalendarHardGoalStatus.partial);
    expect(augustThirteenth.hardGoalStatus, CalendarHardGoalStatus.future);
  });

  test('calendar emits complete and missed as closed statuses', () {
    final midweek = cases.singleWhere((value) => value.id == 'start_midweek');
    final days = service.projectCalendarDays(
      snapshot: midweek.snapshot,
      key: StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: midweek.expected.anchor,
      ),
      asOf: midweek.asOf,
    );

    expect(days[2].hardGoalStatus, CalendarHardGoalStatus.complete);
    expect(days[4].hardGoalStatus, CalendarHardGoalStatus.missed);
  });

  test('week projection normalizes a Wednesday anchor to Monday', () {
    final midweek = cases.singleWhere((value) => value.id == 'start_midweek');
    final result = service.projectPeriod(
      snapshot: midweek.snapshot,
      key: StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: midweek.expected.anchor.addDays(2),
      ),
      asOf: midweek.asOf,
    );

    expect(result.completedUnits, 2);
    expect(result.targetUnits, 3);
  });

  test('period keys normalize equality and hash to their logical range', () {
    final monday = cases
        .singleWhere((value) => value.id == 'start_midweek')
        .expected
        .anchor;
    final firstOfMonth = cases.first.expected.anchor.addDays(-11);

    expect(
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: monday,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: monday.addDays(4),
      ),
    );
    expect({
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: firstOfMonth,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: firstOfMonth.addDays(20),
      ),
    }, hasLength(1));
  });

  test('period keys reject ranges that overflow BusinessDate', () {
    expect(
      () => StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: BusinessDate(9999, 12, 1),
      ),
      throwsArgumentError,
    );
  });

  test('trend retains raw values and effective targets immutably', () {
    final weekdays = cases.first;
    final points = service.projectTrend(
      snapshot: weekdays.snapshot,
      habitId: 'number',
      key: StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: weekdays.expected.anchor,
      ),
      asOf: weekdays.asOf,
    );
    final point = points.singleWhere(
      (value) => value.businessDate.toString() == '2026-08-04',
    );

    expect(point.rawValueMilli, 500);
    expect(point.effectiveTargetValueMilli, 1000);
    expect(point.complete, isFalse);
    expect(() => points.clear(), throwsUnsupportedError);
  });

  test('trend never caps a raw value above its effective target', () {
    final fixtureCase = cases.first;
    final original = fixtureCase.snapshot.records.singleWhere(
      (record) => record.habitId == 'number',
    );
    final snapshot = StatisticsSnapshot(
      coveredFromInclusive: fixtureCase.snapshot.coveredFromInclusive,
      coveredToInclusive: fixtureCase.snapshot.coveredToInclusive,
      habits: fixtureCase.snapshot.habits,
      schedules: fixtureCase.snapshot.schedules,
      pauses: fixtureCase.snapshot.pauses,
      records: fixtureCase.snapshot.records
          .map(
            (record) => identical(record, original)
                ? record.copyWith(valueMilli: 2500, isComplete: true)
                : record,
          )
          .toList(growable: false),
    );
    final point = service
        .projectTrend(
          snapshot: snapshot,
          habitId: 'number',
          key: StatisticsPeriodKey(
            period: StatisticsPeriod.month,
            anchorBusinessDate: fixtureCase.expected.anchor,
          ),
          asOf: fixtureCase.asOf,
        )
        .singleWhere((value) => value.businessDate == original.businessDate);

    expect(point.rawValueMilli, 2500);
    expect(point.effectiveTargetValueMilli, 1000);
  });

  test('trend closes future points without marking them missed', () {
    final fixtureCase = cases.first;
    final point = service
        .projectTrend(
          snapshot: fixtureCase.snapshot,
          habitId: 'boolean',
          key: StatisticsPeriodKey(
            period: StatisticsPeriod.week,
            anchorBusinessDate: BusinessDate.parse('2026-08-10'),
          ),
          asOf: BusinessDate.parse('2026-08-12'),
        )
        .singleWhere(
          (value) => value.businessDate == BusinessDate.parse('2026-08-13'),
        );

    expect(point.future, isTrue);
    expect(point.eligible, isFalse);
    expect(point.effectiveTargetValueMilli, isNull);
    expect(point.complete, isFalse);
  });

  test(
    'overview keeps aggregate active-only and projects every habit once',
    () {
      final fixtureCase = cases.first;
      final habits = fixtureCase.snapshot.habits.indexed
          .map(
            (entry) => entry.$2.copyWith(
              status: entry.$1 == 0
                  ? HabitStatus.active
                  : entry.$1 == 1
                  ? HabitStatus.paused
                  : HabitStatus.archived,
            ),
          )
          .toList(growable: false);
      final snapshot = StatisticsSnapshot(
        coveredFromInclusive: fixtureCase.snapshot.coveredFromInclusive,
        coveredToInclusive: fixtureCase.snapshot.coveredToInclusive,
        habits: habits,
        schedules: fixtureCase.snapshot.schedules,
        pauses: fixtureCase.snapshot.pauses,
        records: fixtureCase.snapshot.records,
      );
      final key = StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: fixtureCase.expected.anchor,
      );
      final overview = service.projectOverview(
        snapshot: snapshot,
        key: key,
        asOf: fixtureCase.asOf,
      );
      final activeIds = habits
          .where((habit) => habit.status == HabitStatus.active)
          .map((habit) => habit.id)
          .toSet();
      final activeSnapshot = StatisticsSnapshot(
        coveredFromInclusive: snapshot.coveredFromInclusive,
        coveredToInclusive: snapshot.coveredToInclusive,
        habits: snapshot.habits
            .where((habit) => activeIds.contains(habit.id))
            .toList(),
        schedules: snapshot.schedules
            .where((value) => activeIds.contains(value.habitId))
            .toList(),
        pauses: snapshot.pauses
            .where((value) => activeIds.contains(value.habitId))
            .toList(),
        records: snapshot.records
            .where((value) => activeIds.contains(value.habitId))
            .toList(),
      );
      final expectedAggregate = service.projectPeriod(
        snapshot: activeSnapshot,
        key: key,
        asOf: fixtureCase.asOf,
      );

      expect(
        overview.aggregate.completedUnits,
        expectedAggregate.completedUnits,
      );
      expect(overview.aggregate.targetUnits, expectedAggregate.targetUnits);
      expect(
        overview.aggregate.eligibleHabitCount,
        expectedAggregate.eligibleHabitCount,
      );
      expect(overview.byHabit.keys, habits.map((habit) => habit.id).toSet());
      expect(() => overview.byHabit.clear(), throwsUnsupportedError);
    },
  );

  test('lifetime counts quota habit-days but measures continuity in weeks', () {
    final quota = cases.singleWhere(
      (value) => value.id == 'quota_achieved_week',
    );
    final lifetime = service.projectHabitLifetime(
      snapshot: quota.snapshot,
      habitId: 'quota',
      throughInclusive: quota.asOf,
      openBusinessDate: quota.asOf,
    );

    expect(lifetime.cumulativeAchievedHabitDays, 4);
    expect(lifetime.currentContinuity, 1);
    expect(lifetime.longestContinuity, 1);
    expect(lifetime.continuityUnit, ContinuityUnit.week);
  });

  test('cross-month quota week is not counted twice', () {
    final crossMonth = cases.singleWhere(
      (value) => value.id == 'cross_month_monday_ownership',
    );
    final septemberKey = StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: crossMonth.asOf,
    );
    final septemberBeforeNextMonday = service.projectPeriod(
      snapshot: StatisticsSnapshot(
        coveredFromInclusive: crossMonth.snapshot.coveredFromInclusive,
        coveredToInclusive: septemberKey.projectionToInclusive,
        habits: crossMonth.snapshot.habits,
        schedules: crossMonth.snapshot.schedules,
        pauses: crossMonth.snapshot.pauses,
        records: crossMonth.snapshot.records,
      ),
      key: septemberKey,
      asOf: crossMonth.asOf.addDays(-1),
    );

    expect(septemberBeforeNextMonday.completedUnits, 0);
    expect(septemberBeforeNextMonday.targetUnits, 0);
    expect(septemberBeforeNextMonday.eligibleHabitCount, 0);
  });

  test('weekday lifetime uses habit-days and day continuity', () {
    final midweek = cases.singleWhere((value) => value.id == 'start_midweek');
    final lifetime = service.projectHabitLifetime(
      snapshot: midweek.snapshot,
      habitId: 'midweek',
      throughInclusive: midweek.asOf.addDays(-1),
      openBusinessDate: midweek.asOf.addDays(-1),
    );

    expect(lifetime.cumulativeAchievedHabitDays, 2);
    expect(lifetime.currentContinuity, 0);
    expect(lifetime.longestContinuity, 2);
    expect(lifetime.continuityUnit, ContinuityUnit.day);
  });

  test('lifetime before the habit start is a closed zero result', () {
    final midweek = cases.singleWhere((value) => value.id == 'start_midweek');
    final lifetime = service.projectHabitLifetime(
      snapshot: midweek.snapshot,
      habitId: 'midweek',
      throughInclusive: midweek.snapshot.habits.single.startsOn.addDays(-1),
      openBusinessDate: midweek.snapshot.habits.single.startsOn.addDays(-1),
    );

    expect(lifetime.cumulativeAchievedHabitDays, 0);
    expect(lifetime.currentContinuity, 0);
    expect(lifetime.longestContinuity, 0);
  });

  test('snapshot collections reject mutation', () {
    final snapshot = cases.first.snapshot;
    expect(() => snapshot.habits.clear(), throwsUnsupportedError);
    expect(() => snapshot.schedules.clear(), throwsUnsupportedError);
    expect(() => snapshot.pauses.clear(), throwsUnsupportedError);
    expect(() => snapshot.records.clear(), throwsUnsupportedError);
  });

  test('projection rejects duplicate habit identities', () {
    final habit = cases.first.snapshot.habits.first;
    expect(
      () => StatisticsSnapshot(
        coveredFromInclusive: cases.first.snapshot.coveredFromInclusive,
        coveredToInclusive: cases.first.snapshot.coveredToInclusive,
        habits: [habit, habit],
        schedules: const [],
        pauses: const [],
        records: const [],
      ),
      throwsStateError,
    );
  });

  test('projection rejects rows that reference an unknown habit', () {
    final fixtureCase = cases.first;
    expect(
      () => StatisticsSnapshot(
        coveredFromInclusive: fixtureCase.snapshot.coveredFromInclusive,
        coveredToInclusive: fixtureCase.snapshot.coveredToInclusive,
        habits: const [],
        schedules: const [],
        pauses: const [],
        records: [fixtureCase.snapshot.records.first],
      ),
      throwsStateError,
    );
  });

  test('projection rejects a snapshot narrower than the requested period', () {
    final fixtureCase = cases.first;
    final snapshot = StatisticsSnapshot(
      coveredFromInclusive: fixtureCase.expected.anchor,
      coveredToInclusive: fixtureCase.asOf,
      habits: fixtureCase.snapshot.habits,
      schedules: fixtureCase.snapshot.schedules,
      pauses: fixtureCase.snapshot.pauses,
      records: const [],
    );

    expect(
      () => service.projectPeriod(
        snapshot: snapshot,
        key: StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: fixtureCase.expected.anchor,
        ),
        asOf: fixtureCase.asOf,
      ),
      throwsStateError,
    );
  });

  test('projection rejects a started habit with no schedule rows', () {
    final fixtureCase = cases.first;
    final snapshot = StatisticsSnapshot(
      coveredFromInclusive: fixtureCase.snapshot.coveredFromInclusive,
      coveredToInclusive: fixtureCase.snapshot.coveredToInclusive,
      habits: [fixtureCase.snapshot.habits.first],
      schedules: const [],
      pauses: const [],
      records: const [],
    );

    expect(
      () => service.projectPeriod(
        snapshot: snapshot,
        key: StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: fixtureCase.expected.anchor,
        ),
        asOf: fixtureCase.asOf,
      ),
      throwsStateError,
    );
  });

  test('lifetime does not require schedule rows after through date', () {
    final fixtureCase = cases.singleWhere(
      (value) => value.id == 'quota_achieved_week',
    );
    final snapshot = StatisticsSnapshot(
      coveredFromInclusive: fixtureCase.snapshot.coveredFromInclusive,
      coveredToInclusive: fixtureCase.asOf,
      habits: fixtureCase.snapshot.habits,
      schedules: [
        fixtureCase.snapshot.schedules.single.copyWith(
          effectiveUntil: fixtureCase.asOf.addDays(1),
        ),
      ],
      pauses: fixtureCase.snapshot.pauses,
      records: fixtureCase.snapshot.records,
    );

    final result = service.projectHabitLifetime(
      snapshot: snapshot,
      habitId: 'quota',
      throughInclusive: fixtureCase.asOf,
      openBusinessDate: fixtureCase.asOf,
    );

    expect(result.cumulativeAchievedHabitDays, 4);
    expect(result.longestContinuity, 1);
  });
}
