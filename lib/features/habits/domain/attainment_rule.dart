import 'package:dailygram/features/habits/domain/habit.dart';

/// Explicit outcome for one habit on one business date.
final class AttainmentResult {
  const AttainmentResult({required this.isRequired, required this.isComplete});

  final bool isRequired;
  final bool isComplete;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttainmentResult &&
          isRequired == other.isRequired &&
          isComplete == other.isComplete;

  @override
  int get hashCode => Object.hash(isRequired, isComplete);
}

/// Pure single-day requirement and completion rule.
final class AttainmentRule {
  const AttainmentRule();

  AttainmentResult evaluate({
    required RecordType recordType,
    required int valueMilli,
    required int dailyTargetValueMilli,
    required bool isScheduled,
    required bool isPaused,
  }) {
    if (valueMilli < 0) {
      throw ArgumentError.value(
        valueMilli,
        'valueMilli',
        'Must be non-negative.',
      );
    }
    if (recordType != RecordType.boolean && dailyTargetValueMilli <= 0) {
      throw ArgumentError.value(
        dailyTargetValueMilli,
        'dailyTargetValueMilli',
        'Must be positive for non-boolean records.',
      );
    }

    final isRequired = isScheduled && !isPaused;
    if (!isRequired) {
      return const AttainmentResult(isRequired: false, isComplete: false);
    }

    final threshold = recordType == RecordType.boolean
        ? booleanCompletionValueMilli
        : dailyTargetValueMilli;
    return AttainmentResult(
      isRequired: true,
      isComplete: valueMilli >= threshold,
    );
  }
}
