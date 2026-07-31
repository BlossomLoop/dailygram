import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/domain_validation.dart';

/// An immutable inclusive pause interval for a habit.
final class HabitPause {
  factory HabitPause({
    required String id,
    required String habitId,
    required BusinessDate startsOn,
    BusinessDate? endsOn,
    required DateTime createdAtUtc,
  }) {
    final normalizedId = requireNonBlank(id, 'id');
    final normalizedHabitId = requireNonBlank(habitId, 'habitId');
    if (endsOn != null && endsOn < startsOn) {
      throw ArgumentError.value(
        endsOn,
        'endsOn',
        'Must be on or after startsOn because both bounds are inclusive.',
      );
    }
    requireUtc(createdAtUtc, 'createdAtUtc');
    return HabitPause._(
      id: normalizedId,
      habitId: normalizedHabitId,
      startsOn: startsOn,
      endsOn: endsOn,
      createdAtUtc: createdAtUtc,
    );
  }

  const HabitPause._({
    required this.id,
    required this.habitId,
    required this.startsOn,
    required this.endsOn,
    required this.createdAtUtc,
  });

  static const Object _notProvided = Object();

  final String id;
  final String habitId;
  final BusinessDate startsOn;
  final BusinessDate? endsOn;
  final DateTime createdAtUtc;

  HabitPause copyWith({
    String? id,
    String? habitId,
    BusinessDate? startsOn,
    Object? endsOn = _notProvided,
    DateTime? createdAtUtc,
  }) {
    return HabitPause(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      startsOn: startsOn ?? this.startsOn,
      endsOn: identical(endsOn, _notProvided)
          ? this.endsOn
          : endsOn as BusinessDate?,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HabitPause &&
          id == other.id &&
          habitId == other.habitId &&
          startsOn == other.startsOn &&
          endsOn == other.endsOn &&
          createdAtUtc == other.createdAtUtc;

  @override
  int get hashCode => Object.hash(id, habitId, startsOn, endsOn, createdAtUtc);
}
