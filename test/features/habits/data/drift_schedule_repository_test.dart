import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        QueryExecutor,
        QueryInterceptor,
        TransactionExecutor,
        Variable,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftScheduleRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    await DriftHabitRepository(
      database,
    ).create(CreateHabitCommand(habit: _habit()));
    repository = DriftScheduleRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('resolveEffective includes the effectiveFrom boundary', () async {
    final schedule = _weekdaysSchedule();
    await repository.create(CreateScheduleCommand(schedule: schedule));

    expect(
      await repository.resolveEffective(
        habitId: schedule.habitId,
        onDate: schedule.effectiveFrom,
      ),
      schedule,
    );
  });

  test('resolveEffective excludes the effectiveUntil boundary', () async {
    final schedule = _weekdaysSchedule(
      effectiveUntil: BusinessDate.parse('2026-08-04'),
    );
    await repository.create(CreateScheduleCommand(schedule: schedule));

    expect(
      await repository.resolveEffective(
        habitId: schedule.habitId,
        onDate: BusinessDate.parse('2026-08-03'),
      ),
      schedule,
    );
    await expectLater(
      repository.resolveEffective(
        habitId: schedule.habitId,
        onDate: schedule.effectiveUntil!,
      ),
      throwsA(isA<TransactionNotFoundFailure>()),
    );
  });

  test(
    'listInRange returns only intersecting versions for the requested habit',
    () async {
      await DriftHabitRepository(
        database,
      ).create(CreateHabitCommand(habit: _habit(id: 'habit-2')));
      final schedules = [
        _weekdaysSchedule(
          id: 'before',
          effectiveFrom: BusinessDate.parse('2026-07-20'),
          effectiveUntil: BusinessDate.parse('2026-08-01'),
        ),
        _weekdaysSchedule(
          id: 'first',
          effectiveFrom: BusinessDate.parse('2026-08-01'),
          effectiveUntil: BusinessDate.parse('2026-08-03'),
        ),
        _weekdaysSchedule(
          id: 'middle',
          effectiveFrom: BusinessDate.parse('2026-08-03'),
          effectiveUntil: BusinessDate.parse('2026-08-07'),
        ),
        _weekdaysSchedule(
          id: 'last',
          effectiveFrom: BusinessDate.parse('2026-08-07'),
          effectiveUntil: BusinessDate.parse('2026-08-10'),
        ),
        _weekdaysSchedule(
          id: 'after',
          effectiveFrom: BusinessDate.parse('2026-08-10'),
        ),
        _weekdaysSchedule(
          id: 'other-habit',
          habitId: 'habit-2',
          effectiveFrom: BusinessDate.parse('2026-08-01'),
        ),
      ];
      for (final schedule in schedules) {
        await repository.create(CreateScheduleCommand(schedule: schedule));
      }

      expect(
        await repository.listInRange(
          habitId: 'habit-1',
          fromInclusive: BusinessDate.parse('2026-08-01'),
          toInclusive: BusinessDate.parse('2026-08-07'),
        ),
        [schedules[1], schedules[2], schedules[3]],
      );
    },
  );

  test('listInRange has stable effectiveFrom then id ordering', () async {
    final laterId = _weekdaysSchedule(
      id: 'schedule-b',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
      effectiveUntil: BusinessDate.parse('2026-08-05'),
    );
    final earlierId = _weekdaysSchedule(
      id: 'schedule-a',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
      effectiveUntil: BusinessDate.parse('2026-08-05'),
    );
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await _insertRawSchedule(database, laterId);
      await _insertRawSchedule(database, earlierId);
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    expect(
      await repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-02'),
        toInclusive: BusinessDate.parse('2026-08-03'),
      ),
      [earlierId, laterId],
    );
  });

  test('listInRange rejects blank habits and inverted ranges', () async {
    await expectLater(
      repository.listInRange(
        habitId: '   ',
        fromInclusive: BusinessDate.parse('2026-08-01'),
        toInclusive: BusinessDate.parse('2026-08-02'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-02'),
        toInclusive: BusinessDate.parse('2026-08-01'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
  });

  test('weekdays and weekly quota schedules round-trip unchanged', () async {
    final weekdays = _weekdaysSchedule(
      effectiveUntil: BusinessDate.parse('2026-08-03'),
    );
    final quota = _quotaSchedule();

    await repository.create(CreateScheduleCommand(schedule: weekdays));
    await repository.create(CreateScheduleCommand(schedule: quota));

    expect(
      await repository.resolveEffective(
        habitId: weekdays.habitId,
        onDate: BusinessDate.parse('2026-08-02'),
      ),
      weekdays,
    );
    expect(
      await repository.resolveEffective(
        habitId: quota.habitId,
        onDate: quota.effectiveFrom,
      ),
      quota,
    );
  });

  test('create rejects every overlapping half-open interval shape', () async {
    final cases = <({String name, String from, String? until})>[
      (name: 'same', from: '2026-08-10', until: '2026-08-20'),
      (name: 'partial-left', from: '2026-08-05', until: '2026-08-15'),
      (name: 'partial-right', from: '2026-08-15', until: '2026-08-25'),
      (name: 'surrounding', from: '2026-08-05', until: '2026-08-25'),
      (name: 'surrounded', from: '2026-08-12', until: '2026-08-18'),
      (name: 'open-candidate', from: '2026-08-05', until: null),
    ];

    for (var index = 0; index < cases.length; index++) {
      final testCase = cases[index];
      final habitId = 'habit-overlap-$index';
      await DriftHabitRepository(
        database,
      ).create(CreateHabitCommand(habit: _habit(id: habitId)));
      await repository.create(
        CreateScheduleCommand(
          schedule: _weekdaysSchedule(
            id: 'existing-$index',
            habitId: habitId,
            effectiveFrom: BusinessDate.parse('2026-08-10'),
            effectiveUntil: BusinessDate.parse('2026-08-20'),
          ),
        ),
      );

      await expectLater(
        repository.create(
          CreateScheduleCommand(
            schedule: _weekdaysSchedule(
              id: 'candidate-$index',
              habitId: habitId,
              effectiveFrom: BusinessDate.parse(testCase.from),
              effectiveUntil: testCase.until == null
                  ? null
                  : BusinessDate.parse(testCase.until!),
            ),
          ),
        ),
        throwsA(isA<TransactionConflictFailure>()),
        reason: testCase.name,
      );
    }
  });

  test(
    'two WAL connections cannot both create overlapping schedules',
    () async {
      final previousWarningSetting =
          driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-schedule-create-transaction-',
      );
      final databaseFile = File('${temporaryDirectory.path}/schedules.sqlite');
      AppDatabase? bootstrapDatabase = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      final insertBarrier = _InsertBarrier();
      AppDatabase? firstDatabase;
      AppDatabase? secondDatabase;
      try {
        await DriftHabitRepository(
          bootstrapDatabase,
        ).create(CreateHabitCommand(habit: _habit()));
        await bootstrapDatabase.close();
        bootstrapDatabase = null;

        firstDatabase = AppDatabase(
          NativeDatabase(
            databaseFile,
            setup: configureNativeDatabase,
          ).interceptWith(_ScheduleInsertBarrierInterceptor(insertBarrier)),
        );
        secondDatabase = AppDatabase(
          NativeDatabase(
            databaseFile,
            setup: configureNativeDatabase,
          ).interceptWith(_ScheduleInsertBarrierInterceptor(insertBarrier)),
        );
        final firstRepository = DriftScheduleRepository(firstDatabase);
        final secondRepository = DriftScheduleRepository(secondDatabase);

        final outcomes = await Future.wait([
          _captureFailure(
            firstRepository.create(
              CreateScheduleCommand(
                schedule: _weekdaysSchedule(id: 'connection-a'),
              ),
            ),
          ),
          _captureFailure(
            secondRepository.create(
              CreateScheduleCommand(
                schedule: _weekdaysSchedule(id: 'connection-b'),
              ),
            ),
          ),
        ]);

        expect(outcomes.where((failure) => failure == null), hasLength(1));
        expect(outcomes.whereType<TransactionFailure>(), hasLength(1));
        expect(await _scheduleCountForHabit(firstDatabase, 'habit-1'), 1);
      } finally {
        await bootstrapDatabase?.close();
        await firstDatabase?.close();
        await secondDatabase?.close();
        if (temporaryDirectory.existsSync()) {
          await temporaryDirectory.delete(recursive: true);
        }
        driftRuntimeOptions.dontWarnAboutMultipleDatabases =
            previousWarningSetting;
      }
    },
  );

  test('create rejects overlap with an existing open-ended interval', () async {
    await repository.create(
      CreateScheduleCommand(
        schedule: _weekdaysSchedule(
          effectiveFrom: BusinessDate.parse('2026-08-10'),
        ),
      ),
    );

    await expectLater(
      repository.create(
        CreateScheduleCommand(
          schedule: _weekdaysSchedule(
            id: 'schedule-2',
            effectiveFrom: BusinessDate.parse('2026-08-20'),
            effectiveUntil: BusinessDate.parse('2026-08-25'),
          ),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test('create allows intervals adjacent on either side', () async {
    final middle = _weekdaysSchedule(
      effectiveFrom: BusinessDate.parse('2026-08-10'),
      effectiveUntil: BusinessDate.parse('2026-08-20'),
    );
    final before = _weekdaysSchedule(
      id: 'schedule-before',
      effectiveFrom: BusinessDate.parse('2026-08-05'),
      effectiveUntil: BusinessDate.parse('2026-08-10'),
    );
    final after = _weekdaysSchedule(
      id: 'schedule-after',
      effectiveFrom: BusinessDate.parse('2026-08-20'),
      effectiveUntil: BusinessDate.parse('2026-08-25'),
    );

    for (final schedule in [middle, before, after]) {
      await repository.create(CreateScheduleCommand(schedule: schedule));
    }

    expect(
      await repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-10'),
      ),
      middle,
    );
    expect(
      await repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-20'),
      ),
      after,
    );
  });

  test('resolveEffective reports zero rows as not found', () async {
    await expectLater(
      repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-01'),
      ),
      throwsA(isA<TransactionNotFoundFailure>()),
    );
  });

  test('resolveEffective reports multiple fixture rows as conflict', () async {
    final first = _weekdaysSchedule(
      effectiveFrom: BusinessDate.parse('2026-08-03'),
      effectiveUntil: BusinessDate.parse('2026-08-17'),
    );
    await repository.create(CreateScheduleCommand(schedule: first));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await _insertRawSchedule(
        database,
        _weekdaysSchedule(
          id: 'schedule-overlapping-fixture',
          effectiveFrom: BusinessDate.parse('2026-08-10'),
          effectiveUntil: BusinessDate.parse('2026-08-24'),
        ),
      );
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    await expectLater(
      repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-12'),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test('invalid database kind is closed as storage failure', () async {
    final schedule = _weekdaysSchedule();
    await repository.create(CreateScheduleCommand(schedule: schedule));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habit_schedule_versions SET kind = 'invalid' WHERE id = ?",
      [schedule.id],
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.resolveEffective(
        habitId: schedule.habitId,
        onDate: schedule.effectiveFrom,
      ),
      throwsA(
        isA<TransactionStorageFailure>().having(
          (failure) => failure.cause,
          'cause',
          isA<FormatException>(),
        ),
      ),
    );
  });

  test('invalid mapped domain value is closed as storage failure', () async {
    final schedule = _weekdaysSchedule();
    await repository.create(CreateScheduleCommand(schedule: schedule));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      'UPDATE habit_schedule_versions '
      'SET daily_target_value_milli = 0 WHERE id = ?',
      [schedule.id],
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.resolveEffective(
        habitId: schedule.habitId,
        onDate: schedule.effectiveFrom,
      ),
      throwsA(
        isA<TransactionStorageFailure>().having(
          (failure) => failure.cause,
          'cause',
          isA<ArgumentError>(),
        ),
      ),
    );
  });

  test('replace persists quota on the supplied Monday', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-07-28'),
    );
    final replacement = _quotaSchedule(
      id: 'schedule-replacement',
      effectiveFrom: BusinessDate.parse('2026-08-10'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));

    await repository.replace(
      ReplaceScheduleCommand(
        currentScheduleId: current.id,
        replacement: replacement,
      ),
    );

    expect(await _effectiveUntil(database, current.id), '2026-08-10');
    expect(
      await repository.resolveEffective(
        habitId: current.habitId,
        onDate: BusinessDate.parse('2026-08-09'),
      ),
      current.copyWith(effectiveUntil: replacement.effectiveFrom),
    );
    expect(
      await repository.resolveEffective(
        habitId: replacement.habitId,
        onDate: replacement.effectiveFrom,
      ),
      replacement,
    );
  });

  test(
    'replace swaps an open schedule at the same effective boundary',
    () async {
      final boundary = BusinessDate.parse('2026-08-03');
      final current = _weekdaysSchedule(
        id: 'schedule-current',
        effectiveFrom: boundary,
      );
      final replacement = _quotaSchedule(
        id: 'schedule-replacement',
        effectiveFrom: boundary,
      );
      await repository.create(CreateScheduleCommand(schedule: current));

      await repository.replace(
        ReplaceScheduleCommand(
          currentScheduleId: current.id,
          replacement: replacement,
        ),
      );

      expect(await _scheduleCount(database, current.id), 0);
      expect(await _scheduleCount(database, replacement.id), 1);
      expect(
        await repository.resolveEffective(
          habitId: current.habitId,
          onDate: boundary,
        ),
        replacement,
      );
    },
  );

  test(
    'same-boundary swap restores current when replacement insert fails',
    () async {
      final boundary = BusinessDate.parse('2026-08-03');
      final current = _weekdaysSchedule(
        id: 'schedule-current',
        effectiveFrom: boundary,
      );
      await repository.create(CreateScheduleCommand(schedule: current));
      await DriftHabitRepository(
        database,
      ).create(CreateHabitCommand(habit: _habit(id: 'habit-2')));
      await repository.create(
        CreateScheduleCommand(
          schedule: _weekdaysSchedule(
            id: 'duplicate-id',
            habitId: 'habit-2',
            effectiveFrom: boundary,
          ),
        ),
      );

      await expectLater(
        repository.replace(
          ReplaceScheduleCommand(
            currentScheduleId: current.id,
            replacement: _quotaSchedule(
              id: 'duplicate-id',
              effectiveFrom: boundary,
            ),
          ),
        ),
        throwsA(
          isA<TransactionConflictFailure>().having(
            (failure) => failure.cause,
            'cause',
            isA<SqliteException>(),
          ),
        ),
      );

      expect(await _scheduleCount(database, current.id), 1);
      expect(
        await repository.resolveEffective(
          habitId: current.habitId,
          onDate: boundary,
        ),
        current,
      );
      expect(await _scheduleCount(database, 'duplicate-id'), 1);
    },
  );

  test('replace allows weekdays on an arbitrary day', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
    );
    final replacement = _weekdaysSchedule(
      id: 'schedule-replacement',
      effectiveFrom: BusinessDate.parse('2026-08-12'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));

    await repository.replace(
      ReplaceScheduleCommand(
        currentScheduleId: current.id,
        replacement: replacement,
      ),
    );

    expect(await _effectiveUntil(database, current.id), '2026-08-12');
    expect(
      await repository.resolveEffective(
        habitId: replacement.habitId,
        onDate: BusinessDate.parse('2026-08-12'),
      ),
      replacement,
    );
  });

  test('replace excludes current but rejects other overlaps', () async {
    final cases = <_ReplaceOverlapCase>[
      (
        name: 'same',
        replacementFrom: '2026-08-10',
        replacementUntil: '2026-08-20',
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'partial-left',
        replacementFrom: '2026-08-05',
        replacementUntil: '2026-08-15',
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'partial-right',
        replacementFrom: '2026-08-15',
        replacementUntil: '2026-08-25',
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'surrounding',
        replacementFrom: '2026-08-05',
        replacementUntil: '2026-08-25',
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'surrounded',
        replacementFrom: '2026-08-12',
        replacementUntil: '2026-08-18',
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'open-replacement',
        replacementFrom: '2026-08-05',
        replacementUntil: null,
        obstructionFrom: '2026-08-10',
        obstructionUntil: '2026-08-20',
      ),
      (
        name: 'open-existing',
        replacementFrom: '2026-08-20',
        replacementUntil: '2026-08-25',
        obstructionFrom: '2026-08-10',
        obstructionUntil: null,
      ),
    ];

    for (var index = 0; index < cases.length; index++) {
      final testCase = cases[index];
      final habitId = 'habit-replace-overlap-$index';
      final current = _weekdaysSchedule(
        id: 'current-$index',
        habitId: habitId,
        effectiveFrom: BusinessDate.parse('2026-08-01'),
      );
      await DriftHabitRepository(
        database,
      ).create(CreateHabitCommand(habit: _habit(id: habitId)));
      await repository.create(CreateScheduleCommand(schedule: current));
      await database.customStatement('PRAGMA ignore_check_constraints = ON');
      try {
        await _insertRawSchedule(
          database,
          _weekdaysSchedule(
            id: 'obstruction-$index',
            habitId: habitId,
            effectiveFrom: BusinessDate.parse(testCase.obstructionFrom),
            effectiveUntil: testCase.obstructionUntil == null
                ? null
                : BusinessDate.parse(testCase.obstructionUntil!),
          ),
        );
      } finally {
        await database.customStatement('PRAGMA ignore_check_constraints = OFF');
      }

      await expectLater(
        repository.replace(
          ReplaceScheduleCommand(
            currentScheduleId: current.id,
            replacement: _weekdaysSchedule(
              id: 'replacement-$index',
              habitId: habitId,
              effectiveFrom: BusinessDate.parse(testCase.replacementFrom),
              effectiveUntil: testCase.replacementUntil == null
                  ? null
                  : BusinessDate.parse(testCase.replacementUntil!),
            ),
          ),
        ),
        throwsA(isA<TransactionConflictFailure>()),
        reason: testCase.name,
      );
      expect(await _effectiveUntil(database, current.id), isNull);
    }
  });

  test('replace allows adjacency to another interval', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
    );
    final replacement = _weekdaysSchedule(
      id: 'schedule-replacement',
      effectiveFrom: BusinessDate.parse('2026-08-12'),
      effectiveUntil: BusinessDate.parse('2026-08-20'),
    );
    final next = _weekdaysSchedule(
      id: 'schedule-next',
      effectiveFrom: BusinessDate.parse('2026-08-20'),
      effectiveUntil: BusinessDate.parse('2026-08-25'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await _insertRawSchedule(database, next);
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    await repository.replace(
      ReplaceScheduleCommand(
        currentScheduleId: current.id,
        replacement: replacement,
      ),
    );

    expect(await _effectiveUntil(database, current.id), '2026-08-12');
    expect(
      await repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-20'),
      ),
      next,
    );
  });

  test('replace reports a missing current schedule as not found', () async {
    await expectLater(
      repository.replace(
        ReplaceScheduleCommand(
          currentScheduleId: 'missing',
          replacement: _weekdaysSchedule(id: 'schedule-replacement'),
        ),
      ),
      throwsA(isA<TransactionNotFoundFailure>()),
    );
    expect(await _scheduleCount(database, 'schedule-replacement'), 0);
  });

  test('replace rejects an already closed current schedule', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
      effectiveUntil: BusinessDate.parse('2026-08-10'),
    );
    final following = _weekdaysSchedule(
      id: 'schedule-following',
      effectiveFrom: BusinessDate.parse('2026-08-10'),
      effectiveUntil: BusinessDate.parse('2026-08-20'),
    );
    final replacement = _weekdaysSchedule(
      id: 'schedule-replacement',
      effectiveFrom: BusinessDate.parse('2026-08-20'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));
    await repository.create(CreateScheduleCommand(schedule: following));

    await expectLater(
      repository.replace(
        ReplaceScheduleCommand(
          currentScheduleId: current.id,
          replacement: replacement,
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );

    expect(await _effectiveUntil(database, current.id), '2026-08-10');
    expect(await _scheduleCount(database, replacement.id), 0);
    expect(
      await repository.resolveEffective(
        habitId: following.habitId,
        onDate: BusinessDate.parse('2026-08-15'),
      ),
      following,
    );
  });

  test('replace rolls back the close when insertion conflicts', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));
    await DriftHabitRepository(
      database,
    ).create(CreateHabitCommand(habit: _habit(id: 'habit-2')));
    await repository.create(
      CreateScheduleCommand(
        schedule: _weekdaysSchedule(
          id: 'duplicate-id',
          habitId: 'habit-2',
          effectiveFrom: BusinessDate.parse('2026-08-01'),
        ),
      ),
    );

    await expectLater(
      repository.replace(
        ReplaceScheduleCommand(
          currentScheduleId: current.id,
          replacement: _weekdaysSchedule(
            id: 'duplicate-id',
            effectiveFrom: BusinessDate.parse('2026-08-12'),
          ),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );

    expect(await _effectiveUntil(database, current.id), isNull);
  });

  test('replace participates in an outer transaction rollback', () async {
    final current = _weekdaysSchedule(
      id: 'schedule-current',
      effectiveFrom: BusinessDate.parse('2026-08-01'),
    );
    final replacement = _weekdaysSchedule(
      id: 'schedule-replacement',
      effectiveFrom: BusinessDate.parse('2026-08-12'),
    );
    await repository.create(CreateScheduleCommand(schedule: current));

    await expectLater(
      database.transaction(() async {
        await repository.replace(
          ReplaceScheduleCommand(
            currentScheduleId: current.id,
            replacement: replacement,
          ),
        );
        throw const TransactionFailure.validation(cause: 'forced rollback');
      }),
      throwsA(
        isA<TransactionValidationFailure>().having(
          (failure) => failure.cause,
          'cause',
          'forced rollback',
        ),
      ),
    );

    expect(await _effectiveUntil(database, current.id), isNull);
    expect(await _scheduleCount(database, replacement.id), 0);
  });

  test('SQLite failures are closed as storage failures', () async {
    await database.customStatement('DROP TABLE habit_schedule_versions');

    await expectLater(
      repository.resolveEffective(
        habitId: 'habit-1',
        onDate: BusinessDate.parse('2026-08-01'),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });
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
    createdAtUtc: DateTime.utc(2026, 7, 31, 1),
    updatedAtUtc: DateTime.utc(2026, 7, 31, 2),
  );
}

