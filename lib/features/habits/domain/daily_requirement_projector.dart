import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

enum DailyRequirementSource { scheduled, paused, offSchedule }

/// The deterministic projection of one habit on one business date.
final class DailyRequirement {
  factory DailyRequirement({
    required String habitId,
    required BusinessDate businessDate,
    required String scheduleId,
    required ScheduleKind scheduleKind,
    required int weeklyTargetDays,
    required int dailyTargetValueMilli,
    required bool eligibleForProgress,
    required bool required,
    required DailyRequirementSource source,
    required HabitRecord? record,
  }) {
    final normalizedHabitId = requireNonBlank(habitId, 'habitId');
    if (record != null && record.habitId != normalizedHabitId) {
      throw ArgumentError.value(
        record.habitId,
        'record',
        'Must belong to $normalizedHabitId.',
      );
    }
    if (record != null && record.businessDate != businessDate) {
      throw ArgumentError.value(
        record.businessDate,
        'record',
        'Must belong to ${businessDate.toString()}.',
      );
    }
    final expectedRequired =
        eligibleForProgress && scheduleKind == ScheduleKind.weekdays;
    if (required != expectedRequired) {
      throw ArgumentError.value(
        required,
        'required',
        'Must match eligibility for a weekdays schedule.',
      );
    }
    if ((source == DailyRequirementSource.scheduled) != eligibleForProgress) {
      throw ArgumentError.value(
        source,
        'source',
        'Scheduled must match progress eligibility.',
      );
    }
    return DailyRequirement._(
      habitId: normalizedHabitId,
      businessDate: businessDate,
      scheduleId: scheduleId,
      scheduleKind: scheduleKind,
      weeklyTargetDays: weeklyTargetDays,
      dailyTargetValueMilli: dailyTargetValueMilli,
      eligibleForProgress: eligibleForProgress,
      required: required,
      source: source,
      record: record,
    );
  }

  const DailyRequirement._({
    required this.habitId,
    required this.businessDate,
    required this.scheduleId,
    required this.scheduleKind,
    required this.weeklyTargetDays,
    required this.dailyTargetValueMilli,
    required this.eligibleForProgress,
    required this.required,
    required this.source,
    required this.record,
  });

  final String habitId;
  final BusinessDate businessDate;
  final String scheduleId;
  final ScheduleKind scheduleKind;
  final int weeklyTargetDays;
  final int dailyTargetValueMilli;

  /// Whether a record on this date may contribute to habit progress.
  final bool eligibleForProgress;

  /// Whether this is a hard daily requirement for streak calculations.
  ///
  /// Weekly-quota dates are eligible for progress but are never hard daily
  /// requirements.
  final bool required;
  final DailyRequirementSource source;
  final HabitRecord? record;

  /// Whether an attached historical record must be ignored by derived rules.
  bool get excludedFromProgress => !eligibleForProgress;
}

/// Projects effective schedules, pauses, and records into bounded daily rules.
final class DailyRequirementProjector {
  const DailyRequirementProjector();

  List<DailyRequirement> project({
    required String habitId,
    required BusinessDate from,
    required BusinessDate to,
    required List<HabitScheduleVersion> scheduleVersions,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
  }) {
    _validateHabitIds(
      habitId: habitId,
      scheduleVersions: scheduleVersions,
      pauses: pauses,
      records: records,
    );
    if (from > to) {
      return const <DailyRequirement>[];
    }

    final recordsByDate = <BusinessDate, HabitRecord>{};
    for (final record in records) {
      if (recordsByDate.containsKey(record.businessDate)) {
        throw StateError(
          'Multiple records exist for ${record.businessDate.toString()}.',
        );
      }
      recordsByDate[record.businessDate] = record;
    }
    final result = <DailyRequirement>[];
    var date = from;
    while (true) {
      final schedule = _scheduleOn(scheduleVersions, date);
      final isPaused = pauses.any(
        (pause) =>
            pause.startsOn <= date &&
            (pause.endsOn == null || date <= pause.endsOn!),
      );
      final isScheduled = switch (schedule.kind) {
        ScheduleKind.weekdays =>
          schedule.weekdaysMask & (1 << (date.weekday - 1)) != 0,
        ScheduleKind.weeklyQuota => true,
      };
      final eligibleForProgress = !isPaused && isScheduled;
      final required =
          eligibleForProgress && schedule.kind == ScheduleKind.weekdays;
      final source = isPaused
          ? DailyRequirementSource.paused
          : isScheduled
          ? DailyRequirementSource.scheduled
          : DailyRequirementSource.offSchedule;

      result.add(
        DailyRequirement(
          habitId: habitId,
          businessDate: date,
          scheduleId: schedule.id,
          scheduleKind: schedule.kind,
          weeklyTargetDays: schedule.weeklyTargetDays,
          dailyTargetValueMilli: schedule.dailyTargetValueMilli,
          eligibleForProgress: eligibleForProgress,
          required: required,
          source: source,
          record: recordsByDate[date],
        ),
      );
      if (date == to) {
        break;
      }
      date = date.addDays(1);
    }
    return List<DailyRequirement>.unmodifiable(result);
  }

  HabitScheduleVersion _scheduleOn(
    List<HabitScheduleVersion> scheduleVersions,
    BusinessDate date,
  ) {
    HabitScheduleVersion? result;
    for (final schedule in scheduleVersions) {
      final isEffective =
          schedule.effectiveFrom <= date &&
          (schedule.effectiveUntil == null || date < schedule.effectiveUntil!);
      if (!isEffective) {
        continue;
      }
      if (result != null) {
        throw StateError(
          'Multiple schedule versions are effective for ${date.toString()}.',
        );
      }
      result = schedule;
    }
    if (result == null) {
      throw StateError(
        'No schedule version is effective for ${date.toString()}.',
      );
    }
    return result;
  }

  void _validateHabitIds({
    required String habitId,
    required List<HabitScheduleVersion> scheduleVersions,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
  }) {
    if (habitId.trim().isEmpty) {
      throw ArgumentError.value(habitId, 'habitId', 'Must not be blank.');
    }
    for (final schedule in scheduleVersions) {
      if (schedule.habitId != habitId) {
        throw ArgumentError.value(
          schedule.habitId,
          'scheduleVersions',
          'Every schedule version must belong to $habitId.',
        );
      }
    }
    for (final pause in pauses) {
      if (pause.habitId != habitId) {
        throw ArgumentError.value(
          pause.habitId,
          'pauses',
          'Every pause must belong to $habitId.',
        );
      }
    }
    for (final record in records) {
      if (record.habitId != habitId) {
        throw ArgumentError.value(
          record.habitId,
          'records',
          'Every record must belong to $habitId.',
        );
      }
    }
  }
}
