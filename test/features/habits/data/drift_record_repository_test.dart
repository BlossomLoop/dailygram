import 'dart:io';

import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:sqlite3/sqlite3.dart' show SqlError, SqliteException;

void main() {
  late AppDatabase database;
  late DriftRecordRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    await DriftHabitRepository(
      database,
    ).create(CreateHabitCommand(habit: _habit()));
    repository = DriftRecordRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('setValue inserts then updates one habit-date row', () async {
    final createdAt = DateTime.utc(2026, 7, 31, 1);
    final first = await repository.setValue(
      SetRecordValueCommand(
        context: _context(writtenAtUtc: createdAt),
        valueMilli: 9000,
      ),
    );

    expect(first.didApply, isTrue);
    expect(
      first.record,
      HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 9000,
        isComplete: false,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        createdAtUtc: createdAt,
        updatedAtUtc: createdAt,
        writeSource: WriteSource.app,
      ),
    );

    final updatedAt = DateTime.utc(2026, 7, 31, 2);
    final second = await repository.setValue(
      SetRecordValueCommand(
        context: _context(
          targetValueMilli: 10000,
          timezoneId: 'Europe/London',
          utcOffsetMinutes: 60,
          writtenAtUtc: updatedAt,
          writeSource: WriteSource.widget,
        ),
        valueMilli: 12000,
      ),
    );

    expect(second.didApply, isTrue);
    expect(
      second.record,
      HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 12000,
        isComplete: true,
        timezoneId: 'Europe/London',
        utcOffsetMinutes: 60,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.widget,
      ),
    );
  });

  test(
    'setValue trigger locks matching scheduled projection in its transaction',
    () async {
      await _insertScheduledProjection(
        database,
        habitId: 'habit-1',
        businessDate: '2026-07-31',
      );
      final generationBefore = await database
          .customSelect(
            'SELECT requested_generation FROM reminder_runtime_state '
            'WHERE singleton_id = 1',
          )
          .map((row) => row.read<int>('requested_generation'))
          .getSingle();
      String? statusObservedInsideTransaction;
      int? generationObservedInsideTransaction;
      final testingRepository = DriftRecordRepository.testing(database, () async {
        statusObservedInsideTransaction = await database
            .customSelect(
              "SELECT status FROM scheduled_notifications WHERE id = 'record-trigger-plan'",
            )
            .map((row) => row.read<String>('status'))
            .getSingle();
        generationObservedInsideTransaction = await database
            .customSelect(
              'SELECT requested_generation FROM reminder_runtime_state '
              'WHERE singleton_id = 1',
            )
            .map((row) => row.read<int>('requested_generation'))
            .getSingle();
      });

      await testingRepository.setValue(
        SetRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          valueMilli: 10000,
        ),
      );

      expect(statusObservedInsideTransaction, 'cancel_pending');
      expect(generationObservedInsideTransaction, generationBefore + 1);
      expect(
        await database
            .customSelect(
              "SELECT status FROM scheduled_notifications WHERE id = 'record-trigger-plan'",
            )
            .map((row) => row.read<String>('status'))
            .getSingle(),
        'cancel_pending',
      );
    },
  );

  test('getByDate returns null or the exact primary-key record', () async {
    final date = BusinessDate.parse('2026-07-31');

    expect(
      await repository.getByDate(habitId: 'habit-1', businessDate: date),
      isNull,
    );

    final written = await repository.setValue(
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
        valueMilli: 4321,
      ),
    );

    expect(
      await repository.getByDate(habitId: 'habit-1', businessDate: date),
      written.record,
    );
  });

  test('getByDate rejects a blank habit id', () async {
    await expectLater(
      repository.getByDate(
        habitId: '   ',
        businessDate: BusinessDate.parse('2026-07-31'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
  });

  test('non-required dates persist values but never complete', () async {
    final values = [12000, 3000, 0];
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      final result = await repository.setValue(
        SetRecordValueCommand(
          context: _context(
            isRequired: false,
            writtenAtUtc: DateTime.utc(2026, 7, 31, 3 + index),
          ),
          valueMilli: value,
        ),
      );

      expect(result.record?.valueMilli, value);
      expect(result.record?.isComplete, isFalse);
    }
  });

  test('all sources and metadata round-trip in date order', () async {
    final cases = [
      (
        date: '2026-08-02',
        source: WriteSource.import,
        timezone: 'America/New_York',
        offset: -240,
      ),
      (
        date: '2026-07-31',
        source: WriteSource.app,
        timezone: 'Asia/Shanghai',
        offset: 480,
      ),
      (
        date: '2026-08-01',
        source: WriteSource.widget,
        timezone: 'Europe/London',
        offset: 60,
      ),
    ];
    for (var index = 0; index < cases.length; index++) {
      final testCase = cases[index];
      await repository.setValue(
        SetRecordValueCommand(
          context: _context(
            businessDate: testCase.date,
            timezoneId: testCase.timezone,
            utcOffsetMinutes: testCase.offset,
            writtenAtUtc: DateTime.utc(2026, 8, 3, index),
            writeSource: testCase.source,
          ),
          valueMilli: index,
        ),
      );
    }

    final records = await repository.listInRange(
      habitId: 'habit-1',
      fromInclusive: BusinessDate.parse('2026-07-31'),
      toInclusive: BusinessDate.parse('2026-08-02'),
    );

    expect(records.map((record) => record.businessDate.toString()), [
      '2026-07-31',
      '2026-08-01',
      '2026-08-02',
    ]);
    expect(records.map((record) => record.writeSource), [
      WriteSource.app,
      WriteSource.widget,
      WriteSource.import,
    ]);
    expect(records.map((record) => record.utcOffsetMinutes), [480, 60, -240]);
  });

  test('listInRange rejects an inverted range', () async {
    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-02'),
        toInclusive: BusinessDate.parse('2026-08-01'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
  });

  test('delete removes by primary key and missing delete is a no-op', () async {
    await repository.setValue(
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
        valueMilli: 1000,
      ),
    );

    final command = DeleteRecordCommand(
      habitId: 'habit-1',
      businessDate: BusinessDate.parse('2026-07-31'),
    );
    await repository.delete(command);
    await repository.delete(command);

    expect(
      await repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-07-31'),
        toInclusive: BusinessDate.parse('2026-07-31'),
      ),
      isEmpty,
    );
  });

  test('setValue rejects invalid commands as validation failures', () async {
    final invalidCommands = [
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31)),
        valueMilli: -1,
      ),
      SetRecordValueCommand(
        context: _context(
          habitId: '   ',
          writtenAtUtc: DateTime.utc(2026, 7, 31),
        ),
        valueMilli: 0,
      ),
      SetRecordValueCommand(
        context: _context(
          targetValueMilli: 0,
          writtenAtUtc: DateTime.utc(2026, 7, 31),
        ),
        valueMilli: 0,
      ),
      SetRecordValueCommand(
        context: _context(
          timezoneId: ' ',
          writtenAtUtc: DateTime.utc(2026, 7, 31),
        ),
        valueMilli: 0,
      ),
      SetRecordValueCommand(
        context: _context(
          utcOffsetMinutes: 841,
          writtenAtUtc: DateTime.utc(2026, 7, 31),
        ),
        valueMilli: 0,
      ),
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime(2026, 7, 31)),
        valueMilli: 0,
      ),
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(1969, 12, 31)),
        valueMilli: 0,
      ),
    ];

    for (final command in invalidCommands) {
      await expectLater(
        repository.setValue(command),
        throwsA(isA<TransactionValidationFailure>()),
      );
    }
  });

  test('invalid persisted record is reported as a storage failure', () async {
    await repository.setValue(
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31)),
        valueMilli: 1000,
      ),
    );
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habit_records SET write_source = 'bad'",
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-07-31'),
        toInclusive: BusinessDate.parse('2026-07-31'),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });

  test('SQLite failures are reported as storage failures', () async {
    await database.customStatement('DROP TABLE habit_records');

    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-07-31'),
        toInclusive: BusinessDate.parse('2026-07-31'),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });

  test('increment applies each operation ID exactly once', () async {
    final firstCommand = IncrementRecordValueCommand(
      context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
      operationId: 'increment-1',
      incrementMilli: 1000,
    );

    final first = await repository.incrementValue(firstCommand);
    final replay = await repository.incrementValue(firstCommand);
    final second = await repository.incrementValue(
      IncrementRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 2)),
        operationId: 'increment-2',
        incrementMilli: 1000,
      ),
    );

    expect(first.didApply, isTrue);
    expect(first.record?.valueMilli, 1000);
    expect(replay.didApply, isFalse);
    expect(replay.record?.valueMilli, 1000);
    expect(second.didApply, isTrue);
    expect(second.record?.valueMilli, 2000);
    expect(await _operationCount(database), 2);
  });

  test('toggle uses the fixed boolean value and is idempotent', () async {
    final command = ToggleRecordValueCommand(
      context: _context(
        targetValueMilli: booleanCompletionValueMilli,
        writtenAtUtc: DateTime.utc(2026, 7, 31, 1),
      ),
      operationId: 'toggle-1',
    );

    final first = await repository.toggleValue(command);
    final replay = await repository.toggleValue(command);
    final second = await repository.toggleValue(
      ToggleRecordValueCommand(
        context: _context(
          targetValueMilli: booleanCompletionValueMilli,
          writtenAtUtc: DateTime.utc(2026, 7, 31, 2),
        ),
        operationId: 'toggle-2',
      ),
    );

    expect(first.record?.valueMilli, booleanCompletionValueMilli);
    expect(first.record?.isComplete, isTrue);
    expect(replay.didApply, isFalse);
    expect(replay.record?.valueMilli, booleanCompletionValueMilli);
    expect(second.record?.valueMilli, 0);
    expect(second.record?.isComplete, isFalse);
  });

  test('replay after deletion returns null without recreating', () async {
    final operation = IncrementRecordValueCommand(
      context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
      operationId: 'increment-delete',
      incrementMilli: 1000,
    );
    await repository.incrementValue(operation);
    await repository.delete(
      DeleteRecordCommand(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
      ),
    );

    final replay = await repository.incrementValue(operation);

    expect(replay.didApply, isFalse);
    expect(replay.record, isNull);
    expect(await _operationCount(database), 1);
  });

  test('operation ID payload mismatch conflicts', () async {
    await DriftHabitRepository(
      database,
    ).create(CreateHabitCommand(habit: _habit(id: 'habit-2')));
    await repository.incrementValue(
      IncrementRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
        operationId: 'shared-operation',
        incrementMilli: 1000,
      ),
    );

    final conflictingCalls = <Future<RecordWriteResult> Function()>[
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(
            habitId: 'habit-2',
            writtenAtUtc: DateTime.utc(2026, 7, 31, 1),
          ),
          operationId: 'shared-operation',
          incrementMilli: 1000,
        ),
      ),
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(
            businessDate: '2026-08-01',
            writtenAtUtc: DateTime.utc(2026, 7, 31, 1),
          ),
          operationId: 'shared-operation',
          incrementMilli: 1000,
        ),
      ),
      () => repository.toggleValue(
        ToggleRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          operationId: 'shared-operation',
        ),
      ),
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          operationId: 'shared-operation',
          incrementMilli: 2000,
        ),
      ),
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(
            writtenAtUtc: DateTime.utc(2026, 7, 31, 1),
            writeSource: WriteSource.widget,
          ),
          operationId: 'shared-operation',
          incrementMilli: 1000,
        ),
      ),
    ];

    for (final call in conflictingCalls) {
      await expectLater(
        Future<RecordWriteResult>.sync(call),
        throwsA(isA<TransactionConflictFailure>()),
      );
      final records = await repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-07-31'),
        toInclusive: BusinessDate.parse('2026-07-31'),
      );
      expect(records.single.valueMilli, 1000);
    }
  });

  test('operation commands reject invalid metadata before SQLite', () async {
    final invalidCalls = <Future<RecordWriteResult> Function()>[
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31)),
          operationId: ' ',
          incrementMilli: 1000,
        ),
      ),
      () => repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31)),
          operationId: 'increment-zero',
          incrementMilli: 0,
        ),
      ),
      () => repository.toggleValue(
        ToggleRecordValueCommand(
          context: _context(
            writtenAtUtc: DateTime.utc(2026, 7, 31),
            writeSource: WriteSource.import,
          ),
          operationId: 'toggle-import',
        ),
      ),
    ];

    for (final call in invalidCalls) {
      await expectLater(
        Future<RecordWriteResult>.sync(call),
        throwsA(isA<TransactionValidationFailure>()),
      );
    }
    expect(await _operationCount(database), 0);
  });

  test('record failure rolls back the operation receipt', () async {
    await repository.setValue(
      SetRecordValueCommand(
        context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 2)),
        valueMilli: 1000,
      ),
    );

    await expectLater(
      repository.incrementValue(
        IncrementRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          operationId: 'must-roll-back',
          incrementMilli: 1000,
        ),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );

    expect(await _operationCount(database), 0);
    final records = await repository.listInRange(
      habitId: 'habit-1',
      fromInclusive: BusinessDate.parse('2026-07-31'),
      toInclusive: BusinessDate.parse('2026-07-31'),
    );
    expect(records.single.valueMilli, 1000);
  });

  test('foreign-key failures are storage failures, not conflicts', () async {
    await expectLater(
      repository.setValue(
        SetRecordValueCommand(
          context: _context(
            habitId: 'missing-habit',
            writtenAtUtc: DateTime.utc(2026, 7, 31),
          ),
          valueMilli: 1000,
        ),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });

  test('setValue holds its write transaction through result read', () async {
    final previousWarningSetting =
        driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'dailygram-set-value-transaction-',
    );
    final databaseFile = File('${temporaryDirectory.path}/records.sqlite');
    late CommonDatabase writerSqlite;
    late CommonDatabase externalSqlite;
    final writerDatabase = AppDatabase(
      NativeDatabase(
        databaseFile,
        setup: (sqlite) {
          configureNativeDatabase(sqlite);
          writerSqlite = sqlite;
        },
      ),
    );
    final externalDatabase = AppDatabase(
      NativeDatabase(
        databaseFile,
        setup: (sqlite) {
          configureNativeDatabase(sqlite);
          externalSqlite = sqlite;
        },
      ),
    );
    var externalDeleteWasBlocked = false;
    var writerWasInTransaction = false;
    try {
      await DriftHabitRepository(
        writerDatabase,
      ).create(CreateHabitCommand(habit: _habit()));
      await externalDatabase.customSelect('SELECT 1').getSingle();
      externalSqlite.execute('PRAGMA busy_timeout = 1');
      final writerRepository = DriftRecordRepository.testing(
        writerDatabase,
        () {
          writerWasInTransaction = !writerSqlite.autocommit;
          try {
            externalSqlite.execute('''
              DELETE FROM habit_records
              WHERE habit_id = 'habit-1' AND business_date = '2026-07-31'
            ''');
          } on SqliteException catch (error) {
            expect(error.resultCode, SqlError.SQLITE_BUSY);
            externalDeleteWasBlocked = true;
          }
        },
      );

      final result = await writerRepository.setValue(
        SetRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          valueMilli: 7000,
        ),
      );

      expect(writerWasInTransaction, isTrue);
      expect(externalDeleteWasBlocked, isTrue);
      expect(result.didApply, isTrue);
      expect(result.record?.valueMilli, 7000);
      externalSqlite.execute('''
        DELETE FROM habit_records
        WHERE habit_id = 'habit-1' AND business_date = '2026-07-31'
      ''');
      expect(
        await writerRepository.listInRange(
          habitId: 'habit-1',
          fromInclusive: BusinessDate.parse('2026-07-31'),
          toInclusive: BusinessDate.parse('2026-07-31'),
        ),
        isEmpty,
      );
    } finally {
      await writerDatabase.close();
      await externalDatabase.close();
      if (temporaryDirectory.existsSync()) {
        await temporaryDirectory.delete(recursive: true);
      }
      driftRuntimeOptions.dontWarnAboutMultipleDatabases =
          previousWarningSetting;
    }
  });

  test('setValue maps a missing result row to storage', () async {
    final oldWrittenAt = DateTime.utc(2026, 7, 31, 1);
    final oldRecord = HabitRecord(
      habitId: 'habit-1',
      businessDate: BusinessDate.parse('2026-07-31'),
      valueMilli: 3000,
      isComplete: false,
      timezoneId: 'Asia/Tokyo',
      utcOffsetMinutes: 540,
      createdAtUtc: oldWrittenAt,
      updatedAtUtc: oldWrittenAt,
      writeSource: WriteSource.import,
    );
    await repository.setValue(
      SetRecordValueCommand(
        context: _context(
          timezoneId: oldRecord.timezoneId,
          utcOffsetMinutes: oldRecord.utcOffsetMinutes,
          writtenAtUtc: oldWrittenAt,
          writeSource: oldRecord.writeSource,
        ),
        valueMilli: oldRecord.valueMilli,
      ),
    );
    final repositoryWithDeleteInterlock = DriftRecordRepository.testing(
      database,
      () => database.customStatement('''
        DELETE FROM habit_records
        WHERE habit_id = 'habit-1' AND business_date = '2026-07-31'
      '''),
    );

    await expectLater(
      repositoryWithDeleteInterlock.setValue(
        SetRecordValueCommand(
          context: _context(
            timezoneId: 'America/Los_Angeles',
            utcOffsetMinutes: -420,
            writtenAtUtc: DateTime.utc(2026, 7, 31, 2),
            writeSource: WriteSource.widget,
          ),
          valueMilli: 7000,
        ),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
    final records = await repository.listInRange(
      habitId: 'habit-1',
      fromInclusive: BusinessDate.parse('2026-07-31'),
      toInclusive: BusinessDate.parse('2026-07-31'),
    );
    expect(records, [oldRecord]);
  });

  test('two WAL connections do not lose concurrent increments', () async {
    final previousWarningSetting =
        driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'dailygram-record-repository-',
    );
    final databaseFile = File('${temporaryDirectory.path}/records.sqlite');
    final firstDatabase = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    final secondDatabase = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    try {
      await DriftHabitRepository(
        firstDatabase,
      ).create(CreateHabitCommand(habit: _habit()));
      final firstRepository = DriftRecordRepository(firstDatabase);
      final secondRepository = DriftRecordRepository(secondDatabase);

      final results = await Future.wait([
        firstRepository.incrementValue(
          IncrementRecordValueCommand(
            context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
            operationId: 'connection-a',
            incrementMilli: 1000,
          ),
        ),
        secondRepository.incrementValue(
          IncrementRecordValueCommand(
            context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
            operationId: 'connection-b',
            incrementMilli: 1000,
          ),
        ),
      ]);

      final records = await firstRepository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-07-31'),
        toInclusive: BusinessDate.parse('2026-07-31'),
      );
      expect(results.every((result) => result.didApply), isTrue);
      expect(records.single.valueMilli, 2000);
      expect(await _operationCount(firstDatabase), 2);
    } finally {
      await firstDatabase.close();
      await secondDatabase.close();
      if (temporaryDirectory.existsSync()) {
        await temporaryDirectory.delete(recursive: true);
      }
      driftRuntimeOptions.dontWarnAboutMultipleDatabases =
          previousWarningSetting;
    }
  });

  test(
    'two WAL connections apply the same increment operation exactly once',
    () async {
      await _withWalRecordRepositories((database, first, second) async {
        final command = IncrementRecordValueCommand(
          context: _context(writtenAtUtc: DateTime.utc(2026, 7, 31, 1)),
          operationId: 'shared-increment-operation',
          incrementMilli: 1000,
        );

        final results = await Future.wait([
          first.incrementValue(command),
          second.incrementValue(command),
        ]);

        expect(results.where((result) => result.didApply), hasLength(1));
        expect(results.where((result) => !result.didApply), hasLength(1));
        final records = await first.listInRange(
          habitId: 'habit-1',
          fromInclusive: BusinessDate.parse('2026-07-31'),
          toInclusive: BusinessDate.parse('2026-07-31'),
        );
        expect(records.single.valueMilli, 1000);
        expect(await _operationCount(database), 1);
      });
    },
  );

  test(
    'two WAL connections apply the same toggle operation exactly once',
    () async {
      await _withWalRecordRepositories((database, first, second) async {
        final command = ToggleRecordValueCommand(
          context: _context(
            targetValueMilli: booleanCompletionValueMilli,
            writtenAtUtc: DateTime.utc(2026, 7, 31, 1),
          ),
          operationId: 'shared-toggle-operation',
        );

        final results = await Future.wait([
          first.toggleValue(command),
          second.toggleValue(command),
        ]);

        expect(results.where((result) => result.didApply), hasLength(1));
        expect(results.where((result) => !result.didApply), hasLength(1));
        final records = await first.listInRange(
          habitId: 'habit-1',
          fromInclusive: BusinessDate.parse('2026-07-31'),
          toInclusive: BusinessDate.parse('2026-07-31'),
        );
        expect(records.single.valueMilli, booleanCompletionValueMilli);
        expect(await _operationCount(database), 1);
      });
    },
  );
}

