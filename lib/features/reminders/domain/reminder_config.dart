import 'dart:collection';

import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';

/// Immutable user-owned reminder configuration for one habit.
final class ReminderConfig {
  ReminderConfig._({
    required this.habitId,
    required this.enabled,
    required List<int> minuteOfDays,
    required this.followUpCount,
    required this.followUpIntervalMinutes,
  }) : minuteOfDays = UnmodifiableListView<int>(minuteOfDays);

  static ReminderConfigResult create({
    required String habitId,
    bool enabled = false,
    List<int> minuteOfDays = const [],
    int followUpCount = 2,
    int followUpIntervalMinutes = 30,
  }) {
    final normalizedHabitId = habitId.trim();
    if (normalizedHabitId.isEmpty) {
      return _failure('reminder_habit_required');
    }
    if (minuteOfDays.length > 3) {
      return _failure('reminder_time_limit_exceeded');
    }
    if (minuteOfDays.any((minute) => minute < 0 || minute > 1439)) {
      return _failure('reminder_time_out_of_range');
    }
    if (minuteOfDays.toSet().length != minuteOfDays.length) {
      return _failure('reminder_time_duplicate');
    }
    if (enabled && minuteOfDays.isEmpty) {
      return _failure('reminder_time_required');
    }
    if (followUpCount < 0 || followUpCount > 3) {
      return _failure('reminder_follow_up_count_invalid');
    }
    if (!const {10, 30, 60, 120}.contains(followUpIntervalMinutes)) {
      return _failure('reminder_follow_up_interval_invalid');
    }

    final sortedMinutes = List<int>.of(minuteOfDays)..sort();
    return ReminderConfigSuccess(
      ReminderConfig._(
        habitId: normalizedHabitId,
        enabled: enabled,
        minuteOfDays: sortedMinutes,
        followUpCount: followUpCount,
        followUpIntervalMinutes: followUpIntervalMinutes,
      ),
    );
  }

  static ReminderConfigResult forNewHabit({
    required String habitId,
    required FollowUpDefault followUpDefault,
  }) {
    return create(
      habitId: habitId,
      followUpCount: followUpDefault.enabled ? followUpDefault.count : 0,
      followUpIntervalMinutes: followUpDefault.intervalMinutes,
    );
  }

  final String habitId;
  final bool enabled;
  final List<int> minuteOfDays;
  final int followUpCount;
  final int followUpIntervalMinutes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderConfig &&
          habitId == other.habitId &&
          enabled == other.enabled &&
          _listsEqual(minuteOfDays, other.minuteOfDays) &&
          followUpCount == other.followUpCount &&
          followUpIntervalMinutes == other.followUpIntervalMinutes;

  @override
  int get hashCode => Object.hash(
    habitId,
    enabled,
    Object.hashAll(minuteOfDays),
    followUpCount,
    followUpIntervalMinutes,
  );

  static ReminderConfigFailure _failure(String code) {
    return ReminderConfigFailure(
      AppFailure.validation(code: code, userMessage: '提醒配置无效，请检查后重试'),
    );
  }

  static bool _listsEqual(List<int> left, List<int> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) {
        return false;
      }
    }
    return true;
  }
}

sealed class ReminderConfigResult {
  const ReminderConfigResult();
}

final class ReminderConfigSuccess extends ReminderConfigResult {
  const ReminderConfigSuccess(this.value);

  final ReminderConfig value;
}

final class ReminderConfigFailure extends ReminderConfigResult {
  const ReminderConfigFailure(this.failure);

  final AppFailure failure;
}
