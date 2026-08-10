import 'dart:collection';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';

enum HabitScheduleDraftKind { weekdays, weeklyQuota }

final class HabitFormValidationException implements Exception {
  HabitFormValidationException(Map<String, String> errors)
    : errors = UnmodifiableMapView(Map.of(errors));

  final Map<String, String> errors;
}

/// Immutable, UI-facing input for both habit creation and maintenance.
final class HabitFormDraft {
  const HabitFormDraft({
    required this.name,
    required this.recordType,
    required this.unit,
    required this.targetValueMilli,
    required this.widgetStepMilli,
    required this.colorToken,
    required this.scheduleKind,
    required this.weekdaysMask,
    required this.weeklyTargetDays,
    required this.startsOn,
    this.reminder = const ReminderFormDraft.disabled(),
  });

  factory HabitFormDraft.defaults({
    required RecordType recordType,
    required String unit,
    required BusinessDate startsOn,
    FollowUpDefault followUpDefault = FollowUpDefault.defaults,
  }) {
    final defaults = switch (recordType) {
      RecordType.boolean => (target: 1000, step: 1000),
      RecordType.count => (target: 1000, step: 1000),
      RecordType.number => (target: 1000, step: 1000),
      RecordType.duration => (target: 30 * 60 * 1000, step: 5 * 60 * 1000),
    };
    return HabitFormDraft(
      name: '',
      recordType: recordType,
      unit: unit,
      targetValueMilli: defaults.target,
      widgetStepMilli: defaults.step,
      colorToken: 'blue',
      scheduleKind: HabitScheduleDraftKind.weekdays,
      weekdaysMask: 0x7f,
      weeklyTargetDays: 7,
      startsOn: startsOn,
      reminder: ReminderFormDraft.defaults(followUpDefault: followUpDefault),
    );
  }

  final String name;
  final RecordType recordType;
  final String unit;
  final int targetValueMilli;
  final int widgetStepMilli;
  final String colorToken;
  final HabitScheduleDraftKind scheduleKind;
  final int weekdaysMask;
  final int weeklyTargetDays;
  final BusinessDate startsOn;
  final ReminderFormDraft reminder;

  HabitFormDraft copyWith({
    String? name,
    RecordType? recordType,
    String? unit,
    int? targetValueMilli,
    int? widgetStepMilli,
    String? colorToken,
    HabitScheduleDraftKind? scheduleKind,
    int? weekdaysMask,
    int? weeklyTargetDays,
    BusinessDate? startsOn,
    ReminderFormDraft? reminder,
  }) {
    return HabitFormDraft(
      name: name ?? this.name,
      recordType: recordType ?? this.recordType,
      unit: unit ?? this.unit,
      targetValueMilli: targetValueMilli ?? this.targetValueMilli,
      widgetStepMilli: widgetStepMilli ?? this.widgetStepMilli,
      colorToken: colorToken ?? this.colorToken,
      scheduleKind: scheduleKind ?? this.scheduleKind,
      weekdaysMask: weekdaysMask ?? this.weekdaysMask,
      weeklyTargetDays: weeklyTargetDays ?? this.weeklyTargetDays,
      startsOn: startsOn ?? this.startsOn,
      reminder: reminder ?? this.reminder,
    );
  }

  Map<String, String> validate() {
    final errors = <String, String>{};
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      errors['name'] = 'habit.validation.name_required';
    } else if (normalizedName.runes.length > 60) {
      errors['name'] = 'habit.validation.name_too_long';
    }
    if (unit.trim().isEmpty) {
      errors['unit'] = 'habit.validation.unit_required';
    }
    if (colorToken.trim().isEmpty) {
      errors['colorToken'] = 'habit.validation.color_required';
    }
    if (targetValueMilli <= 0) {
      errors['targetValueMilli'] = 'habit.validation.target_positive';
    }
    if (widgetStepMilli <= 0) {
      errors['widgetStepMilli'] = 'habit.validation.widget_step_positive';
    }
    switch (scheduleKind) {
      case HabitScheduleDraftKind.weekdays:
        if (weekdaysMask < 1 || weekdaysMask > 0x7f) {
          errors['weekdaysMask'] = 'habit.validation.weekdays_required';
        }
      case HabitScheduleDraftKind.weeklyQuota:
        if (weeklyTargetDays < 1 || weeklyTargetDays > 7) {
          errors['weeklyTargetDays'] = 'habit.validation.weekly_target_range';
        }
    }
    switch (recordType) {
      case RecordType.boolean:
        if (targetValueMilli != booleanCompletionValueMilli) {
          errors['targetValueMilli'] = 'habit.validation.boolean_target_fixed';
        }
        if (widgetStepMilli != booleanCompletionValueMilli) {
          errors['widgetStepMilli'] = 'habit.validation.boolean_step_fixed';
        }
      case RecordType.count:
        if (targetValueMilli > 0 && targetValueMilli % 1000 != 0) {
          errors['targetValueMilli'] = 'habit.validation.count_target_whole';
        }
        if (widgetStepMilli > 0 && widgetStepMilli % 1000 != 0) {
          errors['widgetStepMilli'] = 'habit.validation.count_step_whole';
        }
      case RecordType.number:
        break;
      case RecordType.duration:
        if (targetValueMilli > 0 && targetValueMilli % 1000 != 0) {
          errors['targetValueMilli'] =
              'habit.validation.duration_target_whole_second';
        }
        if (widgetStepMilli > 0 && widgetStepMilli % 1000 != 0) {
          errors['widgetStepMilli'] =
              'habit.validation.duration_step_whole_second';
        }
    }
    return UnmodifiableMapView(errors);
  }

  CreateHabitRequest toCreateRequest({required int sortOrder}) {
    final errors = validate();
    if (errors.isNotEmpty) {
      throw HabitFormValidationException(errors);
    }
    final schedule = switch (scheduleKind) {
      HabitScheduleDraftKind.weekdays => WeekdaysScheduleDraft(
        weekdaysMask: weekdaysMask,
        dailyTargetValueMilli: targetValueMilli,
      ),
      HabitScheduleDraftKind.weeklyQuota => WeeklyQuotaScheduleDraft(
        weeklyTargetDays: weeklyTargetDays,
        dailyTargetValueMilli: targetValueMilli,
      ),
    };
    return CreateHabitRequest(
      name: name.trim(),
      recordType: recordType,
      unit: unit.trim(),
      targetValueMilli: targetValueMilli,
      widgetStepMilli: widgetStepMilli,
      colorToken: colorToken.trim(),
      sortOrder: sortOrder,
      startsOn: startsOn,
      initialSchedule: schedule,
      reminder: reminder,
    );
  }
}
