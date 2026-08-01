import 'package:dailygram/features/habits/domain/habit.dart';

abstract interface class HabitRepository {
  Future<void> create(CreateHabitCommand command);

  Future<Habit?> getById(String habitId);

  Future<List<Habit>> list();

  Future<void> update(UpdateHabitCommand command);

  Future<void> archive(ArchiveHabitCommand command);

  Future<void> delete(DeleteHabitCommand command);
}

final class CreateHabitCommand {
  const CreateHabitCommand({required this.habit});

  final Habit habit;
}

final class UpdateHabitCommand {
  const UpdateHabitCommand({required this.habit});

  final Habit habit;
}

final class ArchiveHabitCommand {
  const ArchiveHabitCommand({
    required this.habitId,
    required this.updatedAtUtc,
  });

  final String habitId;
  final DateTime updatedAtUtc;
}

final class DeleteHabitCommand {
  const DeleteHabitCommand({required this.habitId});

  final String habitId;
}
