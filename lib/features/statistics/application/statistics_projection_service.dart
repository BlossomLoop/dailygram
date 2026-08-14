import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/continuity_calculator.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';

final class StatisticsProjectionService {
  const StatisticsProjectionService({
    this.requirementProjector = const DailyRequirementProjector(),
    this.weeklyQuotaCalculator = const WeeklyQuotaCalculator(),
    this.calendarDaySummaryProjector = const CalendarDaySummaryProjector(),
  });

  final DailyRequirementProjector requirementProjector;
  final WeeklyQuotaCalculator weeklyQuotaCalculator;
  final CalendarDaySummaryProjector calendarDaySummaryProjector;

  PeriodStatistics projectPeriod({
    required StatisticsSnapshot snapshot,
    required StatisticsPeriodKey key,
    required BusinessDate asOf,
  }) {
    snapshot.requireCoverage(
      key.projectionFromInclusive,
      key.projectionToInclusive,
    );
    final index = _SnapshotIndex(snapshot);
    return _combinePeriodStatistics(
      snapshot.habits.map(
        (habit) => _projectHabitPeriod(
          requirements: _requirementsForHabit(index, habit, key),
          key: key,
          asOf: asOf,
        ),
      ),
    );
  }

  StatisticsOverview projectOverview({
    required StatisticsSnapshot snapshot,
    required StatisticsPeriodKey key,
    required BusinessDate asOf,
  }) {
    snapshot.requireCoverage(
      key.projectionFromInclusive,
      key.projectionToInclusive,
    );
    final index = _SnapshotIndex(snapshot);
    final byHabit = <String, PeriodStatistics>{};
    final active = <PeriodStatistics>[];
    for (final habit in snapshot.habits) {
      final value = _projectHabitPeriod(
        requirements: _requirementsForHabit(index, habit, key),
        key: key,
        asOf: asOf,
      );
      byHabit[habit.id] = value;
      if (habit.status == HabitStatus.active) active.add(value);
    }
    return StatisticsOverview(
      aggregate: _combinePeriodStatistics(active),
      byHabit: byHabit,
    );
  }

  PeriodStatistics _projectHabitPeriod({
    required List<DailyRequirement> requirements,
    required StatisticsPeriodKey key,
    required BusinessDate asOf,
  }) {
    if (requirements.isEmpty) {
      return const PeriodStatistics(
        completedUnits: 0,
        targetUnits: 0,
        eligibleHabitCount: 0,
        provisional: false,
      );
    }
    var completedUnits = 0;
    var targetUnits = 0;
    var provisional = false;

    final weekdayDays = requirements.where(
      (requirement) =>
          requirement.businessDate >= key.naturalFromInclusive &&
          requirement.businessDate <= key.naturalToInclusive &&
          requirement.businessDate <= asOf &&
          requirement.scheduleKind == ScheduleKind.weekdays &&
          requirement.required,
    );
    final weekdayTarget = weekdayDays.length;
    final weekdayCompleted = weekdayDays
        .where((day) => day.record?.isComplete == true)
        .length;
    if (weekdayTarget > 0) {
      targetUnits += weekdayTarget;
      completedUnits += weekdayCompleted;
      if (key.naturalFromInclusive <= asOf && key.naturalToInclusive >= asOf) {
        provisional = true;
      }
    }

    final quotaWeeks = weeklyQuotaCalculator.calculate(
      requirements: requirements,
      asOf: asOf,
    );
    for (final week in quotaWeeks) {
      if (!_ownsQuotaWeek(key, week.weekStartsOn) ||
          week.weekStartsOn > asOf ||
          week.effectiveTargetDays == 0) {
        continue;
      }
      targetUnits += week.effectiveTargetDays;
      completedUnits += week.completedDays < week.effectiveTargetDays
          ? week.completedDays
          : week.effectiveTargetDays;
      provisional = provisional || week.provisional;
    }
    return PeriodStatistics(
      completedUnits: completedUnits,
      targetUnits: targetUnits,
      eligibleHabitCount: targetUnits == 0 ? 0 : 1,
      provisional: provisional,
    );
  }

  PeriodStatistics _combinePeriodStatistics(Iterable<PeriodStatistics> values) {
    var completedUnits = 0;
    var targetUnits = 0;
    var eligibleHabitCount = 0;
    var provisional = false;
    for (final value in values) {
      completedUnits += value.completedUnits;
      targetUnits += value.targetUnits;
      eligibleHabitCount += value.eligibleHabitCount;
      provisional = provisional || value.provisional;
    }
    return PeriodStatistics(
      completedUnits: completedUnits,
      targetUnits: targetUnits,
      eligibleHabitCount: eligibleHabitCount,
      provisional: provisional,
    );
  }

