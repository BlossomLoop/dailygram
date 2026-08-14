import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/statistics/data/drift_statistics_read_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:sqlite3/sqlite3.dart' show SqlError, SqliteException;

void main() {
  final from = BusinessDate.parse('2026-08-03');
  final to = BusinessDate.parse('2026-08-09');
  late _StatisticsQueryObserver observer;
  late AppDatabase database;
  late DriftStatisticsReadRepository repository;

  setUp(() async {
    observer = _StatisticsQueryObserver();
    database = AppDatabase(NativeDatabase.memory().interceptWith(observer));
    repository = DriftStatisticsReadRepository(database);
    await database.customSelect('SELECT 1').getSingle();
    observer.reset();
  });

  tearDown(() => database.close());

  for (final size in const [1, 50, 51, 500]) {
    test('$size ids use four ordered reads in one transaction', () async {
      final ids = <String>[];
      for (var index = size - 1; index >= 0; index--) {
        final id = 'habit-${index.toString().padLeft(3, '0')}';
        ids.add(id);
        await _insertHabit(database, id: id, startsOn: from);
        await _insertSchedule(database, habitId: id, from: from);
      }
      observer.reset();

      final snapshot = await repository.loadPeriod(
        habitIds: ids.toSet(),
        fromInclusive: from,
        toInclusive: to,
      );

      expect(
        snapshot.habits.map((value) => value.id),
        orderedEquals([
          for (var index = 0; index < size; index++)
            'habit-${index.toString().padLeft(3, '0')}',
        ]),
      );
      expect(snapshot.schedules, hasLength(size));
      expect(
        snapshot.schedules.map((value) => value.habitId),
        orderedEquals([
          for (var index = 0; index < size; index++)
            'habit-${index.toString().padLeft(3, '0')}',
        ]),
      );
      expect(observer.businessSelects, hasLength(4));
      expect(observer.transactions, 1);
      expect(observer.businessSelects.map(_operationFor), [
        'habits',
        'schedules',
        'pauses',
        'records',
      ]);
      expect(snapshot.coveredFromInclusive, from);
      expect(snapshot.coveredToInclusive, to);
    });
  }

  test('empty ids and inverted ranges return empty without SQL', () async {
    final emptyIds = await repository.loadPeriod(
      habitIds: const {},
      fromInclusive: from,
      toInclusive: to,
    );
    final inverted = await repository.loadPeriod(
      habitIds: const {'habit'},
      fromInclusive: to,
      toInclusive: from,
    );

    expect(emptyIds.habits, isEmpty);
    expect(inverted.habits, isEmpty);
    expect(inverted.coveredFromInclusive, to);
    expect(inverted.coveredToInclusive, to);
    expect(observer.businessSelects, isEmpty);
    expect(observer.transactions, 0);

    final emptyAndInverted = await repository.loadPeriod(
      habitIds: const {},
      fromInclusive: to,
      toInclusive: from,
    );
    expect(emptyAndInverted.habits, isEmpty);
    expect(emptyAndInverted.coveredFromInclusive, to);
    expect(emptyAndInverted.coveredToInclusive, to);
    expect(observer.businessSelects, isEmpty);
    expect(observer.transactions, 0);
  });

  test('blank habit identity fails locally without SQL', () {
    expect(
      () => repository.loadPeriod(
        habitIds: const {' '},
        fromInclusive: from,
        toInclusive: to,
      ),
      throwsA(
        isA<ValidationFailure>().having(
          (failure) => failure.code,
          'code',
          'statistics_read_invalid_habit_id',
        ),
      ),
    );
    expect(observer.businessSelects, isEmpty);
    expect(observer.transactions, 0);
  });

  test('applies schedule pause overlap and inclusive record bounds', () async {
    await _insertHabit(database, id: 'habit', startsOn: from.addDays(-20));
    await _insertSchedule(
      database,
      id: 'old',
      habitId: 'habit',
      from: from.addDays(-20),
      until: from,
    );
    await _insertSchedule(
      database,
      id: 'current',
      habitId: 'habit',
      from: from,
    );
    await _insertPause(
      database,
      id: 'old-pause',
      habitId: 'habit',
      startsOn: from.addDays(-3),
      endsOn: from.addDays(-1),
    );
    await _insertPause(
      database,
      id: 'boundary-pause',
      habitId: 'habit',
      startsOn: from.addDays(-2),
      endsOn: from,
    );
    for (final date in [from.addDays(-1), from, to, to.addDays(1)]) {
      await _insertRecord(database, habitId: 'habit', date: date);
    }
    observer.reset();

    final snapshot = await repository.loadHabitHistory(
      habitId: 'habit',
      fromInclusive: from,
      toInclusive: to,
    );

    expect(snapshot.schedules.map((value) => value.id), ['current']);
    expect(snapshot.pauses.map((value) => value.id), ['boundary-pause']);
    expect(snapshot.records.map((value) => value.businessDate), [from, to]);
    expect(() => snapshot.habits.clear(), throwsUnsupportedError);
    expect(() => snapshot.schedules.clear(), throwsUnsupportedError);
    expect(() => snapshot.pauses.clear(), throwsUnsupportedError);
    expect(() => snapshot.records.clear(), throwsUnsupportedError);
    expect(observer.businessSelects, hasLength(4));
    expect(observer.transactions, 1);
  });

  test('invalid persisted rows map to one UI-safe storage failure', () async {
    await _insertHabit(database, id: 'broken', startsOn: from);
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habits SET record_type = 'raw-secret' WHERE id = 'broken'",
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    observer.reset();

    await expectLater(
      repository.loadPeriod(
        habitIds: const {'broken'},
        fromInclusive: from,
        toInclusive: to,
      ),
      throwsA(
        isA<StorageFailure>()
            .having((failure) => failure.code, 'code', 'statistics_read_failed')
            .having(
              (failure) => failure.userMessage,
              'userMessage',
              isNot(contains('raw-secret')),
            ),
      ),
    );
    expect(observer.businessSelects, hasLength(4));
  });

  test('orphan persisted rows map to one UI-safe storage failure', () async {
    await database.customStatement('PRAGMA foreign_keys = OFF');
    await _insertSchedule(database, habitId: 'orphan', from: from);
    await database.customStatement('PRAGMA foreign_keys = ON');
    observer.reset();

    await expectLater(
      repository.loadPeriod(
        habitIds: const {'orphan'},
        fromInclusive: from,
        toInclusive: to,
      ),
      throwsA(
        isA<StorageFailure>()
            .having((failure) => failure.code, 'code', 'statistics_read_failed')
            .having(
              (failure) => failure.userMessage,
              'userMessage',
              '无法读取统计数据，请重试',
            ),
      ),
    );
    expect(observer.businessSelects, hasLength(4));
  });

  test('all four reads serialize a WAL writer after query one', () async {
    final previousWarningSetting =
        driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases =
          previousWarningSetting,
    );
    await database.close();
    final directory = await Directory.systemTemp.createTemp(
      'dailygram-statistics-snapshot-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/database.sqlite');
    final blockingObserver = _StatisticsQueryObserver();
    final bootstrap = AppDatabase(
      NativeDatabase(file, setup: configureNativeDatabase),
    );
    await _insertHabit(bootstrap, id: 'habit', startsOn: from);
    await _insertSchedule(bootstrap, habitId: 'habit', from: from);
    await bootstrap.close();
    database = AppDatabase(
      NativeDatabase.createInBackground(
        file,
        setup: configureNativeDatabase,
      ).interceptWith(blockingObserver),
    );
    late CommonDatabase writerSqlite;
    final writer = AppDatabase(
      NativeDatabase(
        file,
        setup: (sqlite) {
          configureNativeDatabase(sqlite);
          writerSqlite = sqlite;
        },
      ),
    );
    addTearDown(writer.close);
    repository = DriftStatisticsReadRepository(database);
    await database.customSelect('SELECT 1').getSingle();
    await writer.customSelect('SELECT 1').getSingle();
    writerSqlite.execute('PRAGMA busy_timeout = 0');
    blockingObserver.reset();
    blockingObserver.blockAfterHabits = true;

    final read = repository.loadPeriod(
      habitIds: const {'habit'},
      fromInclusive: from,
      toInclusive: to,
    );
    await blockingObserver.habitsRead.future;
    var writerReachedLock = false;
    try {
      await _insertRecord(writer, habitId: 'habit', date: from);
    } on SqliteException catch (error) {
      expect(error.resultCode, SqlError.SQLITE_BUSY);
      writerReachedLock = true;
    }
    expect(writerReachedLock, isTrue);
    blockingObserver.release.complete();
    final snapshot = await read;
    await _insertRecord(writer, habitId: 'habit', date: from);

    expect(snapshot.records, isEmpty);
    final written = await writer
        .customSelect(
          'SELECT COUNT(*) AS count FROM habit_records',
          readsFrom: {writer.habitRecords},
        )
        .getSingle();
    expect(written.read<int>('count'), 1);
    expect(blockingObserver.businessSelects, hasLength(4));
    expect(blockingObserver.transactions, 1);
  });
}

