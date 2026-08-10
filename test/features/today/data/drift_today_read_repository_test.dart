import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/today/data/drift_today_read_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final monday = BusinessDate.parse('2026-08-03');
  final sunday = monday.addDays(6);
  late _SelectCounter counter;
  late AppDatabase database;
  late DriftTodayReadRepository repository;

  setUp(() async {
    counter = _SelectCounter();
    database = AppDatabase(NativeDatabase.memory().interceptWith(counter));
    repository = DriftTodayReadRepository(database);
    await database.customSelect('SELECT 1').get();
    counter.statements.clear();
    counter.transactions = 0;
  });

  tearDown(() => database.close());

  test(
    'empty habits return an empty slice after one business select',
    () async {
      final slice = await repository.loadWeek(
        weekStartsOn: monday,
        weekEndsOn: sunday,
      );

      expect(slice.habits, isEmpty);
      expect(slice.schedules, isEmpty);
      expect(slice.pauses, isEmpty);
      expect(slice.records, isEmpty);
      expect(slice.reminderConfigs, isEmpty);
      expect(_businessSelects(counter.statements), hasLength(1));
    },
  );

  test(
    'loads one bounded week and reminders in six business selects',
    () async {
      await _insertHabit(database, id: 'active');
      await _insertHabit(database, id: 'archived', status: 'archived');
      await _insertSchedule(database, habitId: 'active', monday: monday);
      await _insertRecord(
        database,
        habitId: 'active',
        date: monday,
        valueMilli: 1000,
      );
      await _insertRecord(
        database,
        habitId: 'active',
        date: BusinessDate.parse('2016-08-03'),
        valueMilli: 999000,
      );
      await _insertReminderConfig(database, habitId: 'active');
      await _insertReminderTime(
        database,
        id: 'later',
        habitId: 'active',
        minuteOfDay: 20 * 60,
      );
      await _insertReminderTime(
        database,
        id: 'earlier',
        habitId: 'active',
        minuteOfDay: 8 * 60,
      );
      counter.statements.clear();

      final slice = await repository.loadWeek(
        weekStartsOn: monday,
        weekEndsOn: sunday,
      );

      expect(slice.habits.map((habit) => habit.id), ['active']);
      expect(slice.schedules, hasLength(1));
      expect(slice.pauses, isEmpty);
      expect(slice.records.map((record) => record.businessDate), [monday]);
      expect(slice.reminderConfigs.single.habitId, 'active');
      expect(slice.reminderConfigs.single.enabled, isTrue);
      expect(slice.reminderConfigs.single.minuteOfDays, [8 * 60, 20 * 60]);
      final businessSelects = _businessSelects(counter.statements);
      expect(businessSelects, hasLength(6));
      expect(
        counter.transactions,
        1,
        reason: 'all six reads share one snapshot',
      );
      expect(
        businessSelects.where((sql) => sql.contains('habit_records')).single,
        allOf(
          contains('"business_date" >= ?'),
          contains('"business_date" <= ?'),
        ),
      );
    },
  );

  test('applies habit start and interval overlap boundaries', () async {
    await _insertHabit(database, id: 'current');
    await _insertHabit(database, id: 'future', startsOn: sunday.addDays(1));
    await _insertSchedule(
      database,
      id: 'old-schedule',
      habitId: 'current',
      monday: BusinessDate.parse('2026-07-27'),
      effectiveUntil: monday,
    );
    await _insertSchedule(
      database,
      id: 'current-schedule',
      habitId: 'current',
      monday: monday,
    );
    await _insertPause(
      database,
      id: 'old-pause',
      habitId: 'current',
      startsOn: BusinessDate.parse('2026-08-01'),
      endsOn: monday.addDays(-1),
    );
    await _insertPause(
      database,
      id: 'boundary-pause',
      habitId: 'current',
      startsOn: BusinessDate.parse('2026-08-02'),
      endsOn: monday,
    );

    final slice = await repository.loadWeek(
      weekStartsOn: monday,
      weekEndsOn: sunday,
    );

    expect(slice.habits.map((habit) => habit.id), ['current']);
    expect(slice.schedules.map((schedule) => schedule.id), [
      'current-schedule',
    ]);
    expect(slice.pauses.map((pause) => pause.id), ['boundary-pause']);
    expect(() => slice.habits.clear(), throwsUnsupportedError);
    expect(() => slice.schedules.clear(), throwsUnsupportedError);
    expect(() => slice.pauses.clear(), throwsUnsupportedError);
    expect(() => slice.records.clear(), throwsUnsupportedError);
    expect(() => slice.reminderConfigs.clear(), throwsUnsupportedError);
  });

  test('invalid mapped storage is closed as today_read_failed', () async {
    await _insertHabit(database, id: 'broken');
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habits SET record_type = 'broken' WHERE id = 'broken'",
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.loadWeek(weekStartsOn: monday, weekEndsOn: sunday),
      throwsA(
        isA<StorageFailure>()
            .having((failure) => failure.code, 'code', 'today_read_failed')
            .having(
              (failure) => failure.userMessage,
              'userMessage',
              isNot(contains('broken')),
            ),
      ),
    );
  });

  test('invalid mapped domain value is closed as today_read_failed', () async {
    await _insertHabit(database, id: 'broken-order');
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement(
      "UPDATE habits SET sort_order = -1 WHERE id = 'broken-order'",
    );
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    await expectLater(
      repository.loadWeek(weekStartsOn: monday, weekEndsOn: sunday),
      throwsA(
        isA<StorageFailure>().having(
          (failure) => failure.code,
          'code',
          'today_read_failed',
        ),
      ),
    );
  });

  test(
    'invalid persisted reminder config is closed as today_read_failed',
    () async {
      await _insertHabit(database, id: 'broken-reminder');
      await _insertSchedule(
        database,
        habitId: 'broken-reminder',
        monday: monday,
      );
      await _insertReminderConfig(database, habitId: 'broken-reminder');

      await expectLater(
        repository.loadWeek(weekStartsOn: monday, weekEndsOn: sunday),
        throwsA(
          isA<StorageFailure>().having(
            (failure) => failure.code,
            'code',
            'today_read_failed',
          ),
        ),
      );
    },
  );

  test('five hundred habits keep the read count fixed at six', () async {
    await database.transaction(() async {
      for (var index = 0; index < 500; index++) {
        await _insertHabit(database, id: 'bulk-$index');
      }
    });
    counter.statements.clear();
    counter.transactions = 0;

    final slice = await repository.loadWeek(
      weekStartsOn: monday,
      weekEndsOn: sunday,
    );

    expect(slice.habits, hasLength(500));
    expect(_businessSelects(counter.statements), hasLength(6));
    expect(counter.transactions, 1);
  });
}

