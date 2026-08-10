import 'package:dailygram/features/habits/domain/habit.dart';

/// Immutable data required to render one habit on the today page.
final class TodayHabitItem {
  const TodayHabitItem({
    required this.habit,
    required this.valueMilli,
    required this.targetValueMilli,
    required this.isComplete,
    required this.weeklyCompletedDays,
    required this.weeklyTargetDays,
    this.isReminderDue = false,
  });

  final Habit habit;
  final int valueMilli;
  final int targetValueMilli;
  final bool isComplete;
  final int weeklyCompletedDays;
  final int weeklyTargetDays;
  final bool isReminderDue;
}