  List<CalendarDayProjection> projectCalendarDays({
    required StatisticsSnapshot snapshot,
    required StatisticsPeriodKey key,
    required BusinessDate asOf,
  }) {
    snapshot.requireCoverage(
      key.projectionFromInclusive,
      key.projectionToInclusive,
    );
    final index = _SnapshotIndex(snapshot);
    final requirements = <DailyRequirement>[];
    for (final habit in snapshot.habits) {
      requirements.addAll(_requirementsForHabit(index, habit, key));
    }
    return calendarDaySummaryProjector.project(
      requirements: requirements,
      fromInclusive: key.naturalFromInclusive,
      toInclusive: key.naturalToInclusive,
      asOf: asOf,
    );
  }

  List<TrendPoint> projectTrend({
    required StatisticsSnapshot snapshot,
    required String habitId,
    required StatisticsPeriodKey key,
    required BusinessDate asOf,
  }) {
    snapshot.requireCoverage(
      key.projectionFromInclusive,
      key.projectionToInclusive,
    );
    final index = _SnapshotIndex(snapshot);
    final habit = index.habit(habitId);
    final result = _requirementsForHabit(index, habit, key)
        .where(
          (value) =>
              value.businessDate >= key.naturalFromInclusive &&
              value.businessDate <= key.naturalToInclusive,
        )
        .map((value) {
          final future = value.businessDate > asOf;
          final eligible = !future && value.eligibleForProgress;
          return TrendPoint(
            businessDate: value.businessDate,
            rawValueMilli: value.record?.valueMilli,
            effectiveTargetValueMilli: eligible
                ? value.dailyTargetValueMilli
                : null,
            eligible: eligible,
            complete: eligible && value.record?.isComplete == true,
            future: future,
          );
        })
        .toList(growable: false);
    return List<TrendPoint>.unmodifiable(result);
  }

  HabitLifetimeStatistics projectHabitLifetime({
    required StatisticsSnapshot snapshot,
    required String habitId,
    required BusinessDate throughInclusive,
    required BusinessDate openBusinessDate,
  }) {
    final index = _SnapshotIndex(snapshot);
    final habit = index.habit(habitId);
    if (throughInclusive < habit.startsOn) {
      return HabitLifetimeStatistics(
        habitId: habitId,
        cumulativeAchievedHabitDays: 0,
        currentContinuity: 0,
        longestContinuity: 0,
        continuityUnit: ContinuityUnit.day,
      );
    }
    snapshot.requireCoverage(habit.startsOn, throughInclusive);
    final schedules = index.schedulesFor(habitId);
    if (schedules.isEmpty) {
      throw StateError('Started habit $habitId has no schedule rows.');
    }
    final from = habit.startsOn.addDays(1 - habit.startsOn.weekday);
    final to = throughInclusive;
    final requirements = _requirementsForHabitRange(index, habit, from, to);
    final cumulative = requirements
        .where(
          (value) =>
              value.businessDate >= habit.startsOn &&
              value.businessDate <= throughInclusive &&
              value.eligibleForProgress &&
              value.record?.isComplete == true,
        )
        .length;
    final latestKind = requirements
        .lastWhere((value) => value.businessDate <= throughInclusive)
        .scheduleKind;
    if (latestKind == ScheduleKind.weeklyQuota) {
      final lastCompleteWeekEnd = throughInclusive.addDays(
        -throughInclusive.weekday,
      );
      final completeWeekRequirements = requirements
          .where((value) => value.businessDate <= lastCompleteWeekEnd)
          .toList(growable: false);
      if (completeWeekRequirements.isEmpty) {
        return HabitLifetimeStatistics(
          habitId: habitId,
          cumulativeAchievedHabitDays: cumulative,
          currentContinuity: 0,
          longestContinuity: 0,
          continuityUnit: ContinuityUnit.week,
        );
      }
      final continuity = const ContinuityCalculator().calculateWeeklyQuota(
        requirements: completeWeekRequirements,
        throughInclusive: throughInclusive,
      );
      return HabitLifetimeStatistics(
        habitId: habitId,
        cumulativeAchievedHabitDays: cumulative,
        currentContinuity: continuity.currentAchievedWeekStreak,
        longestContinuity: continuity.longestAchievedWeekStreak,
        continuityUnit: ContinuityUnit.week,
      );
    }
    final continuity = const ContinuityCalculator().calculateWeekdays(
      requirements: requirements,
      throughInclusive: throughInclusive,
      openBusinessDate: openBusinessDate,
    );
    return HabitLifetimeStatistics(
      habitId: habitId,
      cumulativeAchievedHabitDays: cumulative,
      currentContinuity: continuity.currentRequiredDayStreak,
      longestContinuity: continuity.longestRequiredDayStreak,
      continuityUnit: ContinuityUnit.day,
    );
  }