List<String> _businessSelects(List<String> statements) {
  return statements
      .where(
        (statement) =>
            statement.contains('FROM "habits"') ||
            statement.contains('FROM "habit_schedule_versions"') ||
            statement.contains('FROM "habit_pauses"') ||
            statement.contains('FROM "habit_records"') ||
            statement.contains('FROM "habit_reminder_configs"') ||
            statement.contains('FROM "habit_reminder_times"'),
      )
      .toList(growable: false);
}

Future<void> _insertHabit(
  AppDatabase database, {
  required String id,
  String status = 'active',
  BusinessDate? startsOn,
}) {
  return database.customStatement(
    '''
      INSERT INTO habits
        (id, name, record_type, unit, target_value_milli, widget_step_milli,
         color_token, sort_order, status, starts_on, created_at_utc,
         updated_at_utc)
      VALUES (?, ?, 'count', '次', 1000, 1000, 'blue', 0, ?,
              ?, 1, 1)
    ''',
    [id, id, status, (startsOn ?? BusinessDate.parse('2026-01-01')).toString()],
  );
}

Future<void> _insertSchedule(
  AppDatabase database, {
  String? id,
  required String habitId,
  required BusinessDate monday,
  BusinessDate? effectiveUntil,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_schedule_versions
        (id, habit_id, kind, weekdays_mask, weekly_target_days,
         daily_target_value_milli, effective_from, effective_until,
         created_at_utc)
      VALUES (?, ?, 'weekdays', 127, 7, 1000, ?, ?, 1)
    ''',
    [
      id ?? 'schedule-$habitId',
      habitId,
      monday.toString(),
      effectiveUntil?.toString(),
    ],
  );
}

Future<void> _insertReminderConfig(
  AppDatabase database, {
  required String habitId,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES (?, 1, 2, 30, 1, 1)
    ''',
    [habitId],
  );
}

Future<void> _insertReminderTime(
  AppDatabase database, {
  required String id,
  required String habitId,
  required int minuteOfDay,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_reminder_times
        (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
      VALUES (?, ?, ?, 1, 1)
    ''',
    [id, habitId, minuteOfDay],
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
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES (?, ?, ?, ?, 1)
    ''',
    [id, habitId, startsOn.toString(), endsOn?.toString()],
  );
}

Future<void> _insertRecord(
  AppDatabase database, {
  required String habitId,
  required BusinessDate date,
  required int valueMilli,
}) {
  return database.customStatement(
    '''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES (?, ?, ?, 1, 'Asia/Shanghai', 480, 1, 1, 'app')
    ''',
    [habitId, date.toString(), valueMilli],
  );
}

final class _SelectCounter extends QueryInterceptor {
  final statements = <String>[];
  int transactions = 0;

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
  ) {
    statements.add(statement);
    return super.runSelect(executor, statement, args);
  }
}
