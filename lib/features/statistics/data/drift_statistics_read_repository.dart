import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/habit_row_mapper.dart';
import 'package:dailygram/features/statistics/data/statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:drift/drift.dart';

final class DriftStatisticsReadRepository implements StatisticsReadRepository {
  DriftStatisticsReadRepository(this._database);

  final drift_db.AppDatabase _database;
  final HabitRowMapper _habitMapper = const HabitRowMapper();

  @override
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    if (habitIds.any((value) => value.trim().isEmpty)) {
      throw const AppFailure.validation(
        code: 'statistics_read_invalid_habit_id',
        userMessage: '习惯标识无效',
      );
    }
    if (toInclusive < fromInclusive) {
      return Future.value(_emptySnapshot(fromInclusive));
    }
    if (habitIds.isEmpty) {
      return Future.value(
        _emptySnapshot(fromInclusive, toInclusive: toInclusive),
      );
    }
    return _load(
      habitIds: habitIds,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    );
  }

  @override
  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) {
    return loadPeriod(
      habitIds: {habitId},
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    );
  }

  Future<StatisticsSnapshot> _load({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    try {
      return await _database.transaction(() async {
        final habitsQuery = _database.select(_database.habits)
          ..where((row) => row.id.isIn(habitIds))
          ..orderBy([(row) => OrderingTerm.asc(row.id)]);
        final habitRows = await habitsQuery.get();

        final from = fromInclusive.toString();
        final to = toInclusive.toString();
        final schedulesQuery = _database.select(_database.habitScheduleVersions)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.effectiveFrom.isSmallerOrEqualValue(to) &
                (row.effectiveUntil.isNull() |
                    row.effectiveUntil.isBiggerThanValue(from)),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.habitId),
            (row) => OrderingTerm.asc(row.effectiveFrom),
            (row) => OrderingTerm.asc(row.id),
          ]);
        final scheduleRows = await schedulesQuery.get();

        final pausesQuery = _database.select(_database.habitPauses)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.startsOn.isSmallerOrEqualValue(to) &
                (row.endsOn.isNull() | row.endsOn.isBiggerOrEqualValue(from)),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.habitId),
            (row) => OrderingTerm.asc(row.startsOn),
            (row) => OrderingTerm.asc(row.id),
          ]);
        final pauseRows = await pausesQuery.get();

        final recordsQuery = _database.select(_database.habitRecords)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.businessDate.isBiggerOrEqualValue(from) &
                row.businessDate.isSmallerOrEqualValue(to),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.habitId),
            (row) => OrderingTerm.asc(row.businessDate),
          ]);
        final recordRows = await recordsQuery.get();

        return StatisticsSnapshot(
          coveredFromInclusive: fromInclusive,
          coveredToInclusive: toInclusive,
          habits: habitRows.map(_habitMapper.fromRow).toList(growable: false),
          schedules: scheduleRows
              .map(_habitMapper.scheduleFromRow)
              .toList(growable: false),
          pauses: pauseRows
              .map(_habitMapper.pauseFromRow)
              .toList(growable: false),
          records: recordRows
              .map(_habitMapper.recordFromRow)
              .toList(growable: false),
        );
      });
    } on AppFailure {
      rethrow;
    } on ArgumentError catch (error) {
      throw _readFailure(error);
    } on StateError catch (error) {
      throw _readFailure(error);
    } on Exception catch (error) {
      throw _readFailure(error);
    }
  }

  StatisticsSnapshot _emptySnapshot(
    BusinessDate fromInclusive, {
    BusinessDate? toInclusive,
  }) {
    return StatisticsSnapshot(
      coveredFromInclusive: fromInclusive,
      coveredToInclusive: toInclusive ?? fromInclusive,
      habits: const [],
      schedules: const [],
      pauses: const [],
      records: const [],
    );
  }

  StorageFailure _readFailure(Object error) {
    return StorageFailure(
      code: 'statistics_read_failed',
      userMessage: '无法读取统计数据，请重试',
      cause: error,
    );
  }
}