HabitScheduleVersion _weekdaysSchedule({
  String id = 'schedule-1',
  String habitId = 'habit-1',
  BusinessDate? effectiveFrom,
  BusinessDate? effectiveUntil,
}) {
  return HabitScheduleVersion(
    id: id,
    habitId: habitId,
    kind: ScheduleKind.weekdays,
    weekdaysMask: 0x1f,
    weeklyTargetDays: 5,
    dailyTargetValueMilli: 10000,
    effectiveFrom: effectiveFrom ?? BusinessDate.parse('2026-07-28'),
    effectiveUntil: effectiveUntil,
    createdAtUtc: DateTime.utc(2026, 7, 31, 3),
  );
}

HabitScheduleVersion _quotaSchedule({
  String id = 'schedule-quota',
  String habitId = 'habit-1',
  BusinessDate? effectiveFrom,
  BusinessDate? effectiveUntil,
}) {
  return HabitScheduleVersion(
    id: id,
    habitId: habitId,
    kind: ScheduleKind.weeklyQuota,
    weekdaysMask: 0,
    weeklyTargetDays: 4,
    dailyTargetValueMilli: 12000,
    effectiveFrom: effectiveFrom ?? BusinessDate.parse('2026-08-03'),
    effectiveUntil: effectiveUntil,
    createdAtUtc: DateTime.utc(2026, 7, 31, 4),
  );
}

