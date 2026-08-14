import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftPauseRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    await DriftHabitRepository(
      database,
    ).create(CreateHabitCommand(habit: _habit()));
    repository = DriftPauseRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('findOnDate includes both boundaries of a closed pause', () async {
    final pause = _pause(endsOn: BusinessDate.parse('2026-08-03'));
    await repository.create(CreatePauseCommand(pause: pause));

    expect(
      await repository.findOnDate(
        habitId: pause.habitId,
        onDate: pause.startsOn,
      ),
      pause,
    );
    expect(
      await repository.findOnDate(
        habitId: pause.habitId,
        onDate: pause.endsOn!,
      ),
      pause,
    );
  });

  test(
    'findOnDate matches an open pause and returns null outside it',
    () async {
      final pause = _pause(startsOn: BusinessDate.parse('2026-08-02'));
      await repository.create(CreatePauseCommand(pause: pause));

      expect(
        await repository.findOnDate(
          habitId: pause.habitId,
          onDate: BusinessDate.parse('2026-08-20'),
        ),
        pause,
      );
      expect(
        await repository.findOnDate(
          habitId: pause.habitId,
          onDate: BusinessDate.parse('2026-08-01'),
        ),
        isNull,
      );
      expect(
        await repository.findOnDate(
          habitId: 'missing-habit',
          onDate: pause.startsOn,
        ),
        isNull,
      );
    },
  );

  test('create rejects every overlapping inclusive interval shape', () async {
    final cases = <({String name, String startsOn, String? endsOn})>[
      (name: 'same', startsOn: '2026-08-10', endsOn: '2026-08-20'),
      (name: 'partial-left', startsOn: '2026-08-05', endsOn: '2026-08-15'),
      (name: 'partial-right', startsOn: '2026-08-15', endsOn: '2026-08-25'),
      (name: 'surrounding', startsOn: '2026-08-05', endsOn: '2026-08-25'),
      (name: 'surrounded', startsOn: '2026-08-12', endsOn: '2026-08-18'),
      (name: 'open-candidate', startsOn: '2026-08-05', endsOn: null),
    ];

    for (var index = 0; index < cases.length; index++) {
      final testCase = cases[index];
      final habitId = 'habit-overlap-$index';
      await DriftHabitRepository(
        database,
      ).create(CreateHabitCommand(habit: _habit(id: habitId)));
      await repository.create(
        CreatePauseCommand(
          pause: _pause(
            id: 'existing-$index',
            habitId: habitId,
            startsOn: BusinessDate.parse('2026-08-10'),
            endsOn: BusinessDate.parse('2026-08-20'),
          ),
        ),
      );

      await expectLater(
        repository.create(
          CreatePauseCommand(
            pause: _pause(
              id: 'candidate-$index',
              habitId: habitId,
              startsOn: BusinessDate.parse(testCase.startsOn),
              endsOn: testCase.endsOn == null
                  ? null
                  : BusinessDate.parse(testCase.endsOn!),
            ),
          ),
        ),
        throwsA(isA<TransactionConflictFailure>()),
        reason: testCase.name,
      );
    }
  });

  test('create rejects a pause after an existing open pause', () async {
    await repository.create(
      CreatePauseCommand(
        pause: _pause(startsOn: BusinessDate.parse('2026-08-10')),
      ),
    );

    await expectLater(
      repository.create(
        CreatePauseCommand(
          pause: _pause(
            id: 'pause-2',
            startsOn: BusinessDate.parse('2026-08-20'),
            endsOn: BusinessDate.parse('2026-08-25'),
          ),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test('create allows closed intervals on adjacent calendar days', () async {
    final first = _pause(
      startsOn: BusinessDate.parse('2026-08-01'),
      endsOn: BusinessDate.parse('2026-08-03'),
    );
    final next = _pause(
      id: 'pause-2',
      startsOn: BusinessDate.parse('2026-08-04'),
      endsOn: BusinessDate.parse('2026-08-05'),
    );

    await repository.create(CreatePauseCommand(pause: first));
    await repository.create(CreatePauseCommand(pause: next));

    expect(
      await repository.findOnDate(habitId: next.habitId, onDate: next.startsOn),
      next,
    );
  });

  test('create treats a shared inclusive boundary as overlap', () async {
    await repository.create(
      CreatePauseCommand(
        pause: _pause(endsOn: BusinessDate.parse('2026-08-03')),
      ),
    );

    await expectLater(
      repository.create(
        CreatePauseCommand(
          pause: _pause(
            id: 'pause-2',
            startsOn: BusinessDate.parse('2026-08-03'),
            endsOn: BusinessDate.parse('2026-08-04'),
          ),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test('duplicate pause id is reported as conflict', () async {
    final pause = _pause(endsOn: BusinessDate.parse('2026-08-01'));
    await repository.create(CreatePauseCommand(pause: pause));

    await expectLater(
      repository.create(
        CreatePauseCommand(
          pause: _pause(
            startsOn: BusinessDate.parse('2026-08-03'),
            endsOn: BusinessDate.parse('2026-08-03'),
          ),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test(
    'findOnDate reports multiple matching fixture rows as conflict',
    () async {
      final first = _pause(
        startsOn: BusinessDate.parse('2026-08-01'),
        endsOn: BusinessDate.parse('2026-08-10'),
      );
      await repository.create(CreatePauseCommand(pause: first));
      await _insertRawPause(
        database,
        _pause(
          id: 'pause-overlapping-fixture',
          startsOn: BusinessDate.parse('2026-08-05'),
          endsOn: BusinessDate.parse('2026-08-15'),
        ),
      );

      await expectLater(
        repository.findOnDate(
          habitId: first.habitId,
          onDate: BusinessDate.parse('2026-08-07'),
        ),
        throwsA(isA<TransactionConflictFailure>()),
      );
    },
  );

  test('closeOpen closes and returns the only open pause', () async {
    final pause = _pause(startsOn: BusinessDate.parse('2026-08-01'));
    final endsOn = BusinessDate.parse('2026-08-03');
    await repository.create(CreatePauseCommand(pause: pause));

    final closed = await repository.closeOpen(
      CloseOpenPauseCommand(habitId: pause.habitId, endsOn: endsOn),
    );

    expect(closed, pause.copyWith(endsOn: endsOn));
    expect(await _endsOn(database, pause.id), endsOn.toString());
  });

  test('reopenClosed atomically reopens the exact closed pause', () async {
    final endsOn = BusinessDate.parse('2026-08-03');
    final pause = _pause(endsOn: endsOn);
    await repository.create(CreatePauseCommand(pause: pause));

    final reopened = await repository.reopenClosed(
      ReopenClosedPauseCommand(
        pauseId: pause.id,
        habitId: pause.habitId,
        expectedEndsOn: endsOn,
      ),
    );

    expect(reopened, pause.copyWith(endsOn: null));
    expect(await repository.getOpen(habitId: pause.habitId), reopened);
  });

  test('reopenClosed rejects a stale expected end without mutation', () async {
    final endsOn = BusinessDate.parse('2026-08-03');
    final pause = _pause(endsOn: endsOn);
    await repository.create(CreatePauseCommand(pause: pause));

    await expectLater(
      repository.reopenClosed(
        ReopenClosedPauseCommand(
          pauseId: pause.id,
          habitId: pause.habitId,
          expectedEndsOn: endsOn.addDays(-1),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );

    expect(await _endsOn(database, pause.id), endsOn.toString());
  });

  test('closeOpen reports no open pause as not found', () async {
    await expectLater(
      repository.closeOpen(
        CloseOpenPauseCommand(
          habitId: 'habit-1',
          endsOn: BusinessDate.parse('2026-08-03'),
        ),
      ),
      throwsA(isA<TransactionNotFoundFailure>()),
    );
  });

  test('closeOpen reports multiple open fixture rows as conflict', () async {
    final first = _pause(startsOn: BusinessDate.parse('2026-08-01'));
    await repository.create(CreatePauseCommand(pause: first));
    await _insertRawPause(
      database,
      _pause(
        id: 'pause-open-fixture',
        startsOn: BusinessDate.parse('2026-08-02'),
      ),
    );

    await expectLater(
      repository.closeOpen(
        CloseOpenPauseCommand(
          habitId: first.habitId,
          endsOn: BusinessDate.parse('2026-08-03'),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
    expect(await _endsOn(database, first.id), isNull);
  });

  test('closeOpen rejects an end before startsOn as validation', () async {
    final pause = _pause(startsOn: BusinessDate.parse('2026-08-10'));
    await repository.create(CreatePauseCommand(pause: pause));

    await expectLater(
      repository.closeOpen(
        CloseOpenPauseCommand(
          habitId: pause.habitId,
          endsOn: BusinessDate.parse('2026-08-09'),
        ),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
    expect(await _endsOn(database, pause.id), isNull);
  });

  test('closeOpen rejects overlap created by a damaged fixture', () async {
    final open = _pause(startsOn: BusinessDate.parse('2026-08-01'));
    await repository.create(CreatePauseCommand(pause: open));
    await _insertRawPause(
      database,
      _pause(
        id: 'pause-future-fixture',
        startsOn: BusinessDate.parse('2026-08-05'),
        endsOn: BusinessDate.parse('2026-08-06'),
      ),
    );

    await expectLater(
      repository.closeOpen(
        CloseOpenPauseCommand(
          habitId: open.habitId,
          endsOn: BusinessDate.parse('2026-08-05'),
        ),
      ),
      throwsA(isA<TransactionConflictFailure>()),
    );
    expect(await _endsOn(database, open.id), isNull);
  });

  test(
    'closeOpen preserves an outer transaction failure and rolls back',
    () async {
      final pause = _pause(startsOn: BusinessDate.parse('2026-08-01'));
      await repository.create(CreatePauseCommand(pause: pause));

      await expectLater(
        database.transaction(() async {
          await repository.closeOpen(
            CloseOpenPauseCommand(
              habitId: pause.habitId,
              endsOn: BusinessDate.parse('2026-08-03'),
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

      expect(await _endsOn(database, pause.id), isNull);
    },
  );

  test('available days start at the habit start within the week', () async {
    final count = await repository.countAvailableDaysInWeek(
      habitId: 'habit-1',
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      habitStartsOn: BusinessDate.parse('2026-08-05'),
    );

    expect(count, 5);
  });

  test('available days exclude both ends of a closed pause', () async {
    await repository.create(
      CreatePauseCommand(
        pause: _pause(
          startsOn: BusinessDate.parse('2026-08-05'),
          endsOn: BusinessDate.parse('2026-08-07'),
        ),
      ),
    );

    final count = await repository.countAvailableDaysInWeek(
      habitId: 'habit-1',
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      habitStartsOn: BusinessDate.parse('2026-07-28'),
    );

    expect(count, 4);
  });

  test('available days clip a pause that crosses the week boundary', () async {
    await repository.create(
      CreatePauseCommand(
        pause: _pause(
          startsOn: BusinessDate.parse('2026-07-31'),
          endsOn: BusinessDate.parse('2026-08-04'),
        ),
      ),
    );

    final count = await repository.countAvailableDaysInWeek(
      habitId: 'habit-1',
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      habitStartsOn: BusinessDate.parse('2026-07-28'),
    );

    expect(count, 5);
  });

  test('available days exclude an open pause through Sunday', () async {
    await repository.create(
      CreatePauseCommand(
        pause: _pause(startsOn: BusinessDate.parse('2026-08-06')),
      ),
    );

    final count = await repository.countAvailableDaysInWeek(
      habitId: 'habit-1',
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      habitStartsOn: BusinessDate.parse('2026-07-28'),
    );

    expect(count, 3);
  });

  test('available days are zero before the habit starts', () async {
    final count = await repository.countAvailableDaysInWeek(
      habitId: 'habit-1',
      weekStartsOn: BusinessDate.parse('2026-08-03'),
      habitStartsOn: BusinessDate.parse('2026-08-10'),
    );

    expect(count, 0);
  });

  test('available days require a Monday and a non-empty habit id', () async {
    await expectLater(
      repository.countAvailableDaysInWeek(
        habitId: 'habit-1',
        weekStartsOn: BusinessDate.parse('2026-08-04'),
        habitStartsOn: BusinessDate.parse('2026-07-28'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
    await expectLater(
      repository.countAvailableDaysInWeek(
        habitId: '   ',
        weekStartsOn: BusinessDate.parse('2026-08-03'),
        habitStartsOn: BusinessDate.parse('2026-07-28'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
  });

  test(
    'listInRange returns every intersecting pause in stable order',
    () async {
      final pauses = [
        _pause(
          id: 'before',
          startsOn: BusinessDate.parse('2026-07-20'),
          endsOn: BusinessDate.parse('2026-07-30'),
        ),
        _pause(
          id: 'touches-from',
          startsOn: BusinessDate.parse('2026-07-31'),
          endsOn: BusinessDate.parse('2026-08-01'),
        ),
        _pause(
          id: 'inside',
          startsOn: BusinessDate.parse('2026-08-03'),
          endsOn: BusinessDate.parse('2026-08-04'),
        ),
        _pause(id: 'open', startsOn: BusinessDate.parse('2026-08-07')),
        _pause(
          id: 'after',
          startsOn: BusinessDate.parse('2026-08-10'),
          endsOn: BusinessDate.parse('2026-08-11'),
        ),
      ];
      for (final pause in pauses.where((pause) => pause.id != 'after')) {
        await repository.create(CreatePauseCommand(pause: pause));
      }
      await _insertRawPause(
        database,
        pauses.singleWhere((pause) => pause.id == 'after'),
      );

      final result = await repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-01'),
        toInclusive: BusinessDate.parse('2026-08-07'),
      );

      expect(result.map((pause) => pause.id), [
        'touches-from',
        'inside',
        'open',
      ]);
    },
  );

  test('listInRange sorts equal startsOn by id', () async {
    final laterId = _pause(
      id: 'pause-b',
      startsOn: BusinessDate.parse('2026-08-03'),
      endsOn: BusinessDate.parse('2026-08-03'),
    );
    final earlierId = _pause(
      id: 'pause-a',
      startsOn: BusinessDate.parse('2026-08-03'),
      endsOn: BusinessDate.parse('2026-08-03'),
    );
    await _insertRawPause(database, laterId);
    await _insertRawPause(database, earlierId);

    final result = await repository.listInRange(
      habitId: 'habit-1',
      fromInclusive: BusinessDate.parse('2026-08-03'),
      toInclusive: BusinessDate.parse('2026-08-03'),
    );

    expect(result.map((pause) => pause.id), ['pause-a', 'pause-b']);
  });

  test('listInRange rejects an inverted range as validation', () async {
    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-08'),
        toInclusive: BusinessDate.parse('2026-08-01'),
      ),
      throwsA(isA<TransactionValidationFailure>()),
    );
  });

  test('invalid persisted date is closed as storage failure', () async {
    final pause = _pause(endsOn: BusinessDate.parse('2026-08-03'));
    await repository.create(CreatePauseCommand(pause: pause));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await database.customStatement(
        "UPDATE habit_pauses SET ends_on = 'invalid' WHERE id = ?",
        [pause.id],
      );
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    await expectLater(
      repository.listInRange(
        habitId: pause.habitId,
        fromInclusive: BusinessDate.parse('0001-01-01'),
        toInclusive: BusinessDate.parse('9999-12-31'),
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

  test('SQLite failures are closed as storage failures', () async {
    await database.customStatement('DROP TABLE habit_pauses');

    await expectLater(
      repository.listInRange(
        habitId: 'habit-1',
        fromInclusive: BusinessDate.parse('2026-08-01'),
        toInclusive: BusinessDate.parse('2026-08-07'),
      ),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });

  test('pause repository never changes the parent habit status', () async {
    final pause = _pause(startsOn: BusinessDate.parse('2026-08-01'));
    await repository.create(CreatePauseCommand(pause: pause));
    await repository.closeOpen(
      CloseOpenPauseCommand(
        habitId: pause.habitId,
        endsOn: BusinessDate.parse('2026-08-03'),
      ),
    );

    final habit = await DriftHabitRepository(database).getById(pause.habitId);
    expect(habit?.status, HabitStatus.active);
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

HabitPause _pause({
  String id = 'pause-1',
  String habitId = 'habit-1',
  BusinessDate? startsOn,
  BusinessDate? endsOn,
}) {
  return HabitPause(
    id: id,
    habitId: habitId,
    startsOn: startsOn ?? BusinessDate.parse('2026-08-01'),
    endsOn: endsOn,
    createdAtUtc: DateTime.utc(2026, 7, 31, 3),
  );
}

Future<void> _insertRawPause(AppDatabase database, HabitPause pause) {
  return database.customStatement(
    '''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES (?, ?, ?, ?, ?)
    ''',
    [
      pause.id,
      pause.habitId,
      pause.startsOn.toString(),
      pause.endsOn?.toString(),
      pause.createdAtUtc.millisecondsSinceEpoch,
    ],
  );
}

Future<String?> _endsOn(AppDatabase database, String pauseId) {
  return database
      .customSelect(
        'SELECT ends_on FROM habit_pauses WHERE id = ?',
        variables: [Variable<String>(pauseId)],
      )
      .map((row) => row.readNullable<String>('ends_on'))
      .getSingle();
}
