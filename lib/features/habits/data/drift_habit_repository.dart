import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/features/habits/data/habit_row_mapper.dart';
import 'package:dailygram/features/habits/domain/habit.dart' as domain;
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';

final class DriftHabitRepository implements HabitRepository {
  DriftHabitRepository(this._database);

  final AppDatabase _database;
  final HabitRowMapper _mapper = const HabitRowMapper();

  @override
  Future<void> create(CreateHabitCommand command) {
    return _guard(() async {
      try {
        await _database
            .into(_database.habits)
            .insert(_mapper.toCompanion(command.habit));
      } on SqliteException catch (error) {
        if (error.extendedResultCode ==
                SqlExtendedError.SQLITE_CONSTRAINT_PRIMARYKEY ||
            error.extendedResultCode ==
                SqlExtendedError.SQLITE_CONSTRAINT_UNIQUE) {
          throw TransactionFailure.conflict(cause: error);
        }
        rethrow;
      }
    });
  }

  @override
  Future<domain.Habit?> getById(String habitId) {
    return _guard(() async {
      final query = _database.select(_database.habits)
        ..where((row) => row.id.equals(habitId));
      final row = await query.getSingleOrNull();
      return row == null ? null : _mapRow(row);
    });
  }

  @override
  Future<List<domain.Habit>> list() {
    return _guard(() async {
      final query = _database.select(_database.habits)
        ..orderBy([
          (row) => OrderingTerm.asc(row.sortOrder),
          (row) => OrderingTerm.asc(row.id),
        ]);
      final rows = await query.get();
      return rows.map(_mapRow).toList(growable: false);
    });
  }

  @override
  Future<void> update(UpdateHabitCommand command) {
    return _guard(() async {
      final statement = _database.update(_database.habits)
        ..where((row) => row.id.equals(command.habit.id));
      final affected = await statement.write(
        _mapper.toCompanion(command.habit),
      );
      if (affected == 0) {
        throw TransactionFailure.notFound(cause: command.habit.id);
      }
    });
  }

  @override
  Future<void> archive(ArchiveHabitCommand command) {
    return _guard(() async {
      final statement = _database.update(_database.habits)
        ..where((row) => row.id.equals(command.habitId));
      final affected = await statement.write(
        HabitsCompanion(
          status: const Value('archived'),
          updatedAtUtc: Value(
            command.updatedAtUtc.toUtc().millisecondsSinceEpoch,
          ),
        ),
      );
      if (affected == 0) {
        throw TransactionFailure.notFound(cause: command.habitId);
      }
    });
  }

  @override
  Future<void> delete(DeleteHabitCommand command) {
    return _guard(() async {
      final statement = _database.delete(_database.habits)
        ..where((row) => row.id.equals(command.habitId));
      final affected = await statement.go();
      if (affected == 0) {
        throw TransactionFailure.notFound(cause: command.habitId);
      }
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TransactionFailure {
      rethrow;
    } on Exception catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }

  domain.Habit _mapRow(Habit row) {
    try {
      return _mapper.fromRow(row);
    } on FormatException catch (error) {
      throw TransactionFailure.storage(cause: error);
    } on ArgumentError catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }
}
