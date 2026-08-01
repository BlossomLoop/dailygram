import 'package:dailygram/core/database/app_database.dart' show AppDatabase;
import 'package:dailygram/core/errors/transaction_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftHabitRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftHabitRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('create stores a habit that getById returns', () async {
    final habit = _habit();

    await repository.create(CreateHabitCommand(habit: habit));

    expect(await repository.getById(habit.id), habit);
  });

  test('list sorts by sortOrder and then id for equal positions', () async {
    for (final habit in [
      _habit(id: 'habit-c', sortOrder: 1),
      _habit(id: 'habit-b', sortOrder: 0),
      _habit(id: 'habit-a', sortOrder: 0),
    ]) {
      await repository.create(CreateHabitCommand(habit: habit));
    }

    final firstRead = await repository.list();
    final secondRead = await repository.list();

    expect(firstRead.map((habit) => habit.id), [
      'habit-a',
      'habit-b',
      'habit-c',
    ]);
    expect(secondRead, firstRead);
  });

  test('update replaces the stored habit fields', () async {
    final original = _habit();
    await repository.create(CreateHabitCommand(habit: original));
    final updated = _habit(
      name: 'Read books',
      sortOrder: 3,
      updatedAtUtc: DateTime.utc(2026, 8, 1),
    );

    await repository.update(UpdateHabitCommand(habit: updated));

    expect(await repository.getById(original.id), updated);
  });

  test('archive applies archived status and command timestamp', () async {
    final original = _habit(status: HabitStatus.paused);
    final archivedAt = DateTime.utc(2026, 8, 2, 3);
    await repository.create(CreateHabitCommand(habit: original));

    await repository.archive(
      ArchiveHabitCommand(habitId: original.id, updatedAtUtc: archivedAt),
    );

    final archived = await repository.getById(original.id);
    expect(archived?.status, HabitStatus.archived);
    expect(archived?.updatedAtUtc, archivedAt);
  });

  test('delete removes the habit and lets SQLite cascade child rows', () async {
    final habit = _habit();
    await repository.create(CreateHabitCommand(habit: habit));
    await database.customStatement('''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES ('schedule-1', 'habit-1', 'weekdays', 1, 1, 10000,
              '2026-07-28', NULL, 1)
    ''');

    await repository.delete(DeleteHabitCommand(habitId: habit.id));

    expect(await repository.getById(habit.id), isNull);
    final childCount = await database
        .customSelect('SELECT count(*) AS count FROM habit_schedule_versions')
        .map((row) => row.read<int>('count'))
        .getSingle();
    expect(childCount, 0);
  });

  test('duplicate id is reported as a conflict', () async {
    final habit = _habit();
    await repository.create(CreateHabitCommand(habit: habit));

    await expectLater(
      repository.create(CreateHabitCommand(habit: habit)),
      throwsA(isA<TransactionConflictFailure>()),
    );
  });

  test('getById returns null when the habit is missing', () async {
    expect(await repository.getById('missing'), isNull);
  });

  test(
    'missing update, archive, and delete are reported as not found',
    () async {
      await expectLater(
        repository.update(UpdateHabitCommand(habit: _habit(id: 'missing'))),
        throwsA(isA<TransactionNotFoundFailure>()),
      );
      await expectLater(
        repository.archive(
          ArchiveHabitCommand(
            habitId: 'missing',
            updatedAtUtc: DateTime.utc(2026, 8, 1),
          ),
        ),
        throwsA(isA<TransactionNotFoundFailure>()),
      );
      await expectLater(
        repository.delete(const DeleteHabitCommand(habitId: 'missing')),
        throwsA(isA<TransactionNotFoundFailure>()),
      );
    },
  );

  test('invalid database encoding is closed as a storage failure', () async {
    final habit = _habit();
    await repository.create(CreateHabitCommand(habit: habit));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habits SET record_type = 'invalid' WHERE id = 'habit-1'",
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.getById(habit.id),
      throwsA(
        isA<TransactionStorageFailure>().having(
          (failure) => failure.cause,
          'cause',
          isA<FormatException>(),
        ),
      ),
    );
  });

  test('invalid mapped domain value is closed as a storage failure', () async {
    final habit = _habit();
    await repository.create(CreateHabitCommand(habit: habit));
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      'UPDATE habits SET sort_order = -1 WHERE id = \'habit-1\'',
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.getById(habit.id),
      throwsA(
        isA<TransactionStorageFailure>().having(
          (failure) => failure.cause,
          'cause',
          isA<ArgumentError>(),
        ),
      ),
    );
  });

  test('SQLite failures are closed as storage failures', () async {
    await database.customStatement('DROP TABLE habits');

    await expectLater(
      repository.list(),
      throwsA(isA<TransactionStorageFailure>()),
    );
  });
}

Habit _habit({
  String id = 'habit-1',
  String name = 'Read',
  int sortOrder = 0,
  HabitStatus status = HabitStatus.active,
  DateTime? updatedAtUtc,
}) {
  return Habit(
    id: id,
    name: name,
    recordType: RecordType.count,
    unit: 'page',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'sage',
    sortOrder: sortOrder,
    status: status,
    startsOn: BusinessDate.parse('2026-07-28'),
    createdAtUtc: DateTime.utc(2026, 7, 31, 1),
    updatedAtUtc: updatedAtUtc ?? DateTime.utc(2026, 7, 31, 2),
  );
}
