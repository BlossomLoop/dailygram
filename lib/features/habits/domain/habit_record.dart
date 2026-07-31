import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';

enum WriteSource {
  app('app'),
  widget('widget'),
  import('import');

  const WriteSource(this.databaseCode);

  final String databaseCode;

  static WriteSource fromDatabaseCode(String code) {
    for (final value in values) {
      if (value.databaseCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown write source database code: $code');
  }
}

/// One immutable aggregate record for a habit and business date.
final class HabitRecord {
  factory HabitRecord({
    required String habitId,
    required BusinessDate businessDate,
    required int valueMilli,
    required bool isComplete,
    required String timezoneId,
    required int utcOffsetMinutes,
    required DateTime createdAtUtc,
    required DateTime updatedAtUtc,
    required WriteSource writeSource,
  }) {
    final normalizedHabitId = requireNonBlank(habitId, 'habitId');
    if (valueMilli < 0) {
      throw ArgumentError.value(
        valueMilli,
        'valueMilli',
        'Must be non-negative.',
      );
    }
    final normalizedTimezoneId = timezoneId.trim();
    if (normalizedTimezoneId.isEmpty) {
      throw ArgumentError.value(
        timezoneId,
        'timezoneId',
        'Must not be empty after trimming.',
      );
    }
    if (utcOffsetMinutes < -840 || utcOffsetMinutes > 840) {
      throw ArgumentError.value(
        utcOffsetMinutes,
        'utcOffsetMinutes',
        'Must be between -840 and 840.',
      );
    }
    requireChronologicalUtcTimestamps(
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
    );
    return HabitRecord._(
      habitId: normalizedHabitId,
      businessDate: businessDate,
      valueMilli: valueMilli,
      isComplete: isComplete,
      timezoneId: normalizedTimezoneId,
      utcOffsetMinutes: utcOffsetMinutes,
      createdAtUtc: createdAtUtc,
      updatedAtUtc: updatedAtUtc,
      writeSource: writeSource,
    );
  }

  const HabitRecord._({
    required this.habitId,
    required this.businessDate,
    required this.valueMilli,
    required this.isComplete,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    required this.writeSource,
  });

  final String habitId;
  final BusinessDate businessDate;
  final int valueMilli;
  final bool isComplete;
  final String timezoneId;
  final int utcOffsetMinutes;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
  final WriteSource writeSource;

  HabitRecord copyWith({
    String? habitId,
    BusinessDate? businessDate,
    int? valueMilli,
    bool? isComplete,
    String? timezoneId,
    int? utcOffsetMinutes,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
    WriteSource? writeSource,
  }) {
    return HabitRecord(
      habitId: habitId ?? this.habitId,
      businessDate: businessDate ?? this.businessDate,
      valueMilli: valueMilli ?? this.valueMilli,
      isComplete: isComplete ?? this.isComplete,
      timezoneId: timezoneId ?? this.timezoneId,
      utcOffsetMinutes: utcOffsetMinutes ?? this.utcOffsetMinutes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      writeSource: writeSource ?? this.writeSource,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitRecord &&
          habitId == other.habitId &&
          businessDate == other.businessDate &&
          valueMilli == other.valueMilli &&
          isComplete == other.isComplete &&
          timezoneId == other.timezoneId &&
          utcOffsetMinutes == other.utcOffsetMinutes &&
          createdAtUtc == other.createdAtUtc &&
          updatedAtUtc == other.updatedAtUtc &&
          writeSource == other.writeSource;

  @override
  int get hashCode => Object.hash(
    habitId,
    businessDate,
    valueMilli,
    isComplete,
    timezoneId,
    utcOffsetMinutes,
    createdAtUtc,
    updatedAtUtc,
    writeSource,
  );
}