  List<DailyRequirement> _requirementsForHabit(
    _SnapshotIndex index,
    Habit habit,
    StatisticsPeriodKey key,
  ) {
    return _requirementsForHabitRange(
      index,
      habit,
      key.projectionFromInclusive,
      key.projectionToInclusive,
    );
  }

  List<DailyRequirement> _requirementsForHabitRange(
    _SnapshotIndex index,
    Habit habit,
    BusinessDate from,
    BusinessDate to,
  ) {
    final schedules = index.schedulesFor(habit.id);
    if (schedules.isEmpty) {
      if (to < habit.startsOn) return const [];
      throw StateError('Started habit ${habit.id} has no schedule rows.');
    }
    return requirementProjector.project(
      habitId: habit.id,
      habitStartsOn: habit.startsOn,
      from: from,
      to: to,
      scheduleVersions: schedules,
      pauses: index.pausesFor(habit.id),
      records: index.recordsFor(habit.id),
    );
  }

  bool _ownsQuotaWeek(StatisticsPeriodKey key, BusinessDate weekStartsOn) =>
      switch (key.period) {
        StatisticsPeriod.week => weekStartsOn == key.naturalFromInclusive,
        StatisticsPeriod.month =>
          weekStartsOn.year == key.anchorBusinessDate.year &&
              weekStartsOn.month == key.anchorBusinessDate.month,
      };
}

final class CalendarDaySummaryProjector {
  const CalendarDaySummaryProjector();

  List<CalendarDayProjection> project({
    required Iterable<DailyRequirement> requirements,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
    required BusinessDate asOf,
  }) {
    final requirementsByDate = <BusinessDate, List<DailyRequirement>>{};
    for (final requirement in requirements) {
      if (requirement.businessDate < fromInclusive ||
          requirement.businessDate > toInclusive) {
        continue;
      }
      requirementsByDate
          .putIfAbsent(requirement.businessDate, () => [])
          .add(requirement);
    }
    final result = <CalendarDayProjection>[];
    var date = fromInclusive;
    while (true) {
      final dailyRequirements = requirementsByDate[date] ?? const [];
      final required = dailyRequirements
          .where((value) => value.required)
          .toList();
      final completedRequired = required
          .where((value) => value.record?.isComplete == true)
          .length;
      final completedEligible = dailyRequirements
          .where(
            (value) =>
                value.eligibleForProgress && value.record?.isComplete == true,
          )
          .length;
      final status = date > asOf
          ? CalendarHardGoalStatus.future
          : required.isEmpty
          ? CalendarHardGoalStatus.noGoal
          : completedRequired == required.length
          ? CalendarHardGoalStatus.complete
          : completedRequired > 0
          ? CalendarHardGoalStatus.partial
          : CalendarHardGoalStatus.missed;
      result.add(
        CalendarDayProjection(
          businessDate: date,
          hardGoalStatus: status,
          completedEligibleRecordCount: completedEligible,
          completedRequiredCount: completedRequired,
          requiredCount: required.length,
        ),
      );
      if (date == toInclusive) break;
      date = date.addDays(1);
    }
    return List<CalendarDayProjection>.unmodifiable(result);
  }
}

final class _SnapshotIndex {
  _SnapshotIndex(StatisticsSnapshot snapshot) {
    for (final habit in snapshot.habits) {
      if (_habits.containsKey(habit.id)) {
        throw StateError('Duplicate habit id ${habit.id}.');
      }
      _habits[habit.id] = habit;
    }
    for (final schedule in snapshot.schedules) {
      _requireHabit(schedule.habitId);
      _schedules.putIfAbsent(schedule.habitId, () => []).add(schedule);
    }
    for (final pause in snapshot.pauses) {
      _requireHabit(pause.habitId);
      _pauses.putIfAbsent(pause.habitId, () => []).add(pause);
    }
    for (final record in snapshot.records) {
      _requireHabit(record.habitId);
      _records.putIfAbsent(record.habitId, () => []).add(record);
    }
  }

  final _habits = <String, Habit>{};
  final _schedules = <String, List<HabitScheduleVersion>>{};
  final _pauses = <String, List<HabitPause>>{};
  final _records = <String, List<HabitRecord>>{};

  Habit habit(String habitId) {
    final result = _habits[habitId];
    if (result == null) throw StateError('Missing habit $habitId.');
    return result;
  }

  List<HabitScheduleVersion> schedulesFor(String habitId) =>
      _schedules[habitId] ?? const [];

  List<HabitPause> pausesFor(String habitId) =>
      _pauses[habitId] ?? const <HabitPause>[];

  List<HabitRecord> recordsFor(String habitId) =>
      _records[habitId] ?? const <HabitRecord>[];

  void _requireHabit(String habitId) {
    if (!_habits.containsKey(habitId)) {
      throw StateError('Statistics row references unknown habit $habitId.');
    }
  }
}
