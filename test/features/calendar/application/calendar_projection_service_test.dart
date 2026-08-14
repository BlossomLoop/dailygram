import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/statistics/statistics_cases_loader.dart';

void main() {
  final cases = loadStatisticsCases(
    'test/fixtures/statistics/statistics_cases_v1.json',
  );
  const service = CalendarProjectionService();

  test('builds a fixed six-row month with closed hard-goal states', () {
    final fixture = cases.first;
    final projection = service.project(
      snapshot: _augustCoverage(fixture.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );

    expect(projection.cells, hasLength(42));
    expect(
      projection.cells.first.businessDate,
      BusinessDate.parse('2026-07-27'),
    );
    expect(
      projection.cells.last.businessDate,
      BusinessDate.parse('2026-09-06'),
    );
    expect(projection.cells.first.inMonth, isFalse);
    expect(
      projection.day(BusinessDate.parse('2026-08-03'))?.summary.hardGoalStatus,
      CalendarHardGoalStatus.partial,
    );
    expect(
      projection.day(BusinessDate.parse('2026-08-13'))?.summary.hardGoalStatus,
      CalendarHardGoalStatus.future,
    );
    expect(() => projection.cells.clear(), throwsUnsupportedError);
  });

  test('keeps quota records separate and exposes exact weekly progress', () {
    final fixture = cases.singleWhere(
      (value) => value.id == 'quota_achieved_week',
    );
    final projection = service.project(
      snapshot: _augustCoverage(fixture.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );
    final day = projection.day(BusinessDate.parse('2026-08-03'))!;
    final row = day.habits.single;

    expect(day.summary.hardGoalStatus, CalendarHardGoalStatus.noGoal);
    expect(day.summary.completedEligibleRecordCount, 1);
    expect(row.scheduleKind.databaseCode, 'weekly_quota');
    expect(row.quotaProgress?.completedDays, 4);
    expect(row.quotaProgress?.effectiveTargetDays, 3);
    expect(row.quotaProgress?.weekStartsOn, BusinessDate.parse('2026-08-03'));
  });

  test('does not attach quota progress after a midweek kind change', () {
    final fixture = cases.singleWhere(
      (value) => value.id == 'mixed_legacy_week',
    );
    final projection = service.project(
      snapshot: _augustCoverage(fixture.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );

    expect(
      projection
          .day(BusinessDate.parse('2026-08-04'))!
          .habits
          .single
          .quotaProgress,
      isNotNull,
    );
    expect(
      projection
          .day(BusinessDate.parse('2026-08-05'))!
          .habits
          .single
          .quotaProgress,
      isNull,
    );
  });

  test('keeps future-start habits out of an earlier schedule-free month', () {
    final fixture = cases.first;
    final futureHabit = fixture.snapshot.habits.first.copyWith(
      startsOn: BusinessDate.parse('2026-09-03'),
    );
    final projection = service.project(
      snapshot: StatisticsSnapshot(
        coveredFromInclusive: BusinessDate.parse('2026-07-27'),
        coveredToInclusive: BusinessDate.parse('2026-09-06'),
        habits: [futureHabit],
        schedules: const [],
        pauses: const [],
        records: const [],
      ),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );

    expect(projection.day(BusinessDate.parse('2026-08-03'))!.habits, isEmpty);
  });

  test('projects each habit once with linear snapshot grouping', () {
    final fixture = cases.first;
    final metrics = CalendarProjectionMetrics();

    service.project(
      snapshot: _augustCoverage(fixture.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
      metrics: metrics,
    );

    expect(metrics.requirementProjectionCalls, fixture.snapshot.habits.length);
    expect(
      metrics.groupingWorkUnits,
      fixture.snapshot.schedules.length +
          fixture.snapshot.pauses.length +
          fixture.snapshot.records.length,
    );
  });

  test('sorts selected-day rows and preserves lifecycle reasons', () {
    final fixture = cases.first;
    final normal = service.project(
      snapshot: StatisticsSnapshot(
        coveredFromInclusive: fixture.snapshot.coveredFromInclusive,
        coveredToInclusive: fixture.snapshot.coveredToInclusive,
        habits: fixture.snapshot.habits.reversed.toList(),
        schedules: fixture.snapshot.schedules,
        pauses: fixture.snapshot.pauses,
        records: fixture.snapshot.records,
      ),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );
    expect(
      normal
          .day(BusinessDate.parse('2026-08-03'))!
          .habits
          .map((value) => value.habitId),
      ['boolean', 'count', 'number', 'duration'],
    );

    final midweek = cases.singleWhere((value) => value.id == 'start_midweek');
    final lifecycle = service.project(
      snapshot: _augustCoverage(midweek.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: midweek.asOf,
    );
    expect(
      lifecycle.day(BusinessDate.parse('2026-08-03'))!.habits.single.source,
      DailyRequirementSource.lifecycleExcluded,
    );
    expect(
      lifecycle.day(BusinessDate.parse('2026-08-05'))!.summary.hardGoalStatus,
      CalendarHardGoalStatus.complete,
    );
    expect(
      lifecycle.day(BusinessDate.parse('2026-08-07'))!.summary.hardGoalStatus,
      CalendarHardGoalStatus.missed,
    );
    expect(
      lifecycle.day(BusinessDate.parse('2026-08-08'))!.habits.single.source,
      DailyRequirementSource.offSchedule,
    );

    final archived = cases.singleWhere((value) => value.id == 'archived_pause');
    final paused = service.project(
      snapshot: _augustCoverage(archived.snapshot),
      month: CalendarMonthKey(2026, 8),
      asOf: archived.asOf,
    );
    expect(
      paused.day(BusinessDate.parse('2026-08-05'))!.habits.single.source,
      DailyRequirementSource.paused,
    );
  });

  test('breaks equal sort-order ties by name and habit id', () {
    final fixture = cases.first;
    final habits = [
      fixture.snapshot.habits[0].copyWith(name: 'Same', sortOrder: 0),
      fixture.snapshot.habits[1].copyWith(name: 'Alpha', sortOrder: 0),
      fixture.snapshot.habits[2].copyWith(name: 'Same', sortOrder: 0),
      fixture.snapshot.habits[3].copyWith(name: 'Zulu', sortOrder: 1),
    ].reversed.toList();
    final projection = service.project(
      snapshot: StatisticsSnapshot(
        coveredFromInclusive: fixture.snapshot.coveredFromInclusive,
        coveredToInclusive: fixture.snapshot.coveredToInclusive,
        habits: habits,
        schedules: fixture.snapshot.schedules,
        pauses: fixture.snapshot.pauses,
        records: fixture.snapshot.records,
      ),
      month: CalendarMonthKey(2026, 8),
      asOf: fixture.asOf,
    );

    expect(
      projection
          .day(BusinessDate.parse('2026-08-03'))!
          .habits
          .map((value) => value.habitId),
      ['count', 'boolean', 'number', 'duration'],
    );
  });
}

StatisticsSnapshot _augustCoverage(StatisticsSnapshot source) =>
    StatisticsSnapshot(
      coveredFromInclusive: BusinessDate.parse('2026-07-27'),
      coveredToInclusive: BusinessDate.parse('2026-09-06'),
      habits: source.habits,
      schedules: source.schedules,
      pauses: source.pauses,
      records: source.records,
    );
