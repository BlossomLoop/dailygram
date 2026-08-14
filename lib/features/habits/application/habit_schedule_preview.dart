import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

BusinessDate previewScheduleEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
  required ScheduleKind from,
  required ScheduleKind to,
  required bool hasCurrentWeekRecord,
  BusinessDate? currentScheduleEffectiveFrom,
}) {
  if (from == ScheduleKind.weekdays && to == ScheduleKind.weekdays) {
    final tomorrow = today.addDays(1);
    return habitStartsOn > tomorrow ? habitStartsOn : tomorrow;
  }

  if (from == ScheduleKind.weeklyQuota &&
      to == ScheduleKind.weeklyQuota &&
      today.weekday == DateTime.monday &&
      habitStartsOn <= today &&
      currentScheduleEffectiveFrom != null &&
      currentScheduleEffectiveFrom <= today &&
      !hasCurrentWeekRecord) {
    return today;
  }

  var boundary = today.addDays(8 - today.weekday);
  if (from == ScheduleKind.weeklyQuota) {
    final currentBoundary = currentScheduleEffectiveFrom;
    if (currentBoundary == null) {
      throw ArgumentError.notNull('currentScheduleEffectiveFrom');
    }
    if (currentBoundary > boundary) {
      boundary = currentBoundary;
    }
  }
  if (from == ScheduleKind.weekdays &&
      to == ScheduleKind.weeklyQuota &&
      habitStartsOn > boundary) {
    final daysUntilMonday = (DateTime.monday - habitStartsOn.weekday + 7) % 7;
    boundary = habitStartsOn.addDays(daysUntilMonday);
  }
  return boundary;
}

BusinessDate previewWeekdaysEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
}) => previewScheduleEffectiveDate(
  today: today,
  habitStartsOn: habitStartsOn,
  from: ScheduleKind.weekdays,
  to: ScheduleKind.weekdays,
  hasCurrentWeekRecord: false,
);

BusinessDate previewWeeklyQuotaEffectiveDate({
  required BusinessDate today,
  required BusinessDate habitStartsOn,
  required HabitScheduleVersion currentSchedule,
  required bool hasCurrentWeekRecord,
}) => previewScheduleEffectiveDate(
  today: today,
  habitStartsOn: habitStartsOn,
  from: currentSchedule.kind,
  to: ScheduleKind.weeklyQuota,
  hasCurrentWeekRecord: hasCurrentWeekRecord,
  currentScheduleEffectiveFrom: currentSchedule.effectiveFrom,
);
