import 'package:drift/drift.dart';

/// Builds SQL overlap predicates for persisted date intervals.
abstract final class DriftDateIntervalOverlap {
  static Expression<bool> closed({
    required GeneratedColumn<String> existingStartsOn,
    required GeneratedColumn<String> existingEndsOn,
    required String candidateStartsOn,
    required String? candidateEndsOn,
  }) {
    final startsBeforeCandidateEnds = candidateEndsOn == null
        ? const Constant(true)
        : existingStartsOn.isSmallerOrEqualValue(candidateEndsOn);
    final endsAfterCandidateStarts =
        existingEndsOn.isNull() |
        existingEndsOn.isBiggerOrEqualValue(candidateStartsOn);
    return startsBeforeCandidateEnds & endsAfterCandidateStarts;
  }

  static Expression<bool> halfOpen({
    required GeneratedColumn<String> existingStartsOn,
    required GeneratedColumn<String> existingEndsOn,
    required String candidateStartsOn,
    required String? candidateEndsOn,
  }) {
    final startsBeforeCandidateEnds = candidateEndsOn == null
        ? const Constant(true)
        : existingStartsOn.isSmallerThanValue(candidateEndsOn);
    final endsAfterCandidateStarts =
        existingEndsOn.isNull() |
        existingEndsOn.isBiggerThanValue(candidateStartsOn);
    return startsBeforeCandidateEnds & endsAfterCandidateStarts;
  }
}
