import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_eligibility_evaluator.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';

/// Pure composition of one bounded weekly read into today's stable list.
final class TodayProjectionService {
  const TodayProjectionService({
    this.requirementProjector = const DailyRequirementProjector(),
    this.weeklyQuotaCalculator = const WeeklyQuotaCalculator(),
    this.reminderEligibilityEvaluator = const ReminderEligibilityEvaluator(),
    this.reminderPlanner = const ReminderPlanner(),
  });

  final DailyRequirementProjector requirementProjector;
  final WeeklyQuotaCalculator weeklyQuotaCalculator;
  final ReminderEligibilityEvaluator reminderEligibilityEvaluator;
  final ReminderPlanner reminderPlanner;

  List<TodayHabitItem> project({
    required BusinessDate businessDate,
    required List<Habit> habits,
    required List<HabitScheduleVersion> schedules,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
    List<ReminderConfig> reminderConfigs = const [],
    DateTime? capturedAtUtc,
    String timezoneId = 'UTC',
    int rolloverMinute = 0,
  }) {
    if (capturedAtUtc != null && !capturedAtUtc.isUtc) {
      throw ArgumentError.value(
        capturedAtUtc,
        'capturedAtUtc',
        'Must be a UTC DateTime.',
      );
    }
    final weekStartsOn = businessDate.addDays(1 - businessDate.weekday);
    final weekEndsOn = weekStartsOn.addDays(6);
    final result = <TodayHabitItem>[];
    final reminderConfigByHabitId = <String, ReminderConfig>{};
    for (final config in reminderConfigs) {
      if (reminderConfigByHabitId.containsKey(config.habitId)) {
        throw StateError(
          'Today projection contains duplicate reminder configurations.',
        );
      }
      reminderConfigByHabitId[config.habitId] = config;
    }

    for (final habit in habits) {
      if (habit.status != HabitStatus.active || habit.startsOn > businessDate) {
        continue;
      }
      final habitSchedules = schedules
          .where((schedule) => schedule.habitId == habit.id)
          .toList(growable: false);
      final effectiveSchedule = _effectiveSchedule(
        habitSchedules,
        businessDate,
      );
      if (effectiveSchedule == null) {
        continue;
      }
      final habitPauses = pauses
          .where((pause) => pause.habitId == habit.id)
          .toList();
      final isWeeklyQuota = effectiveSchedule.kind == ScheduleKind.weeklyQuota;
      if (isWeeklyQuota && habit.startsOn > weekStartsOn) {
        habitPauses.add(
          HabitPause(
            id: 'today-before-start-${habit.id}',
            habitId: habit.id,
            startsOn: weekStartsOn,
            endsOn: habit.startsOn.addDays(-1),
            createdAtUtc: DateTime.utc(1),
          ),
        );
      }
      final habitRecords = records
          .where((record) => record.habitId == habit.id)
          .toList(growable: false);
      final reminderEligible = reminderEligibilityEvaluator
          .evaluate(
            ReminderEligibilitySnapshot(
              habit: habit,
              scheduleVersions: habitSchedules,
              pauses: habitPauses,
              records: habitRecords,
            ),
            businessDate,
          )
          .eligible;
      final projectionStartsOn = isWeeklyQuota || habit.startsOn <= weekStartsOn
          ? weekStartsOn
          : habit.startsOn;
      final requirements = requirementProjector.project(
        habitId: habit.id,
        habitStartsOn: habit.startsOn,
        from: projectionStartsOn,
        to: weekEndsOn,
        scheduleVersions: habitSchedules,
        pauses: habitPauses,
        records: habitRecords,
      );
      final today = requirements.singleWhere(
        (requirement) => requirement.businessDate == businessDate,
      );
      if (!today.eligibleForProgress) {
        continue;
      }

      final weeklyProgress = _weeklyProgress(
        requirements: requirements,
        businessDate: businessDate,
        today: today,
      );
      result.add(
        TodayHabitItem(
          habit: habit,
          valueMilli: today.record?.valueMilli ?? 0,
          targetValueMilli: today.dailyTargetValueMilli,
          isComplete: today.record?.isComplete ?? false,
          weeklyCompletedDays: weeklyProgress.completedDays,
          weeklyTargetDays: weeklyProgress.targetDays,
          isReminderDue: _isReminderDue(
            config: reminderConfigByHabitId[habit.id],
            eligible: reminderEligible,
            businessDate: businessDate,
            capturedAtUtc: capturedAtUtc,
            timezoneId: timezoneId,
            rolloverMinute: rolloverMinute,
          ),
        ),
      );
    }

    result.sort((left, right) {
      final completion = (left.isComplete ? 1 : 0).compareTo(
        right.isComplete ? 1 : 0,
      );
      if (completion != 0) return completion;
      final reminderDue = (left.isReminderDue ? 0 : 1).compareTo(
        right.isReminderDue ? 0 : 1,
      );
      if (reminderDue != 0) return reminderDue;
      final order = left.habit.sortOrder.compareTo(right.habit.sortOrder);
      if (order != 0) return order;
      return left.habit.id.compareTo(right.habit.id);
    });
    return List<TodayHabitItem>.unmodifiable(result);
  }

  bool _isReminderDue({
    required ReminderConfig? config,
    required bool eligible,
    required BusinessDate businessDate,
    required DateTime? capturedAtUtc,
    required String timezoneId,
    required int rolloverMinute,
  }) {
    if (!eligible ||
        config == null ||
        !config.enabled ||
        capturedAtUtc == null) {
      return false;
    }
    return config.minuteOfDays.any(
      (minuteOfDay) => !reminderPlanner
          .resolveWallTime(
            businessDate: businessDate,
            rolloverMinute: rolloverMinute,
            minuteOfDay: minuteOfDay,
            timezoneId: timezoneId,
          )
          .isAfter(capturedAtUtc),
    );
  }

  HabitScheduleVersion? _effectiveSchedule(
    List<HabitScheduleVersion> schedules,
    BusinessDate date,
  ) {
    final effective = schedules.where(
      (schedule) =>
          schedule.effectiveFrom <= date &&
          (schedule.effectiveUntil == null || date < schedule.effectiveUntil!),
    );
    if (effective.length > 1) {
      throw StateError('Multiple schedule versions are effective for $date.');
    }
    return effective.firstOrNull;
  }

  ({int completedDays, int targetDays}) _weeklyProgress({
    required List<DailyRequirement> requirements,
    required BusinessDate businessDate,
    required DailyRequirement today,
  }) {
    if (today.scheduleKind == ScheduleKind.weeklyQuota) {
      final result = weeklyQuotaCalculator.calculate(
        requirements: requirements,
        asOf: businessDate,
      );
      final current = result.single;
      return (
        completedDays: current.completedDays,
        targetDays: current.effectiveTargetDays,
      );
    }
    final weekdayRequirements = requirements.where(
      (requirement) =>
          requirement.scheduleKind == ScheduleKind.weekdays &&
          requirement.eligibleForProgress,
    );
    final completedDays = weekdayRequirements
        .where(
          (requirement) =>
              requirement.businessDate <= businessDate &&
              requirement.record?.isComplete == true,
        )
        .length;
    return (
      completedDays: completedDays,
      targetDays: weekdayRequirements.length,
    );
  }
}
