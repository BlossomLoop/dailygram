import 'dart:collection';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

enum ReminderIneligibilityReason {
  inactiveHabit,
  beforeHabitStart,
  paused,
  offSchedule,
  completed,
  weeklyQuotaReached,
}

final class ReminderEligibilityResult {
  const ReminderEligibilityResult._({required this.eligible, this.reason});

  const ReminderEligibilityResult.eligible() : this._(eligible: true);

  const ReminderEligibilityResult.ineligible(ReminderIneligibilityReason reason)
    : this._(eligible: false, reason: reason);

  final bool eligible;
  final ReminderIneligibilityReason? reason;
}

/// One habit's rule inputs captured by the caller in a consistent read.
final class ReminderEligibilitySnapshot {
  ReminderEligibilitySnapshot({
    required this.habit,
    required List<HabitScheduleVersion> scheduleVersions,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
  }) : scheduleVersions = UnmodifiableListView(List.of(scheduleVersions)),
       pauses = UnmodifiableListView(List.of(pauses)),
       records = UnmodifiableListView(List.of(records)) {
    for (final schedule in scheduleVersions) {
      if (schedule.habitId != habit.id) {
        throw ArgumentError('Schedule snapshot contains another habit.');
      }
    }
    for (final pause in pauses) {
      if (pause.habitId != habit.id) {
        throw ArgumentError('Pause snapshot contains another habit.');
      }
    }
    final recordDates = <BusinessDate>{};
    for (final record in records) {
      if (record.habitId != habit.id) {
        throw ArgumentError('Record snapshot contains another habit.');
      }
      if (!recordDates.add(record.businessDate)) {
        throw StateError('Reminder snapshot contains duplicate record dates.');
      }
    }
  }

  final Habit habit;
  final List<HabitScheduleVersion> scheduleVersions;
  final List<HabitPause> pauses;
  final List<HabitRecord> records;
}

/// The single shared source for schedule, pause, completion and quota rules.
final class ReminderEligibilityEvaluator {
  const ReminderEligibilityEvaluator();

  ReminderEligibilityResult evaluate(
    ReminderEligibilitySnapshot snapshot,
    BusinessDate date,
  ) {
    if (snapshot.habit.status != HabitStatus.active) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.inactiveHabit,
      );
    }
    if (date < snapshot.habit.startsOn) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.beforeHabitStart,
      );
    }

    final schedule = _scheduleOn(snapshot.scheduleVersions, date);
    if (_isPaused(snapshot.pauses, date)) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.paused,
      );
    }
    if (!_isScheduled(schedule, date)) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.offSchedule,
      );
    }
    final record = _recordOn(snapshot.records, date);
    if (record?.isComplete == true) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.completed,
      );
    }
    if (schedule.kind == ScheduleKind.weeklyQuota &&
        _quotaReached(snapshot, schedule, date)) {
      return const ReminderEligibilityResult.ineligible(
        ReminderIneligibilityReason.weeklyQuotaReached,
      );
    }
    return const ReminderEligibilityResult.eligible();
  }

  bool _quotaReached(
    ReminderEligibilitySnapshot snapshot,
    HabitScheduleVersion candidateSchedule,
    BusinessDate date,
  ) {
    final monday = date.addDays(1 - date.weekday);
    var availableDays = 0;
    var completedDays = 0;
    for (var offset = 0; offset < 7; offset++) {
      final day = monday.addDays(offset);
      if (day < snapshot.habit.startsOn || _isPaused(snapshot.pauses, day)) {
        continue;
      }
      final schedule = _scheduleOn(snapshot.scheduleVersions, day);
      if (schedule.kind != ScheduleKind.weeklyQuota ||
          schedule.id != candidateSchedule.id) {
        continue;
      }
      availableDays++;
      if (_recordOn(snapshot.records, day)?.isComplete == true) {
        completedDays++;
      }
    }
    final target = candidateSchedule.weeklyTargetDays < availableDays
        ? candidateSchedule.weeklyTargetDays
        : availableDays;
    return target > 0 && completedDays >= target;
  }

  HabitScheduleVersion _scheduleOn(
    List<HabitScheduleVersion> schedules,
    BusinessDate date,
  ) {
    HabitScheduleVersion? match;
    for (final schedule in schedules) {
      final effective =
          schedule.effectiveFrom <= date &&
          (schedule.effectiveUntil == null || date < schedule.effectiveUntil!);
      if (!effective) {
        continue;
      }
      if (match != null) {
        throw StateError('Multiple schedules are effective on $date.');
      }
      match = schedule;
    }
    if (match == null) {
      throw StateError('No schedule is effective on $date.');
    }
    return match;
  }

  bool _isPaused(List<HabitPause> pauses, BusinessDate date) => pauses.any(
    (pause) =>
        pause.startsOn <= date &&
        (pause.endsOn == null || date <= pause.endsOn!),
  );

  bool _isScheduled(HabitScheduleVersion schedule, BusinessDate date) =>
      schedule.kind == ScheduleKind.weeklyQuota ||
      schedule.weekdaysMask & (1 << (date.weekday - 1)) != 0;

  HabitRecord? _recordOn(List<HabitRecord> records, BusinessDate date) {
    for (final record in records) {
      if (record.businessDate == date) {
        return record;
      }
    }
    return null;
  }
}
