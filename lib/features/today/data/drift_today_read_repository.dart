import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/habit_row_mapper.dart';
import 'package:dailygram/features/habits/domain/habit.dart' as habit_domain;
import 'package:dailygram/features/habits/domain/habit_pause.dart'
    as pause_domain;
import 'package:dailygram/features/habits/domain/habit_record.dart'
    as record_domain;
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as schedule_domain;
import 'package:dailygram/features/reminders/domain/reminder_config.dart'
    as reminder_domain;
import 'package:dailygram/features/today/domain/today_read_repository.dart';
import 'package:drift/drift.dart';

final class DriftTodayReadRepository implements TodayReadRepository {
  DriftTodayReadRepository(this._database);

  final drift_db.AppDatabase _database;
  final HabitRowMapper _habitMapper = const HabitRowMapper();

  @override
  Future<TodayReadSlice> loadWeek({
    required BusinessDate weekStartsOn,
    required BusinessDate weekEndsOn,
  }) async {
    if (weekEndsOn < weekStartsOn) {
      throw const AppFailure.validation(
        code: 'today_read_invalid_range',
        userMessage: '日期范围无效',
      );
    }

    try {
      return await _database.transaction(() async {
        final habitsQuery = _database.select(_database.habits)
          ..where(
            (row) =>
                row.status
                    .equals(habit_domain.HabitStatus.archived.databaseCode)
                    .not() &
                row.startsOn.isSmallerOrEqualValue(weekEndsOn.toString()),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.sortOrder),
            (row) => OrderingTerm.asc(row.id),
          ]);
        final habitRows = await habitsQuery.get();
        final habits = habitRows
            .map(_habitMapper.fromRow)
            .toList(growable: false);
        if (habits.isEmpty) {
          return TodayReadSlice(
            habits: const [],
            schedules: const [],
            pauses: const [],
            records: const [],
            reminderConfigs: const [],
          );
        }

        final habitIds = habits.map((habit) => habit.id).toSet();
        final from = weekStartsOn.toString();
        final to = weekEndsOn.toString();

        final schedulesQuery = _database.select(_database.habitScheduleVersions)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.effectiveFrom.isSmallerOrEqualValue(to) &
                (row.effectiveUntil.isNull() |
                    row.effectiveUntil.isBiggerThanValue(from)),
          );
        final scheduleRows = await schedulesQuery.get();

        final pausesQuery = _database.select(_database.habitPauses)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.startsOn.isSmallerOrEqualValue(to) &
                (row.endsOn.isNull() | row.endsOn.isBiggerOrEqualValue(from)),
          );
        final pauseRows = await pausesQuery.get();

        final recordsQuery = _database.select(_database.habitRecords)
          ..where(
            (row) =>
                row.habitId.isIn(habitIds) &
                row.businessDate.isBiggerOrEqualValue(from) &
                row.businessDate.isSmallerOrEqualValue(to),
          );
        final recordRows = await recordsQuery.get();

        final reminderConfigsQuery = _database.select(
          _database.habitReminderConfigs,
        )..where((row) => row.habitId.isIn(habitIds));
        final reminderConfigRows = await reminderConfigsQuery.get();

        final reminderTimesQuery =
            _database.select(_database.habitReminderTimes)
              ..where((row) => row.habitId.isIn(habitIds))
              ..orderBy([
                (row) => OrderingTerm.asc(row.habitId),
                (row) => OrderingTerm.asc(row.minuteOfDay),
              ]);
        final reminderTimeRows = await reminderTimesQuery.get();

        return TodayReadSlice(
          habits: habits,
          schedules: scheduleRows.map(_scheduleFromRow),
          pauses: pauseRows.map(_pauseFromRow),
          records: recordRows.map(_recordFromRow),
          reminderConfigs: _reminderConfigsFromRows(
            reminderConfigRows,
            reminderTimeRows,
          ),
        );
      });
    } on AppFailure {
      rethrow;
    } on ArgumentError catch (error) {
      throw _readFailure(error);
    } on Exception catch (error) {
      throw _readFailure(error);
    }
  }

  AppFailure _readFailure(Object error) {
    return AppFailure.storage(
      code: 'today_read_failed',
      userMessage: '无法读取今天的数据，请重试',
      cause: error,
    );
  }

  schedule_domain.HabitScheduleVersion _scheduleFromRow(
    drift_db.HabitScheduleVersion row,
  ) {
    return schedule_domain.HabitScheduleVersion(
      id: row.id,
      habitId: row.habitId,
      kind: schedule_domain.ScheduleKind.fromDatabaseCode(row.kind),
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
  }

  pause_domain.HabitPause _pauseFromRow(drift_db.HabitPause row) {
    return pause_domain.HabitPause(
      id: row.id,
      habitId: row.habitId,
      startsOn: BusinessDate.parse(row.startsOn),
      endsOn: row.endsOn == null ? null : BusinessDate.parse(row.endsOn!),
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
    );
  }

  record_domain.HabitRecord _recordFromRow(drift_db.HabitRecord row) {
    return record_domain.HabitRecord(
      habitId: row.habitId,
      businessDate: BusinessDate.parse(row.businessDate),
      valueMilli: row.valueMilli,
      isComplete: row.isComplete,
      timezoneId: row.timezoneId,
      utcOffsetMinutes: row.utcOffsetMinutes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAtUtc,
        isUtc: true,
      ),
      writeSource: record_domain.WriteSource.fromDatabaseCode(row.writeSource),
    );
  }

  List<reminder_domain.ReminderConfig> _reminderConfigsFromRows(
    List<drift_db.HabitReminderConfig> configRows,
    List<drift_db.HabitReminderTime> timeRows,
  ) {
    final timesByHabitId = <String, List<int>>{};
    for (final row in timeRows) {
      if (row.id.trim().isEmpty ||
          row.createdAtUtc < 0 ||
          row.updatedAtUtc < row.createdAtUtc) {
        throw const FormatException('Invalid persisted reminder time.');
      }
      (timesByHabitId[row.habitId] ??= []).add(row.minuteOfDay);
    }

    final result = <reminder_domain.ReminderConfig>[];
    final configHabitIds = <String>{};
    for (final row in configRows) {
      if (!configHabitIds.add(row.habitId) ||
          row.createdAtUtc < 0 ||
          row.updatedAtUtc < row.createdAtUtc) {
        throw const FormatException(
          'Invalid persisted reminder configuration.',
        );
      }
      final mapped = reminder_domain.ReminderConfig.create(
        habitId: row.habitId,
        enabled: row.enabled,
        minuteOfDays: timesByHabitId[row.habitId] ?? const [],
        followUpCount: row.followUpCount,
        followUpIntervalMinutes: row.followUpIntervalMinutes,
      );
      switch (mapped) {
        case reminder_domain.ReminderConfigSuccess(:final value):
          result.add(value);
        case reminder_domain.ReminderConfigFailure():
          throw const FormatException(
            'Invalid persisted reminder configuration.',
          );
      }
    }
    if (timesByHabitId.keys.any(
      (habitId) => !configHabitIds.contains(habitId),
    )) {
      throw const FormatException(
        'Reminder times exist without their configuration.',
      );
    }
    return result;
  }
}
