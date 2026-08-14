import 'package:dailygram/core/time/business_date.dart';

enum StatisticsPeriod { week, month }

final class StatisticsPeriodKey {
  factory StatisticsPeriodKey({
    required StatisticsPeriod period,
    required BusinessDate anchorBusinessDate,
  }) {
    final canonicalAnchor = switch (period) {
      StatisticsPeriod.week => anchorBusinessDate.addDays(
        1 - anchorBusinessDate.weekday,
      ),
      StatisticsPeriod.month => BusinessDate(
        anchorBusinessDate.year,
        anchorBusinessDate.month,
        1,
      ),
    };
    try {
      final candidate = StatisticsPeriodKey._(period, canonicalAnchor);
      candidate.projectionToInclusive;
      return candidate;
    } on ArgumentError {
      throw ArgumentError.value(
        anchorBusinessDate,
        'anchorBusinessDate',
        'The complete statistics period must fit within BusinessDate.',
      );
    }
  }

  const StatisticsPeriodKey._(this.period, this.anchorBusinessDate);

  final StatisticsPeriod period;
  final BusinessDate anchorBusinessDate;

  BusinessDate get naturalFromInclusive => switch (period) {
    StatisticsPeriod.week => anchorBusinessDate,
    StatisticsPeriod.month => anchorBusinessDate,
  };

  BusinessDate get naturalToInclusive => switch (period) {
    StatisticsPeriod.week => naturalFromInclusive.addDays(6),
    StatisticsPeriod.month =>
      anchorBusinessDate.month == 12
          ? BusinessDate(anchorBusinessDate.year + 1, 1, 1).addDays(-1)
          : BusinessDate(
              anchorBusinessDate.year,
              anchorBusinessDate.month + 1,
              1,
            ).addDays(-1),
  };

  BusinessDate get projectionFromInclusive => switch (period) {
    StatisticsPeriod.week => naturalFromInclusive,
    StatisticsPeriod.month => naturalFromInclusive.addDays(
      1 - naturalFromInclusive.weekday,
    ),
  };

  BusinessDate get projectionToInclusive => switch (period) {
    StatisticsPeriod.week => naturalToInclusive,
    StatisticsPeriod.month =>
      naturalToInclusive.addDays(1 - naturalToInclusive.weekday).addDays(6),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatisticsPeriodKey &&
          period == other.period &&
          anchorBusinessDate == other.anchorBusinessDate;

  @override
  int get hashCode => Object.hash(period, anchorBusinessDate);
}

final class PeriodStatistics {
  const PeriodStatistics({
    required this.completedUnits,
    required this.targetUnits,
    required this.eligibleHabitCount,
    required this.provisional,
  });

  final int completedUnits;
  final int targetUnits;
  final int eligibleHabitCount;
  final bool provisional;

  double? get completionRate =>
      targetUnits == 0 ? null : completedUnits / targetUnits;
}

final class StatisticsOverview {
  StatisticsOverview({
    required this.aggregate,
    required Map<String, PeriodStatistics> byHabit,
  }) : byHabit = Map<String, PeriodStatistics>.unmodifiable(byHabit);

  final PeriodStatistics aggregate;
  final Map<String, PeriodStatistics> byHabit;
}

enum CalendarHardGoalStatus { future, noGoal, complete, partial, missed }

final class CalendarDayProjection {
  const CalendarDayProjection({
    required this.businessDate,
    required this.hardGoalStatus,
    required this.completedEligibleRecordCount,
    required this.completedRequiredCount,
    required this.requiredCount,
  });

  const CalendarDayProjection.empty()
    : businessDate = null,
      hardGoalStatus = CalendarHardGoalStatus.noGoal,
      completedEligibleRecordCount = 0,
      completedRequiredCount = 0,
      requiredCount = 0;

  final BusinessDate? businessDate;
  final CalendarHardGoalStatus hardGoalStatus;
  final int completedEligibleRecordCount;
  final int completedRequiredCount;
  final int requiredCount;
}

enum ContinuityUnit { day, week }

final class HabitLifetimeStatistics {
  const HabitLifetimeStatistics({
    required this.habitId,
    required this.cumulativeAchievedHabitDays,
    required this.currentContinuity,
    required this.longestContinuity,
    required this.continuityUnit,
  });

  const HabitLifetimeStatistics.empty()
    : habitId = '',
      cumulativeAchievedHabitDays = 0,
      currentContinuity = 0,
      longestContinuity = 0,
      continuityUnit = ContinuityUnit.day;

  final String habitId;
  final int cumulativeAchievedHabitDays;
  final int currentContinuity;
  final int longestContinuity;
  final ContinuityUnit continuityUnit;
}

final class TrendPoint {
  const TrendPoint({
    required this.businessDate,
    required this.rawValueMilli,
    required this.effectiveTargetValueMilli,
    required this.eligible,
    required this.complete,
    this.future = false,
  });

  const TrendPoint.empty()
    : businessDate = null,
      rawValueMilli = null,
      effectiveTargetValueMilli = null,
      eligible = false,
      complete = false,
      future = false;

  final BusinessDate? businessDate;
  final int? rawValueMilli;
  final int? effectiveTargetValueMilli;
  final bool eligible;
  final bool complete;
  final bool future;
}
