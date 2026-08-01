import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

abstract interface class ScheduleRepository {
  Future<void> create(CreateScheduleCommand command);

  Future<void> replace(ReplaceScheduleCommand command);

  Future<HabitScheduleVersion> resolveEffective({
    required String habitId,
    required BusinessDate onDate,
  });

  Future<List<HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });
}

final class CreateScheduleCommand {
  const CreateScheduleCommand({required this.schedule});

  final HabitScheduleVersion schedule;
}

/// Replaces one open version as a single atomic repository action.
///
/// A later boundary closes the current version before insertion. An equal
/// boundary removes the current version before insertion, for callers that
/// have established that no history exists at that boundary.
final class ReplaceScheduleCommand {
  const ReplaceScheduleCommand({
    required this.currentScheduleId,
    required this.replacement,
  });

  final String currentScheduleId;
  final HabitScheduleVersion replacement;
}
