import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

enum DailyRequirementSource {
  scheduled,
  paused,
  offSchedule,
  lifecycleExcluded,
}

/// Test-visible counters for the cursor phase of one projection.
final class DailyRequirementProjectionMetrics {
  int _projectedDays = 0;
  int _scheduleCursorAdvances = 0;
  int _pauseCursorAdvances = 0;
  int _recordCursorAdvances = 0;
  int _scheduleCursorComparisons = 0;
  int _pauseCursorComparisons = 0;
  int _recordCursorComparisons = 0;
  int _normalizationWorkUnits = 0;

  int get projectedDays => _projectedDays;
  int get scheduleCursorAdvances => _scheduleCursorAdvances;
  int get pauseCursorAdvances => _pauseCursorAdvances;
  int get recordCursorAdvances => _recordCursorAdvances;
  int get scheduleCursorComparisons => _scheduleCursorComparisons;
  int get pauseCursorComparisons => _pauseCursorComparisons;
  int get recordCursorComparisons => _recordCursorComparisons;
  int get normalizationWorkUnits => _normalizationWorkUnits;

  int get linearWorkUnits =>
      _projectedDays +
      _scheduleCursorAdvances +
      _pauseCursorAdvances +
      _recordCursorAdvances;

  void _reset() {
    _projectedDays = 0;
    _scheduleCursorAdvances = 0;
    _pauseCursorAdvances = 0;
    _recordCursorAdvances = 0;
    _scheduleCursorComparisons = 0;
    _pauseCursorComparisons = 0;
    _recordCursorComparisons = 0;
    _normalizationWorkUnits = 0;
  }
}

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
    required BusinessDate habitStartsOn,
    required BusinessDate from,
    required BusinessDate to,
    required List<HabitScheduleVersion> scheduleVersions,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
    DailyRequirementProjectionMetrics? metrics,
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
    metrics?._reset();

    final schedules = _linearDateSort(
      scheduleVersions,
      (schedule) => schedule.effectiveFrom,
      metrics,
    );
    final sortedPauses = _linearDateSort(
      pauses,
      (pause) => pause.startsOn,
      metrics,
    );
    final sortedRecords = _linearDateSort(
      records,
      (record) => record.businessDate,
      metrics,
    );
    _validateSortedInputs(
      schedules: schedules,
      pauses: sortedPauses,
      records: sortedRecords,
    );
    if (schedules.isEmpty) {
      throw StateError('No schedule versions exist for $habitId.');
    }

    final result = <DailyRequirement>[];
    var scheduleIndex = 0;
    var pauseIndex = 0;
    var recordIndex = 0;
    var date = from;
    while (true) {
      metrics?._projectedDays++;
      while (true) {
        metrics?._scheduleCursorComparisons++;
        if (scheduleIndex + 1 >= schedules.length ||
            schedules[scheduleIndex + 1].effectiveFrom > date) {
          break;
        }
        scheduleIndex++;
        metrics?._scheduleCursorAdvances++;
      }
      final schedule = schedules[scheduleIndex];
      final lifecycleExcluded = date < habitStartsOn;
      if (!lifecycleExcluded && !_isEffective(schedule, date)) {
        throw StateError(
          'No schedule version is effective for ${date.toString()}.',
        );
      }

      while (true) {
        metrics?._pauseCursorComparisons++;
        if (pauseIndex >= sortedPauses.length ||
            sortedPauses[pauseIndex].endsOn == null ||
            sortedPauses[pauseIndex].endsOn! >= date) {
          break;
        }
        pauseIndex++;
        metrics?._pauseCursorAdvances++;
      }
      final isPaused =
          pauseIndex < sortedPauses.length &&
          sortedPauses[pauseIndex].startsOn <= date &&
          (sortedPauses[pauseIndex].endsOn == null ||
              date <= sortedPauses[pauseIndex].endsOn!);

      while (true) {
        metrics?._recordCursorComparisons++;
        if (recordIndex >= sortedRecords.length ||
            sortedRecords[recordIndex].businessDate >= date) {
          break;
        }
        recordIndex++;
        metrics?._recordCursorAdvances++;
      }
      metrics?._recordCursorComparisons++;
      final record =
          recordIndex < sortedRecords.length &&
              sortedRecords[recordIndex].businessDate == date
          ? sortedRecords[recordIndex]
          : null;
      if (record != null) {
        recordIndex++;
        metrics?._recordCursorAdvances++;
      }
      final isScheduled = switch (schedule.kind) {
        ScheduleKind.weekdays =>
          schedule.weekdaysMask & (1 << (date.weekday - 1)) != 0,
        ScheduleKind.weeklyQuota => true,
      };
      final eligibleForProgress =
          !lifecycleExcluded && !isPaused && isScheduled;
      final required =
          eligibleForProgress && schedule.kind == ScheduleKind.weekdays;
      final source = lifecycleExcluded
          ? DailyRequirementSource.lifecycleExcluded
          : isPaused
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
          record: record,
        ),
      );
      if (date == to) {
        break;
      }
      date = date.addDays(1);
    }
    return List<DailyRequirement>.unmodifiable(result);
  }

  bool _isEffective(HabitScheduleVersion schedule, BusinessDate date) =>
      schedule.effectiveFrom <= date &&
      (schedule.effectiveUntil == null || date < schedule.effectiveUntil!);

  List<T> _linearDateSort<T>(
    List<T> values,
    BusinessDate Function(T value) dateOf,
    DailyRequirementProjectionMetrics? metrics,
  ) {
    var source = List<T?>.filled(values.length, null);
    var target = List<T?>.filled(values.length, null);
    for (var index = 0; index < values.length; index++) {
      source[index] = values[index];
      metrics?._normalizationWorkUnits++;
    }

    for (final shift in const [0, 8, 16]) {
      final counts = List<int>.filled(256, 0);
      for (final nullableValue in source) {
        final value = nullableValue as T;
        counts[(_dateKey(dateOf(value)) >> shift) & 0xff]++;
        metrics?._normalizationWorkUnits++;
      }
      var offset = 0;
      for (var bucket = 0; bucket < counts.length; bucket++) {
        final count = counts[bucket];
        counts[bucket] = offset;
        offset += count;
      }
      for (final nullableValue in source) {
        final value = nullableValue as T;
        final bucket = (_dateKey(dateOf(value)) >> shift) & 0xff;
        target[counts[bucket]++] = value;
        metrics?._normalizationWorkUnits++;
      }
      final previousSource = source;
      source = target;
      target = previousSource;
    }

    final result = List<T>.generate(values.length, (index) {
      metrics?._normalizationWorkUnits++;
      return source[index] as T;
    }, growable: false);
    return result;
  }

  int _dateKey(BusinessDate date) =>
      (date.year << 9) | (date.month << 5) | date.day;

  void _validateSortedInputs({
    required List<HabitScheduleVersion> schedules,
    required List<HabitPause> pauses,
    required List<HabitRecord> records,
  }) {
    final scheduleIds = <String>{};
    for (var index = 0; index < schedules.length; index++) {
      final schedule = schedules[index];
      if (!scheduleIds.add(schedule.id)) {
        throw StateError('Duplicate schedule id ${schedule.id}.');
      }
      if (index == 0) continue;
      final previous = schedules[index - 1];
      final previousEnd = previous.effectiveUntil;
      if (previousEnd == null || previousEnd > schedule.effectiveFrom) {
        throw StateError(
          'Schedule versions overlap at ${schedule.effectiveFrom}.',
        );
      }
      if (previousEnd < schedule.effectiveFrom) {
        throw StateError('Schedule versions leave a gap at $previousEnd.');
      }
    }

    final pauseIds = <String>{};
    for (var index = 0; index < pauses.length; index++) {
      final pause = pauses[index];
      if (!pauseIds.add(pause.id)) {
        throw StateError('Duplicate pause id ${pause.id}.');
      }
      if (index == 0) continue;
      final previous = pauses[index - 1];
      if (previous.endsOn == null || previous.endsOn! >= pause.startsOn) {
        throw StateError('Pause intervals overlap at ${pause.startsOn}.');
      }
    }

    BusinessDate? previousRecordDate;
    for (final record in records) {
      if (record.businessDate == previousRecordDate) {
        throw StateError(
          'Multiple records exist for ${record.businessDate.toString()}.',
        );
      }
      previousRecordDate = record.businessDate;
    }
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
