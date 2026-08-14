import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';

/// Continuity measured in completed required weekdays.
final class WeekdaysContinuityResult {
  const WeekdaysContinuityResult._({
    required this.currentRequiredDayStreak,
    required this.longestRequiredDayStreak,
  });

  final int currentRequiredDayStreak;
  final int longestRequiredDayStreak;
}

/// Continuity measured in achieved weekly-quota weeks.
final class WeeklyQuotaContinuityResult {
  const WeeklyQuotaContinuityResult._({
    required this.currentAchievedWeekStreak,
    required this.longestAchievedWeekStreak,
  });

  final int currentAchievedWeekStreak;
  final int longestAchievedWeekStreak;
}

/// Derives continuity from already-projected daily requirements.
final class ContinuityCalculator {
  const ContinuityCalculator();

  WeekdaysContinuityResult calculateWeekdays({
    required List<DailyRequirement> requirements,
    required BusinessDate throughInclusive,
    required BusinessDate openBusinessDate,
  }) {
    final sorted = _validatedCopy(requirements);
    var running = 0;
    var longest = 0;

    for (final requirement in sorted) {
      if (requirement.businessDate > throughInclusive) {
        break;
      }
      if (requirement.scheduleKind != ScheduleKind.weekdays) {
        running = 0;
        continue;
      }
      if (!requirement.required) {
        continue;
      }
      if (requirement.record?.isComplete == true) {
        running++;
        if (running > longest) {
          longest = running;
        }
      } else if (requirement.businessDate != openBusinessDate) {
        running = 0;
      }
    }

    return WeekdaysContinuityResult._(
      currentRequiredDayStreak: running,
      longestRequiredDayStreak: longest,
    );
  }

  WeeklyQuotaContinuityResult calculateWeeklyQuota({
    required List<DailyRequirement> requirements,
    required BusinessDate throughInclusive,
  }) {
    final sorted = _validatedCopy(requirements);
    final weeks = const WeeklyQuotaCalculator().calculate(
      requirements: sorted,
      asOf: throughInclusive,
    );
    var running = 0;
    var longest = 0;
    BusinessDate? previousWeekStartsOn;

    for (final week in weeks) {
      if (week.weekStartsOn > throughInclusive) {
        break;
      }
      if (previousWeekStartsOn != null &&
          week.weekStartsOn != previousWeekStartsOn.addDays(7)) {
        running = 0;
      }

      switch (week.status) {
        case WeeklyQuotaStatus.achieved:
          running++;
          if (running > longest) {
            longest = running;
          }
        case WeeklyQuotaStatus.missed:
          running = 0;
        case WeeklyQuotaStatus.skipped:
        case WeeklyQuotaStatus.provisional:
          break;
      }
      previousWeekStartsOn = week.weekStartsOn;
    }

    ScheduleKind? latestKind;
    for (final requirement in sorted) {
      if (requirement.businessDate > throughInclusive) {
        break;
      }
      latestKind = requirement.scheduleKind;
    }
    if (latestKind == ScheduleKind.weekdays) {
      running = 0;
    }

    return WeeklyQuotaContinuityResult._(
      currentAchievedWeekStreak: running,
      longestAchievedWeekStreak: longest,
    );
  }

  List<DailyRequirement> _validatedCopy(List<DailyRequirement> requirements) {
    if (requirements.isEmpty) {
      return const <DailyRequirement>[];
    }
    final habitId = requirements.first.habitId;
    final dates = <BusinessDate>{};
    for (final requirement in requirements) {
      if (requirement.habitId != habitId) {
        throw StateError('Continuity input contains multiple habits.');
      }
      if (!dates.add(requirement.businessDate)) {
        throw StateError(
          'Multiple daily requirements exist for '
          '${requirement.businessDate.toString()}.',
        );
      }
    }
    return List<DailyRequirement>.of(requirements)
      ..sort((left, right) => left.businessDate.compareTo(right.businessDate));
  }
}
