import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_date_interval_overlap.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart' as domain;
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';

final class DriftPauseRepository implements PauseRepository {
  DriftPauseRepository(this._database);

  final drift_db.AppDatabase _database;

  @override
  Future<void> create(CreatePauseCommand command) {
    return _guard(() {
      return _database.transaction(() async {
        await _assertNoOverlap(command.pause);
        await _insert(command.pause);
      });
    });
  }

  @override
  Future<domain.HabitPause?> findOnDate({
    required String habitId,
    required BusinessDate onDate,
  }) {
    return _guard(() async {
      final date = onDate.toString();
      final query = _database.select(_database.habitPauses)
        ..where(
          (row) =>
              row.habitId.equals(habitId) &
              row.startsOn.isSmallerOrEqualValue(date) &
              (row.endsOn.isNull() | row.endsOn.isBiggerOrEqualValue(date)),
        );
      final rows = await query.get();
      if (rows.length > 1) {
        throw TransactionFailure.conflict(cause: (habitId, onDate));
      }
      return rows.isEmpty ? null : _fromRow(rows.single);
    });
  }

  @override
  Future<domain.HabitPause> getOpen({required String habitId}) {
    return _guard(() async {
      final query = _database.select(_database.habitPauses)
        ..where((row) => row.habitId.equals(habitId) & row.endsOn.isNull());
      final rows = await query.get();
      if (rows.isEmpty) {
        throw TransactionFailure.notFound(cause: habitId);
      }
      if (rows.length != 1) {
        throw TransactionFailure.conflict(cause: habitId);
      }
      return _fromRow(rows.single);
    });
  }

  @override
  Future<domain.HabitPause> closeOpen(CloseOpenPauseCommand command) {
    return _guard(() {
      return _database.transaction(() async {
        final openPause = await getOpen(habitId: command.habitId);
        if (command.endsOn < openPause.startsOn) {
          throw TransactionFailure.validation(cause: command.endsOn);
        }
        final closedPause = openPause.copyWith(endsOn: command.endsOn);
        await _assertNoOverlap(closedPause, excludingId: openPause.id);

        final update = _database.update(_database.habitPauses)
          ..where((row) => row.id.equals(openPause.id) & row.endsOn.isNull());
        final affected = await update.write(
          drift_db.HabitPausesCompanion(
            endsOn: Value(command.endsOn.toString()),
          ),
        );
        if (affected != 1) {
          throw TransactionFailure.conflict(cause: openPause.id);
        }
        return closedPause;
      });
    });
  }

  @override
  Future<domain.HabitPause> reopenClosed(ReopenClosedPauseCommand command) {
    return _guard(() {
      return _database.transaction(() async {
        final query = _database.select(_database.habitPauses)
          ..where(
            (row) =>
                row.id.equals(command.pauseId) &
                row.habitId.equals(command.habitId) &
                row.endsOn.equals(command.expectedEndsOn.toString()),
          );
        final row = await query.getSingleOrNull();
        if (row == null) {
          throw TransactionFailure.conflict(cause: command.pauseId);
        }
        final reopened = _fromRow(row).copyWith(endsOn: null);
        await _assertNoOverlap(reopened, excludingId: reopened.id);

        final update = _database.update(_database.habitPauses)
          ..where(
            (candidate) =>
                candidate.id.equals(command.pauseId) &
                candidate.habitId.equals(command.habitId) &
                candidate.endsOn.equals(command.expectedEndsOn.toString()),
          );
        final affected = await update.write(
          const drift_db.HabitPausesCompanion(endsOn: Value(null)),
        );
        if (affected != 1) {
          throw TransactionFailure.conflict(cause: command.pauseId);
        }
        return reopened;
      });
    });
  }

