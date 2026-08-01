import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

BusinessDate previewWeekdaysEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
}) {
  final tomorrow = today.addDays(1);
  return habitStartsOn > tomorrow ? habitStartsOn : tomorrow;
}

BusinessDate previewWeeklyQuotaEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
  required HabitScheduleVersion currentSchedule,
  required bool hasCurrentWeekRecord,
}) {
  if (habitStartsOn > today) {
    if (currentSchedule.kind == ScheduleKind.weeklyQuota) {
      return currentSchedule.effectiveFrom;
    }
    final daysUntilMonday = (DateTime.monday - habitStartsOn.weekday + 7) % 7;
    return habitStartsOn.addDays(daysUntilMonday);
  }
  final thisMonday = today.addDays(1 - today.weekday);
  if (today.weekday == DateTime.monday && !hasCurrentWeekRecord) {
    return today;
  }
  return thisMonday.addDays(7);
}