typedef _ReplaceOverlapCase = ({
  String name,
  String replacementFrom,
  String? replacementUntil,
  String obstructionFrom,
  String? obstructionUntil,
});

Future<void> _insertRawSchedule(
  AppDatabase database,
  HabitScheduleVersion schedule,
) {
  return database.customStatement(
    '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      schedule.id,
      schedule.habitId,
      schedule.kind.databaseCode,
      schedule.weekdaysMask,
      schedule.weeklyTargetDays,
      schedule.dailyTargetValueMilli,
      schedule.effectiveFrom.toString(),
      schedule.effectiveUntil?.toString(),
      schedule.createdAtUtc.millisecondsSinceEpoch,
    ],
  );
}

Future<String?> _effectiveUntil(AppDatabase database, String scheduleId) {
  return database
      .customSelect(
        'SELECT effective_until FROM habit_schedule_versions WHERE id = ?',
        variables: [Variable<String>(scheduleId)],
      )
      .map((row) => row.readNullable<String>('effective_until'))
      .getSingle();
}

Future<int> _scheduleCount(AppDatabase database, String scheduleId) {
  return database
      .customSelect(
        'SELECT count(*) AS count FROM habit_schedule_versions WHERE id = ?',
        variables: [Variable<String>(scheduleId)],
      )
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<int> _scheduleCountForHabit(AppDatabase database, String habitId) {
  return database
      .customSelect(
        'SELECT count(*) AS count FROM habit_schedule_versions '
        'WHERE habit_id = ?',
        variables: [Variable<String>(habitId)],
      )
      .map((row) => row.read<int>('count'))
      .getSingle();
}

Future<Object?> _captureFailure(Future<void> operation) async {
  try {
    await operation;
    return null;
  } on Object catch (error) {
    return error;
  }
}

final class _InsertBarrier {
  final Completer<void> _bothReached = Completer<void>();
  int _arrivals = 0;

  Future<void> wait() {
    _arrivals++;
    if (_arrivals == 2) {
      _bothReached.complete();
    }
    return _bothReached.future;
  }
}

final class _ScheduleInsertBarrierInterceptor extends QueryInterceptor {
  _ScheduleInsertBarrierInterceptor(this._barrier);

  final _InsertBarrier _barrier;
  bool _transactionStarted = false;

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    _transactionStarted = true;
    return super.beginTransaction(parent);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (!_transactionStarted && statement.contains('habit_schedule_versions')) {
      await _barrier.wait();
    }
    return super.runInsert(executor, statement, args);
  }
}