  @override
  Future<List<domain.HabitPause>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    return _guard(() async {
      if (toInclusive < fromInclusive) {
        throw TransactionFailure.validation(
          cause: (fromInclusive, toInclusive),
        );
      }
      final query = _database.select(_database.habitPauses)
        ..where(
          (row) =>
              row.habitId.equals(habitId) &
              DriftDateIntervalOverlap.closed(
                existingStartsOn: row.startsOn,
                existingEndsOn: row.endsOn,
                candidateStartsOn: fromInclusive.toString(),
                candidateEndsOn: toInclusive.toString(),
              ),
        )
        ..orderBy([
          (row) => OrderingTerm.asc(row.startsOn),
          (row) => OrderingTerm.asc(row.id),
        ]);
      final rows = await query.get();
      return rows.map(_fromRow).toList(growable: false);
    });
  }

  @override
  Future<int> countAvailableDaysInWeek({
    required String habitId,
    required BusinessDate weekStartsOn,
    required BusinessDate habitStartsOn,
  }) {
    return _guard(() async {
      if (habitId.trim().isEmpty || weekStartsOn.weekday != DateTime.monday) {
        throw TransactionFailure.validation(cause: (habitId, weekStartsOn));
      }

      final weekEndsOn = weekStartsOn.addDays(6);
      if (habitStartsOn > weekEndsOn) {
        return 0;
      }
      final firstHabitDay = habitStartsOn > weekStartsOn
          ? habitStartsOn
          : weekStartsOn;
      final pauses = await listInRange(
        habitId: habitId,
        fromInclusive: firstHabitDay,
        toInclusive: weekEndsOn,
      );

      var availableDays = 0;
      for (var day = firstHabitDay; day <= weekEndsOn; day = day.addDays(1)) {
        final isPaused = pauses.any(
          (pause) =>
              pause.startsOn <= day &&
              (pause.endsOn == null || day <= pause.endsOn!),
        );
        if (!isPaused) {
          availableDays++;
        }
      }
      return availableDays;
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

  domain.HabitPause _fromRow(drift_db.HabitPause row) {
    try {
      return domain.HabitPause(
        id: row.id,
        habitId: row.habitId,
        startsOn: BusinessDate.parse(row.startsOn),
        endsOn: row.endsOn == null ? null : BusinessDate.parse(row.endsOn!),
        createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.createdAtUtc,
          isUtc: true,
        ),
      );
    } on FormatException catch (error) {
      throw TransactionFailure.storage(cause: error);
    } on ArgumentError catch (error) {
      throw TransactionFailure.storage(cause: error);
    }
  }

  Future<void> _assertNoOverlap(
    domain.HabitPause pause, {
    String? excludingId,
  }) async {
    final query = _database.select(_database.habitPauses)
      ..where(
        (row) =>
            row.habitId.equals(pause.habitId) &
            DriftDateIntervalOverlap.closed(
              existingStartsOn: row.startsOn,
              existingEndsOn: row.endsOn,
              candidateStartsOn: pause.startsOn.toString(),
              candidateEndsOn: pause.endsOn?.toString(),
            ) &
            (excludingId == null
                ? const Constant(true)
                : row.id.equals(excludingId).not()),
      )
      ..limit(1);
    if ((await query.get()).isNotEmpty) {
      throw TransactionFailure.conflict(cause: pause.id);
    }
  }

  Future<void> _insert(domain.HabitPause pause) async {
    try {
      await _database.into(_database.habitPauses).insert(_toCompanion(pause));
    } on SqliteException catch (error) {
      if (error.extendedResultCode ==
              SqlExtendedError.SQLITE_CONSTRAINT_PRIMARYKEY ||
          error.extendedResultCode ==
              SqlExtendedError.SQLITE_CONSTRAINT_UNIQUE) {
        throw TransactionFailure.conflict(cause: error);
      }
      rethrow;
    }
  }

  drift_db.HabitPausesCompanion _toCompanion(domain.HabitPause pause) {
    return drift_db.HabitPausesCompanion.insert(
      id: pause.id,
      habitId: pause.habitId,
      startsOn: pause.startsOn.toString(),
      endsOn: Value(pause.endsOn?.toString()),
      createdAtUtc: pause.createdAtUtc.millisecondsSinceEpoch,
    );
  }
}
