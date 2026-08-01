import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_date_interval_overlap.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as domain;
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';

final class DriftScheduleRepository implements ScheduleRepository {
  DriftScheduleRepository(this._database);

  final drift_db.AppDatabase _database;

  @override
  Future<void> create(CreateScheduleCommand command) {
    return _guard(() {
      return _database.transaction(() async {
        await _assertNoOverlap(command.schedule);
        await _insert(command.schedule);
      });
    });
  }

  @override
  Future<void> replace(ReplaceScheduleCommand command) {
    return _guard(() {
      return _database.transaction(() async {
        final currentQuery = _database.select(_database.habitScheduleVersions)
          ..where((row) => row.id.equals(command.currentScheduleId));
        final current = await currentQuery.getSingleOrNull();
        if (current == null) {
          throw TransactionFailure.notFound(cause: command.currentScheduleId);
        }
        if (current.effectiveUntil != null) {
          throw TransactionFailure.conflict(cause: command.currentScheduleId);
        }
        final currentEffectiveFrom = BusinessDate.parse(current.effectiveFrom);
        if (current.habitId != command.replacement.habitId ||
            command.replacement.effectiveFrom < currentEffectiveFrom) {
          throw TransactionFailure.conflict(cause: command.currentScheduleId);
        }

        await _assertNoOverlap(
          command.replacement,
          excludingId: command.currentScheduleId,
        );

        final isSameBoundary =
            command.replacement.effectiveFrom == currentEffectiveFrom;
        final affected = isSameBoundary
            ? await (_database.delete(_database.habitScheduleVersions)..where(
                    (row) =>
                        row.id.equals(command.currentScheduleId) &
                        row.effectiveUntil.isNull(),
                  ))
                  .go()
            : await (_database.update(_database.habitScheduleVersions)
                    ..where((row) => row.id.equals(command.currentScheduleId)))
                  .write(
                    drift_db.HabitScheduleVersionsCompanion(
                      effectiveUntil: Value(
                        command.replacement.effectiveFrom.toString(),
                      ),
                    ),
                  );
        if (affected != 1) {
          throw TransactionFailure.notFound(cause: command.currentScheduleId);
        }

        await _insert(command.replacement);
      });
    });
  }

  @override
  Future<domain.HabitScheduleVersion> resolveEffective({
    required String habitId,
    required BusinessDate onDate,
  }) {
    return _guard(() async {
      final date = onDate.toString();
      final query = _database.select(_database.habitScheduleVersions)
        ..where(
          (row) =>
              row.habitId.equals(habitId) &
              row.effectiveFrom.isSmallerOrEqualValue(date) &
              (row.effectiveUntil.isNull() |
                  row.effectiveUntil.isBiggerThanValue(date)),
        );
      final rows = await query.get();
      if (rows.isEmpty) {
        throw TransactionFailure.notFound(cause: (habitId, onDate));
      }
      if (rows.length != 1) {
        throw TransactionFailure.conflict(cause: (habitId, onDate));
      }
      return _fromRow(rows.single);
    });
  }

  @override
  Future<List<domain.HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    return _guard(() async {
      if (habitId.trim().isEmpty || toInclusive < fromInclusive) {
        throw TransactionFailure.validation(
          cause: (habitId, fromInclusive, toInclusive),
        );
      }
      final from = fromInclusive.toString();
      final to = toInclusive.toString();
      final query = _database.select(_database.habitScheduleVersions)
        ..where(
          (row) =>
              row.habitId.equals(habitId) &
              row.effectiveFrom.isSmallerOrEqualValue(to) &
              (row.effectiveUntil.isNull() |
                  row.effectiveUntil.isBiggerThanValue(from)),
        )
        ..orderBy([
          (row) => OrderingTerm.asc(row.effectiveFrom),
          (row) => OrderingTerm.asc(row.id),
        ]);
      final rows = await query.get();
      return List.unmodifiable(rows.map(_fromRow));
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

  domain.HabitScheduleVersion _fromRow(drift_db.HabitScheduleVersion row) {
    try {
      return domain.HabitScheduleVersion(
        id: row.id,
        habitId: row.habitId,
        kind: domain.ScheduleKind.fromDatabaseCode(row.kind),
        weekdaysMask: row.weekdaysMask,
        weeklyTargetDays: row.weeklyTargetDays,
        dailyTargetValueMilli: row.dailyTargetValueMilli,
        effectiveFrom: BusinessDate.parse(row.effectiveFrom),
        effectiveUntil: row.effectiveUntil == null
            ? null
            : BusinessDate.parse(row.effectiveUntil!),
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
    domain.HabitScheduleVersion schedule, {
    String? excludingId,
  }) async {
    final start = schedule.effectiveFrom.toString();
    final end = schedule.effectiveUntil?.toString();
    final query = _database.select(_database.habitScheduleVersions)
      ..where(
        (row) =>
            row.habitId.equals(schedule.habitId) &
            DriftDateIntervalOverlap.halfOpen(
              existingStartsOn: row.effectiveFrom,
              existingEndsOn: row.effectiveUntil,
              candidateStartsOn: start,
              candidateEndsOn: end,
            ) &
            (excludingId == null
                ? const Constant(true)
                : row.id.equals(excludingId).not()),
      )
      ..limit(1);
    if ((await query.get()).isNotEmpty) {
      throw TransactionFailure.conflict(cause: schedule.id);
    }
  }

  Future<void> _insert(domain.HabitScheduleVersion schedule) async {
    try {
      await _database
          .into(_database.habitScheduleVersions)
          .insert(_toCompanion(schedule));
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

  drift_db.HabitScheduleVersionsCompanion _toCompanion(
    domain.HabitScheduleVersion schedule,
  ) {
    return drift_db.HabitScheduleVersionsCompanion.insert(
      id: schedule.id,
      habitId: schedule.habitId,
      kind: schedule.kind.databaseCode,
      weekdaysMask: schedule.weekdaysMask,
      weeklyTargetDays: schedule.weeklyTargetDays,
      dailyTargetValueMilli: schedule.dailyTargetValueMilli,
      effectiveFrom: schedule.effectiveFrom.toString(),
      effectiveUntil: Value(schedule.effectiveUntil?.toString()),
      createdAtUtc: schedule.createdAtUtc.millisecondsSinceEpoch,
    );
  }
}