Future<void> _withWalRecordRepositories(
  Future<void> Function(
    AppDatabase database,
    DriftRecordRepository first,
    DriftRecordRepository second,
  )
  body,
) async {
  final previousWarningSetting =
      driftRuntimeOptions.dontWarnAboutMultipleDatabases;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final temporaryDirectory = await Directory.systemTemp.createTemp(
    'dailygram-record-idempotency-',
  );
  final databaseFile = File('${temporaryDirectory.path}/records.sqlite');
  final firstDatabase = AppDatabase(
    NativeDatabase(databaseFile, setup: configureNativeDatabase),
  );
  final secondDatabase = AppDatabase(
    NativeDatabase(databaseFile, setup: configureNativeDatabase),
  );
  try {
    await DriftHabitRepository(
      firstDatabase,
    ).create(CreateHabitCommand(habit: _habit()));
    await body(
      firstDatabase,
      DriftRecordRepository(firstDatabase),
      DriftRecordRepository(secondDatabase),
    );
  } finally {
    await firstDatabase.close();
    await secondDatabase.close();
    if (temporaryDirectory.existsSync()) {
      await temporaryDirectory.delete(recursive: true);
    }
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = previousWarningSetting;
  }
}

Future<int> _operationCount(AppDatabase database) {
  return database
      .customSelect('SELECT count(*) AS count FROM habit_record_operations')
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<void> _insertScheduledProjection(
  AppDatabase database, {
  required String habitId,
  required String businessDate,
}) {
  return database.customStatement(
    '''
      INSERT INTO scheduled_notifications
        (id, owner_type, owner_id, source_time_id, business_date,
         fire_at_utc, expires_at_utc, kind, sequence, status,
         schedule_revision, terminal_reason, scheduled_mode,
         payload_version, payload, updated_at_utc)
      VALUES ('record-trigger-plan', 'habit', ?, 'time-1', ?,
              ?, ?, 'primary', 0, 'scheduled', 1, NULL, 'ordinary',
              1, '{}', 1)
    ''',
    [
      habitId,
      businessDate,
      DateTime.utc(2035, 1, 1).millisecondsSinceEpoch,
      DateTime.utc(2035, 1, 1, 1).millisecondsSinceEpoch,
    ],
  );
}

RecordWriteContext _context({
  String habitId = 'habit-1',
  String businessDate = '2026-07-31',
  int targetValueMilli = 10000,
  bool isRequired = true,
  String timezoneId = 'Asia/Shanghai',
  int utcOffsetMinutes = 480,
  required DateTime writtenAtUtc,
  WriteSource writeSource = WriteSource.app,
}) {
  return RecordWriteContext(
    habitId: habitId,
    businessDate: BusinessDate.parse(businessDate),
    targetValueMilli: targetValueMilli,
    isRequired: isRequired,
    timezoneId: timezoneId,
    utcOffsetMinutes: utcOffsetMinutes,
    writtenAtUtc: writtenAtUtc,
    writeSource: writeSource,
  );
}

Habit _habit({String id = 'habit-1'}) {
  return Habit(
    id: id,
    name: 'Read',
    recordType: RecordType.count,
    unit: 'page',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'sage',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: BusinessDate.parse('2026-07-28'),
    createdAtUtc: DateTime.utc(2026, 7, 31),
    updatedAtUtc: DateTime.utc(2026, 7, 31),
  );
}
