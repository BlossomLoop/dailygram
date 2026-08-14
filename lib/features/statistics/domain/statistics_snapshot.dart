import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

/// One immutable, self-contained statistics read snapshot.
final class StatisticsSnapshot {
  StatisticsSnapshot({
    required this.coveredFromInclusive,
    required this.coveredToInclusive,
    required List<Habit> habits,
    required List<HabitScheduleVersion> schedules,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
  }) : habits = List<Habit>.unmodifiable(habits),
       schedules = List<HabitScheduleVersion>.unmodifiable(schedules),
       pauses = List<HabitPause>.unmodifiable(pauses),
       records = List<HabitRecord>.unmodifiable(records) {
    if (coveredFromInclusive > coveredToInclusive) {
      throw StateError('Statistics snapshot coverage is inverted.');
    }
    final habitIds = <String>{};
    for (final habit in habits) {
      if (!habitIds.add(habit.id)) {
        throw StateError('Duplicate habit id ${habit.id}.');
      }
    }
    final scheduleIds = <String>{};
    for (final schedule in schedules) {
      _requireHabit(habitIds, schedule.habitId);
      if (!scheduleIds.add(schedule.id)) {
        throw StateError('Duplicate schedule id ${schedule.id}.');
      }
    }
    final pauseIds = <String>{};
    for (final pause in pauses) {
      _requireHabit(habitIds, pause.habitId);
      if (!pauseIds.add(pause.id)) {
        throw StateError('Duplicate pause id ${pause.id}.');
      }
    }
    final recordKeys = <String>{};
    for (final record in records) {
      _requireHabit(habitIds, record.habitId);
      if (record.businessDate < coveredFromInclusive ||
          record.businessDate > coveredToInclusive) {
        throw StateError(
          'Record ${record.habitId} is outside snapshot coverage.',
        );
      }
      if (!recordKeys.add('${record.habitId}:${record.businessDate}')) {
        throw StateError(
          'Duplicate record date ${record.habitId}:${record.businessDate}.',
        );
      }
    }
  }

  final BusinessDate coveredFromInclusive;
  final BusinessDate coveredToInclusive;

  final List<Habit> habits;
  final List<HabitScheduleVersion> schedules;
  final List<HabitPause> pauses;
  final List<HabitRecord> records;

  void requireCoverage(BusinessDate fromInclusive, BusinessDate toInclusive) {
    if (fromInclusive > toInclusive ||
        coveredFromInclusive > fromInclusive ||
        coveredToInclusive < toInclusive) {
      throw StateError(
        'Statistics snapshot does not cover the requested range.',
      );
    }
  }

  static void _requireHabit(Set<String> habitIds, String habitId) {
    if (!habitIds.contains(habitId)) {
      throw StateError('Statistics row references unknown habit $habitId.');
    }
  }
}
