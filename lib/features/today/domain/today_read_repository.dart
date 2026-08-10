import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';

/// One bounded snapshot used to project the current week without N+1 reads.
final class TodayReadSlice {
  TodayReadSlice({
    required Iterable<Habit> habits,
    required Iterable<HabitScheduleVersion> schedules,
    required Iterable<HabitPause> pauses,
    required Iterable<HabitRecord> records,
    Iterable<ReminderConfig> reminderConfigs = const [],
  }) : habits = List<Habit>.unmodifiable(habits),
       schedules = List<HabitScheduleVersion>.unmodifiable(schedules),
       pauses = List<HabitPause>.unmodifiable(pauses),
       records = List<HabitRecord>.unmodifiable(records),
       reminderConfigs = List<ReminderConfig>.unmodifiable(reminderConfigs);

  final List<Habit> habits;
  final List<HabitScheduleVersion> schedules;
  final List<HabitPause> pauses;
  final List<HabitRecord> records;
  final List<ReminderConfig> reminderConfigs;
}

abstract interface class TodayReadRepository {
  Future<TodayReadSlice> loadWeek({
    required BusinessDate weekStartsOn,
    required BusinessDate weekEndsOn,
  });
}
