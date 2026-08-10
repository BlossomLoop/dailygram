import 'dart:collection';

import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';

final class ReminderFormValidationException implements Exception {
  const ReminderFormValidationException(this.code);

  final String code;

  @override
  String toString() => 'ReminderFormValidationException($code)';
}

/// Immutable reminder input owned by the habit form.
final class ReminderFormDraft {
  const ReminderFormDraft.disabled()
    : enabled = false,
      minuteOfDays = const [],
      followUpCount = 2,
      followUpIntervalMinutes = 30;

  ReminderFormDraft._({
    required this.enabled,
    required List<int> minuteOfDays,
    required this.followUpCount,
    required this.followUpIntervalMinutes,
  }) : minuteOfDays = UnmodifiableListView<int>(minuteOfDays);

  factory ReminderFormDraft.defaults({
    required FollowUpDefault followUpDefault,
  }) {
    return ReminderFormDraft._validated(
      enabled: false,
      minuteOfDays: const [],
      followUpCount: followUpDefault.enabled ? followUpDefault.count : 0,
      followUpIntervalMinutes: followUpDefault.intervalMinutes,
    );
  }

  factory ReminderFormDraft.fromConfig(ReminderConfig config) {
    return ReminderFormDraft._validated(
      enabled: config.enabled,
      minuteOfDays: config.minuteOfDays,
      followUpCount: config.followUpCount,
      followUpIntervalMinutes: config.followUpIntervalMinutes,
    );
  }

  factory ReminderFormDraft._validated({
    required bool enabled,
    required List<int> minuteOfDays,
    required int followUpCount,
    required int followUpIntervalMinutes,
  }) {
    final result = ReminderConfig.create(
      habitId: 'draft',
      enabled: enabled,
      minuteOfDays: minuteOfDays,
      followUpCount: followUpCount,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
    return switch (result) {
      ReminderConfigSuccess(:final value) => ReminderFormDraft._(
        enabled: value.enabled,
        minuteOfDays: value.minuteOfDays,
        followUpCount: value.followUpCount,
        followUpIntervalMinutes: value.followUpIntervalMinutes,
      ),
      ReminderConfigFailure(:final failure) =>
        throw ReminderFormValidationException(failure.code),
    };
  }

  final bool enabled;
  final List<int> minuteOfDays;
  final int followUpCount;
  final int followUpIntervalMinutes;

  ReminderFormDraft confirmFirstTime(int minuteOfDay) {
    return ReminderFormDraft._validated(
      enabled: true,
      minuteOfDays: [minuteOfDay],
      followUpCount: followUpCount,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
  }

  ReminderFormDraft disable() {
    return ReminderFormDraft._validated(
      enabled: false,
      minuteOfDays: const [],
      followUpCount: 0,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
  }

  ReminderFormDraft addTime(int minuteOfDay) {
    if (minuteOfDays.contains(minuteOfDay)) {
      throw const ReminderFormValidationException('reminder_time_duplicate');
    }
    if (minuteOfDays.length >= 3) {
      throw const ReminderFormValidationException(
        'reminder_time_limit_exceeded',
      );
    }
    return ReminderFormDraft._validated(
      enabled: true,
      minuteOfDays: [...minuteOfDays, minuteOfDay],
      followUpCount: followUpCount,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
  }

  ReminderFormDraft removeTime(int minuteOfDay) {
    if (!minuteOfDays.contains(minuteOfDay)) return this;
    final remaining = minuteOfDays
        .where((candidate) => candidate != minuteOfDay)
        .toList(growable: false);
    return ReminderFormDraft._validated(
      enabled: remaining.isNotEmpty,
      minuteOfDays: remaining,
      followUpCount: remaining.isEmpty ? 0 : followUpCount,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
  }

  ReminderFormDraft setFollowUp({
    required int count,
    required int intervalMinutes,
  }) {
    return ReminderFormDraft._validated(
      enabled: enabled,
      minuteOfDays: minuteOfDays,
      followUpCount: count,
      followUpIntervalMinutes: intervalMinutes,
    );
  }

  ReminderConfig toConfig({required String habitId}) {
    final result = ReminderConfig.create(
      habitId: habitId,
      enabled: enabled,
      minuteOfDays: minuteOfDays,
      followUpCount: followUpCount,
      followUpIntervalMinutes: followUpIntervalMinutes,
    );
    return switch (result) {
      ReminderConfigSuccess(:final value) => value,
      ReminderConfigFailure(:final failure) =>
        throw ReminderFormValidationException(failure.code),
    };
  }
}
