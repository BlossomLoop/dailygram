import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

enum WeeklyQuotaStatus { provisional, skipped, achieved, missed }

/// The weekly outcome derived from one complete Monday-to-Sunday projection.
final class WeeklyQuotaResult {
  const WeeklyQuotaResult._({
    required this.weekStartsOn,
    required this.scheduleId,
    required this.configuredTargetDays,
    required this.availableDays,
    required this.effectiveTargetDays,
    required this.completedDays,
    required this.status,
  });

  final BusinessDate weekStartsOn;
  final String scheduleId;
  final int configuredTargetDays;
  final int availableDays;
  final int effectiveTargetDays;
  final int completedDays;
  final WeeklyQuotaStatus status;

  bool get isCompleteWeek => status != WeeklyQuotaStatus.provisional;

  bool get provisional => status == WeeklyQuotaStatus.provisional;

  bool get skipped => status == WeeklyQuotaStatus.skipped;

  /// The final weekly outcome, or null while provisional or fully skipped.
  bool? get achieved => switch (status) {
    WeeklyQuotaStatus.achieved => true,
    WeeklyQuotaStatus.missed => false,
    WeeklyQuotaStatus.provisional || WeeklyQuotaStatus.skipped => null,
  };
}

/// Calculates weekly-quota outcomes from complete daily projections.
final class WeeklyQuotaCalculator {
  const WeeklyQuotaCalculator();

  List<WeeklyQuotaResult> calculate({
    required List<DailyRequirement> requirements,
    required BusinessDate asOf,
  }) {
    if (requirements.isEmpty) {
      return const <WeeklyQuotaResult>[];
    }

    final seenDates = <BusinessDate>{};
    final requirementsByWeek = <BusinessDate, List<DailyRequirement>>{};
    final habitId = requirements.first.habitId;
    for (final requirement in requirements) {
      if (requirement.habitId != habitId) {
        throw StateError('Weekly quota input contains multiple habits.');
      }
      if (!seenDates.add(requirement.businessDate)) {
        throw StateError(
          'Multiple daily requirements exist for '
          '${requirement.businessDate.toString()}.',
        );
      }
      final record = requirement.record;
      if (record != null && record.businessDate != requirement.businessDate) {
        throw StateError(
          'The attached record date does not match '
          '${requirement.businessDate.toString()}.',
        );
      }
      final weekStartsOn = requirement.businessDate.addDays(
        1 - requirement.businessDate.weekday,
      );
      requirementsByWeek
          .putIfAbsent(weekStartsOn, () => <DailyRequirement>[])
          .add(requirement);
    }

    final weekStarts = requirementsByWeek.keys.toList()..sort();
    final results = <WeeklyQuotaResult>[];
    for (final weekStartsOn in weekStarts) {
      final week = requirementsByWeek[weekStartsOn]!;
      week.sort(
        (left, right) => left.businessDate.compareTo(right.businessDate),
      );
      final quotaDays = week
          .where(
            (requirement) =>
                requirement.scheduleKind == ScheduleKind.weeklyQuota,
          )
          .toList(growable: false);
      if (quotaDays.isEmpty) {
        continue;
      }

      for (final requirement in quotaDays) {
        if (requirement.weeklyTargetDays < 1 ||
            requirement.weeklyTargetDays > 7) {
          throw StateError(
            'Weekly quota target must be between one and seven on '
            '${requirement.businessDate.toString()}.',
          );
        }
        if (requirement.source == DailyRequirementSource.offSchedule) {
          throw StateError(
            'Weekly quota dates cannot be off schedule on '
            '${requirement.businessDate.toString()}.',
          );
        }
      }
      _validateCompleteWeek(weekStartsOn, week);

      final firstQuotaDay = quotaDays.first;
      for (final requirement in quotaDays.skip(1)) {
        if (requirement.weeklyTargetDays != firstQuotaDay.weeklyTargetDays) {
          throw StateError(
            'Conflicting quota targets exist in the week starting '
            '${weekStartsOn.toString()}.',
          );
        }
      }

      final availableDays = quotaDays
          .where((requirement) => requirement.eligibleForProgress)
          .length;
      final completedDays = quotaDays
          .where(
            (requirement) =>
                requirement.eligibleForProgress &&
                requirement.businessDate <= asOf &&
                requirement.record?.isComplete == true,
          )
          .length;
      final configuredTargetDays = firstQuotaDay.weeklyTargetDays;
      final effectiveTargetDays = configuredTargetDays < availableDays
          ? configuredTargetDays
          : availableDays;
      final weekEndsOn = weekStartsOn.addDays(6);
      final status = weekEndsOn >= asOf
          ? WeeklyQuotaStatus.provisional
          : availableDays == 0
          ? WeeklyQuotaStatus.skipped
          : completedDays >= effectiveTargetDays
          ? WeeklyQuotaStatus.achieved
          : WeeklyQuotaStatus.missed;

      results.add(
        WeeklyQuotaResult._(
          weekStartsOn: weekStartsOn,
          scheduleId: firstQuotaDay.scheduleId,
          configuredTargetDays: configuredTargetDays,
          availableDays: availableDays,
          effectiveTargetDays: effectiveTargetDays,
          completedDays: completedDays,
          status: status,
        ),
      );
    }

    return List<WeeklyQuotaResult>.unmodifiable(results);
  }

  void _validateCompleteWeek(
    BusinessDate weekStartsOn,
    List<DailyRequirement> week,
  ) {
    if (week.length != 7) {
      throw StateError(
        'The week starting ${weekStartsOn.toString()} must contain seven days.',
      );
    }
    for (var index = 0; index < week.length; index++) {
      if (week[index].businessDate != weekStartsOn.addDays(index)) {
        throw StateError(
          'The week starting ${weekStartsOn.toString()} must cover Monday '
          'through Sunday without gaps.',
        );
      }
    }
  }
}
