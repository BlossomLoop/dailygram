import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';

enum ScheduleKind {
  weekdays('weekdays'),
  weeklyQuota('weekly_quota');

  const ScheduleKind(this.databaseCode);

  final String databaseCode;

  static ScheduleKind fromDatabaseCode(String code) {
    for (final value in values) {
      if (value.databaseCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown schedule kind database code: $code');
  }
}

/// An immutable, effective-dated habit schedule.
final class HabitScheduleVersion {
  factory HabitScheduleVersion({
    required String id,
    required String habitId,
    required ScheduleKind kind,
    required int weekdaysMask,
    required int weeklyTargetDays,
    required int dailyTargetValueMilli,
    required BusinessDate effectiveFrom,
    BusinessDate? effectiveUntil,
    required DateTime createdAtUtc,
  }) {
    final normalizedId = requireNonBlank(id, 'id');
    final normalizedHabitId = requireNonBlank(habitId, 'habitId');
    if (dailyTargetValueMilli <= 0) {
      throw ArgumentError.value(
        dailyTargetValueMilli,
        'dailyTargetValueMilli',
        'Must be positive.',
      );
    }
    if (effectiveUntil != null && effectiveUntil <= effectiveFrom) {
      throw ArgumentError.value(
        effectiveUntil,
        'effectiveUntil',
        'Must be after effectiveFrom because the upper bound is exclusive.',
      );
    }
    requireUtc(createdAtUtc, 'createdAtUtc');

    switch (kind) {
      case ScheduleKind.weekdays:
        if (weekdaysMask < 1 || weekdaysMask > 0x7f) {
          throw ArgumentError.value(
            weekdaysMask,
            'weekdaysMask',
            'Weekdays schedules require a non-empty seven-bit mask.',
          );
        }
        if (weeklyTargetDays != _setBitCount(weekdaysMask)) {
          throw ArgumentError.value(
            weeklyTargetDays,
            'weeklyTargetDays',
            'Must match the number of selected weekdays.',
          );
        }
      case ScheduleKind.weeklyQuota:
        if (weekdaysMask != 0) {
          throw ArgumentError.value(
            weekdaysMask,
            'weekdaysMask',
            'Weekly quota schedules must use a zero weekdays mask.',
          );
        }
        if (weeklyTargetDays < 1 || weeklyTargetDays > 7) {
          throw ArgumentError.value(
            weeklyTargetDays,
            'weeklyTargetDays',
            'Weekly quota must be between 1 and 7.',
          );
        }
        if (effectiveFrom.weekday != DateTime.monday) {
          throw ArgumentError.value(
            effectiveFrom,
            'effectiveFrom',
            'Weekly quota schedule versions must start on Monday.',
          );
        }
    }

    return HabitScheduleVersion._(
      id: normalizedId,
      habitId: normalizedHabitId,
      kind: kind,
      weekdaysMask: weekdaysMask,
      weeklyTargetDays: weeklyTargetDays,
      dailyTargetValueMilli: dailyTargetValueMilli,
      effectiveFrom: effectiveFrom,
      effectiveUntil: effectiveUntil,
      createdAtUtc: createdAtUtc,
    );
  }

  const HabitScheduleVersion._({
    required this.id,
    required this.habitId,
    required this.kind,
    required this.weekdaysMask,
    required this.weeklyTargetDays,
    required this.dailyTargetValueMilli,
    required this.effectiveFrom,
    required this.effectiveUntil,
    required this.createdAtUtc,
  });

  static const Object _notProvided = Object();

  final String id;
  final String habitId;
  final ScheduleKind kind;
  final int weekdaysMask;
  final int weeklyTargetDays;
  final int dailyTargetValueMilli;
  final BusinessDate effectiveFrom;
  final BusinessDate? effectiveUntil;
  final DateTime createdAtUtc;

  HabitScheduleVersion copyWith({
    String? id,
    String? habitId,
    ScheduleKind? kind,
    int? weekdaysMask,
    int? weeklyTargetDays,
    int? dailyTargetValueMilli,
    BusinessDate? effectiveFrom,
    Object? effectiveUntil = _notProvided,
    DateTime? createdAtUtc,
  }) {
    return HabitScheduleVersion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      kind: kind ?? this.kind,
      weekdaysMask: weekdaysMask ?? this.weekdaysMask,
      weeklyTargetDays: weeklyTargetDays ?? this.weeklyTargetDays,
      dailyTargetValueMilli:
          dailyTargetValueMilli ?? this.dailyTargetValueMilli,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveUntil: identical(effectiveUntil, _notProvided)
          ? this.effectiveUntil
          : effectiveUntil as BusinessDate?,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitScheduleVersion &&
          id == other.id &&
          habitId == other.habitId &&
          kind == other.kind &&
          weekdaysMask == other.weekdaysMask &&
          weeklyTargetDays == other.weeklyTargetDays &&
          dailyTargetValueMilli == other.dailyTargetValueMilli &&
          effectiveFrom == other.effectiveFrom &&
          effectiveUntil == other.effectiveUntil &&
          createdAtUtc == other.createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    habitId,
    kind,
    weekdaysMask,
    weeklyTargetDays,
    dailyTargetValueMilli,
    effectiveFrom,
    effectiveUntil,
    createdAtUtc,
  );

  static int _setBitCount(int value) {
    var remaining = value;
    var count = 0;
    while (remaining != 0) {
      count += remaining & 1;
      remaining >>= 1;
    }
    return count;
  }
}