String _operationFor(String sql) {
  if (sql.contains('FROM "habits"')) return 'habits';
  if (sql.contains('FROM "habit_schedule_versions"')) return 'schedules';
  if (sql.contains('FROM "habit_pauses"')) return 'pauses';
  if (sql.contains('FROM "habit_records"')) return 'records';
  return 'unknown';
}

Future<void> _insertHabit(
  AppDatabase database, {
  required String id,
  required BusinessDate startsOn,
}) {
  return database.customStatement(
    '''
      INSERT INTO habits
        (id, name, record_type, unit, target_value_milli, widget_step_milli,
         color_token, sort_order, status, starts_on, created_at_utc,
         updated_at_utc)
      VALUES (?, ?, 'count', '次', 1000, 1000, 'blue', 0, 'active', ?, 1, 1)
    ''',
    [id, id, startsOn.toString()],
  );
}

Future<void> _insertSchedule(
  AppDatabase database, {
  String? id,
  required String habitId,
  required BusinessDate from,
  BusinessDate? until,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES (?, ?, 'weekdays', 127, 7, 1000, ?, ?, 1)
    ''',
    [id ?? 'schedule-$habitId', habitId, from.toString(), until?.toString()],
  );
}

Future<void> _insertPause(
  AppDatabase database, {
  required String id,
  required String habitId,
  required BusinessDate startsOn,
  BusinessDate? endsOn,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_pauses (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES (?, ?, ?, ?, 1)
    ''',
    [id, habitId, startsOn.toString(), endsOn?.toString()],
  );
}

Future<void> _insertRecord(
  AppDatabase database, {
  required String habitId,
  required BusinessDate date,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES (?, ?, 1000, 1, 'Asia/Shanghai', 480, 1, 1, 'app')
    ''',
    [habitId, date.toString()],
  );
}

final class _StatisticsQueryObserver extends QueryInterceptor {
  final businessSelects = <String>[];
  int transactions = 0;
  bool blockAfterHabits = false;
  Completer<void> habitsRead = Completer<void>();
  Completer<void> release = Completer<void>();

  void reset() {
    businessSelects.clear();
    transactions = 0;
    blockAfterHabits = false;
    habitsRead = Completer<void>();
    release = Completer<void>();
  }

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    transactions += 1;
    return super.beginTransaction(parent);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (_operationFor(statement) != 'unknown') {
      businessSelects.add(statement);
    }
    final result = await super.runSelect(executor, statement, args);
    if (blockAfterHabits && _operationFor(statement) == 'habits') {
      if (!habitsRead.isCompleted) habitsRead.complete();
      await release.future;
    }
    return result;
  }
}
