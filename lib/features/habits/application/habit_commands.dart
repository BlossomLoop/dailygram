import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';

final class HabitReminderWriteMetadata {
  const HabitReminderWriteMetadata({
    required this.shouldRequestNotificationPermission,
    required this.generation,
    this.habitId,
    this.scheduleEffectiveFrom,
  });

  final bool shouldRequestNotificationPermission;
  final int generation;
  final String? habitId;
  final BusinessDate? scheduleEffectiveFrom;
}

final class RecordProjectionCommit {
  const RecordProjectionCommit({
    required this.habitId,
    required this.businessDate,
    required this.scheduleKind,
    required this.writeResult,
  });

  final String habitId;
  final BusinessDate businessDate;
  final ScheduleKind? scheduleKind;
  final RecordWriteResult? writeResult;
}

final class PauseProjectionCommit {
  const PauseProjectionCommit({
    required this.habitId,
    required this.startsOn,
    required this.previousEndsOn,
    required this.currentEndsOn,
  });

  final String habitId;
  final BusinessDate startsOn;
  final BusinessDate? previousEndsOn;
  final BusinessDate? currentEndsOn;

  @override
  bool operator ==(Object other) =>
      other is PauseProjectionCommit &&
      habitId == other.habitId &&
      startsOn == other.startsOn &&
      previousEndsOn == other.previousEndsOn &&
      currentEndsOn == other.currentEndsOn;

  @override
  int get hashCode =>
      Object.hash(habitId, startsOn, previousEndsOn, currentEndsOn);
}

final class LifecycleProjectionCommit {
  const LifecycleProjectionCommit({
    required this.habitId,
    required this.from,
    required this.didMutate,
  });

  final String habitId;
  final BusinessDate? from;
  final bool didMutate;
}

sealed class InitialScheduleDraft {
  const InitialScheduleDraft({required this.dailyTargetValueMilli});

  final int dailyTargetValueMilli;
}

final class WeekdaysScheduleDraft extends InitialScheduleDraft {
  const WeekdaysScheduleDraft({
    required this.weekdaysMask,
    required super.dailyTargetValueMilli,
  });

  final int weekdaysMask;
}

final class WeeklyQuotaScheduleDraft extends InitialScheduleDraft {
  const WeeklyQuotaScheduleDraft({
    required this.weeklyTargetDays,
    required super.dailyTargetValueMilli,
  });

  final int weeklyTargetDays;
}

final class CreateHabitRequest {
  const CreateHabitRequest({
    required this.name,
    required this.recordType,
    required this.unit,
    required this.targetValueMilli,
    required this.widgetStepMilli,
    required this.colorToken,
    required this.sortOrder,
    required this.startsOn,
    required this.initialSchedule,
    this.reminder,
  });

  final String name;
  final RecordType recordType;
  final String unit;
  final int targetValueMilli;
  final int widgetStepMilli;
  final String colorToken;
  final int sortOrder;
  final BusinessDate startsOn;
  final InitialScheduleDraft initialSchedule;
  final ReminderFormDraft? reminder;
}

final class EditHabitDetailsRequest {
  const EditHabitDetailsRequest({
    required this.habitId,
    required this.name,
    required this.unit,
    required this.widgetStepMilli,
    required this.colorToken,
  });

  final String habitId;
  final String name;
  final String unit;
  final int widgetStepMilli;
  final String colorToken;
}

final class EditHabitRequest {
  const EditHabitRequest({
    required this.details,
    this.scheduleReplacement,
    this.reminder,
  });

  final EditHabitDetailsRequest details;
  final ScheduleReplacementRequest? scheduleReplacement;
  final ReminderFormDraft? reminder;
}

final class PauseHabitRequest {
  const PauseHabitRequest({required this.habitId});

  final String habitId;
}

final class ResumeHabitRequest {
  const ResumeHabitRequest({required this.habitId});

  final String habitId;
}

final class ArchiveHabitRequest {
  const ArchiveHabitRequest({required this.habitId});

  final String habitId;
}

final class RestoreHabitRequest {
  const RestoreHabitRequest({required this.habitId});

  final String habitId;
}

final class ReorderHabitsRequest {
  ReorderHabitsRequest({
    required this.status,
    required List<String> orderedHabitIds,
  }) : orderedHabitIds = List.unmodifiable(orderedHabitIds);

  final HabitStatus status;
  final List<String> orderedHabitIds;
}

final class DeleteHabitRequest {
  const DeleteHabitRequest({required this.habitId});

  final String habitId;
}

sealed class ScheduleReplacementRequest {
  const ScheduleReplacementRequest();

  String get habitId;
}

final class ReplaceWeekdaysScheduleRequest extends ScheduleReplacementRequest {
  const ReplaceWeekdaysScheduleRequest({
    required this.habitId,
    required this.effectiveFrom,
    required this.weekdaysMask,
    required this.dailyTargetValueMilli,
  });

  @override
  final String habitId;
  final BusinessDate effectiveFrom;
  final int weekdaysMask;
  final int dailyTargetValueMilli;
}

final class ReplaceWeeklyQuotaScheduleRequest
    extends ScheduleReplacementRequest {
  const ReplaceWeeklyQuotaScheduleRequest({
    required this.habitId,
    required this.weeklyTargetDays,
    required this.dailyTargetValueMilli,
  });

  @override
  final String habitId;
  final int weeklyTargetDays;
  final int dailyTargetValueMilli;
}

sealed class TodayRecordAction {
  const TodayRecordAction();
}

final class TodaySetValue extends TodayRecordAction {
  const TodaySetValue({required this.valueMilli});

  final int valueMilli;
}

final class TodayIncrementValue extends TodayRecordAction {
  const TodayIncrementValue({
    required this.operationId,
    required this.incrementMilli,
  });

  final String operationId;
  final int incrementMilli;
}

final class TodayToggleValue extends TodayRecordAction {
  const TodayToggleValue({required this.operationId});

  final String operationId;
}

final class TodayRecordRequest {
  const TodayRecordRequest({
    required this.habitId,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.writeSource,
    required this.action,
  });

  final String habitId;
  final String timezoneId;
  final int utcOffsetMinutes;
  final WriteSource writeSource;
  final TodayRecordAction action;
}

sealed class HistoricalRecordAction {
  const HistoricalRecordAction();
}

final class HistoricalSetValue extends HistoricalRecordAction {
  const HistoricalSetValue({required this.valueMilli});

  final int valueMilli;
}

final class HistoricalIncrementValue extends HistoricalRecordAction {
  const HistoricalIncrementValue({
    required this.operationId,
    required this.incrementMilli,
  });

  final String operationId;
  final int incrementMilli;
}

final class HistoricalDelete extends HistoricalRecordAction {
  const HistoricalDelete();
}

final class HistoricalRecordRequest {
  const HistoricalRecordRequest({
    required this.habitId,
    required this.businessDate,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.writeSource,
    required this.action,
  });

  final String habitId;
  final BusinessDate businessDate;
  final String timezoneId;
  final int utcOffsetMinutes;
  final WriteSource writeSource;
  final HistoricalRecordAction action;
}
