import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';

abstract interface class PauseRepository {
  Future<void> create(CreatePauseCommand command);

  Future<HabitPause> closeOpen(CloseOpenPauseCommand command);

  Future<HabitPause> reopenClosed(ReopenClosedPauseCommand command);

  /// Reads the habit's only open pause.
  ///
  /// Implementations throw [TransactionFailure.notFound] when none exists and
  /// [TransactionFailure.conflict] when persisted data contains more than one.
  Future<HabitPause> getOpen({required String habitId});

  Future<HabitPause?> findOnDate({
    required String habitId,
    required BusinessDate onDate,
  });

  Future<List<HabitPause>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });

  /// Counts unpaused habit-valid days in a Monday-to-Sunday week.
  Future<int> countAvailableDaysInWeek({
    required String habitId,
    required BusinessDate weekStartsOn,
    required BusinessDate habitStartsOn,
  });
}

final class CreatePauseCommand {
  const CreatePauseCommand({required this.pause});

  final HabitPause pause;
}

/// Closes the habit's only open pause.
///
/// Implementations throw [TransactionFailure.notFound] for no open pause and
/// [TransactionFailure.conflict] if persisted data contains more than one.
final class CloseOpenPauseCommand {
  const CloseOpenPauseCommand({required this.habitId, required this.endsOn});

  final String habitId;
  final BusinessDate endsOn;
}

/// Reopens one exact pause that currently ends on [expectedEndsOn].
final class ReopenClosedPauseCommand {
  const ReopenClosedPauseCommand({
    required this.pauseId,
    required this.habitId,
    required this.expectedEndsOn,
  });

  final String pauseId;
  final String habitId;
  final BusinessDate expectedEndsOn;
}
