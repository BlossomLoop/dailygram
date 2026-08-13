import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftReminderPlanningSnapshotRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftReminderPlanningSnapshotRepository(database);
    await database.customSelect('SELECT 1').getSingle();
    await _insertHabit(database);
  });

  tearDown(() => database.close());

  test('enabled config without a source time fails closed', () async {
    await _insertConfig(database, enabled: 1);

    await expectLater(
      repository.load(
        capturedAtUtc: DateTime.utc(2035, 8, 4, 16),
        timezoneId: 'Asia/Shanghai',
        platformCapacity: 128,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('non-boolean persisted enabled value fails closed', () async {
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    try {
      await _insertConfig(database, enabled: 2);
    } finally {
      await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    }

    await expectLater(
      repository.load(
        capturedAtUtc: DateTime.utc(2035, 8, 4, 16),
        timezoneId: 'Asia/Shanghai',
        platformCapacity: 128,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('missing or disabled config remains a normal disabled habit', () async {
    final missing = await repository.load(
      capturedAtUtc: DateTime.utc(2035, 8, 4, 16),
      timezoneId: 'Asia/Shanghai',
      platformCapacity: 128,
    );
    expect(missing.habits, isEmpty);

    await _insertConfig(database, enabled: 0);
    final disabled = await repository.load(
      capturedAtUtc: DateTime.utc(2035, 8, 4, 16),
      timezoneId: 'Asia/Shanghai',
      platformCapacity: 128,
    );
    expect(disabled.habits, isEmpty);
  });

  test(
    'loads active anniversary reminders in the same planning snapshot',
    () async {
      await database.customStatement('''
      INSERT INTO anniversaries
        (id, name, calendar_type, year, month, day, is_leap_month,
         repeat_yearly, color_token, sort_order, status, created_at_utc,
         updated_at_utc)
      VALUES ('snapshot-anniversary', 'Birthday', 'gregorian', NULL, 8, 15,
              0, 1, 'rose', 0, 'active', 2, 3)
    ''');
      await database.customStatement('''
      INSERT INTO anniversary_reminders
        (id, anniversary_id, days_before, minute_of_day, enabled,
         created_at_utc, updated_at_utc)
      VALUES ('snapshot-anniversary-reminder', 'snapshot-anniversary',
              1, 540, 1, 3, 4)
    ''');

      final snapshot = await repository.load(
        capturedAtUtc: DateTime.utc(2026, 8, 13),
        timezoneId: 'UTC',
        platformCapacity: 128,
      );

      final anniversary = snapshot.anniversaries.single;
      expect(anniversary.anniversary.id, 'snapshot-anniversary');
      expect(anniversary.reminders.single.id, 'snapshot-anniversary-reminder');
      expect(anniversary.reminders.single.spec.daysBefore, 1);
      expect(anniversary.scheduleRevision, greaterThanOrEqualTo(4));
      final plans = const ReminderPlanner(
        anniversaryOccurrenceService: AnniversaryOccurrenceService(
          lunarCalendar: LunarCalendarAdapter(),
        ),
      ).plan(snapshot).candidates;
      expect(plans.single.owner.id, 'snapshot-anniversary');
      expect(plans.single.fireAtUtc, DateTime.utc(2026, 8, 14, 9));
    },
  );

  test('normalizes legacy v4 anniversary colors before planning', () async {
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement('''
      INSERT INTO anniversaries
        (id, name, calendar_type, year, month, day, is_leap_month,
         repeat_yearly, color_token, sort_order, status, created_at_utc,
         updated_at_utc)
      VALUES ('legacy-color', 'Legacy Birthday', 'gregorian', NULL, 8, 15,
              0, 1, 'custom', 0, 'active', 2, 3)
    ''');
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');
    await database.customStatement('''
      INSERT INTO anniversary_reminders
        (id, anniversary_id, days_before, minute_of_day, enabled,
         created_at_utc, updated_at_utc)
      VALUES ('legacy-color-reminder', 'legacy-color', 1, 540, 1, 3, 4)
    ''');

    final snapshot = await repository.load(
      capturedAtUtc: DateTime.utc(2026, 8, 13),
      timezoneId: 'UTC',
      platformCapacity: 128,
    );

    expect(snapshot.anniversaries.single.anniversary.colorToken, 'rose');
    final plans = const ReminderPlanner(
      anniversaryOccurrenceService: AnniversaryOccurrenceService(
        lunarCalendar: LunarCalendarAdapter(),
      ),
    ).plan(snapshot).candidates;
    expect(plans.single.owner.id, 'legacy-color');
    expect(plans.single.fireAtUtc, DateTime.utc(2026, 8, 14, 9));
  });

  test('rejects more than 500 active anniversary owners', () async {
    await database.batch((batch) {
      for (var index = 0; index < 501; index++) {
        final id = 'overflow-anniversary-$index';
        batch.insert(
          database.anniversaries,
          AnniversariesCompanion.insert(
            id: id,
            name: 'Overflow $index',
            calendarType: 'gregorian',
            month: 8,
            day: 15,
            isLeapMonth: 0,
            repeatYearly: 1,
            colorToken: 'rose',
            sortOrder: index,
            status: 'active',
            createdAtUtc: 1,
            updatedAtUtc: 1,
          ),
        );
      }
    });

    await expectLater(
      repository.load(
        capturedAtUtc: DateTime.utc(2026, 8, 13),
        timezoneId: 'UTC',
        platformCapacity: 128,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('weekly quota planning reads the complete final candidate week '
      'without widening output', () async {
    await _configureWeeklyScheduleBoundary(database);

    final snapshot = await repository.load(
      capturedAtUtc: DateTime.utc(2026, 8, 9),
      timezoneId: 'Asia/Shanghai',
      platformCapacity: 128,
    );
    final planning = const ReminderPlanner().plan(snapshot);

    expect(
      snapshot.habits.single.eligibility.scheduleVersions.map(
        (schedule) => schedule.id,
      ),
      ['snapshot-old-quota', 'snapshot-new-weekdays'],
    );
    expect(planning.candidates, isNotEmpty);
    expect(
      planning.candidates.every(
        (plan) => plan.businessDate <= BusinessDate.parse('2026-08-15'),
      ),
      isTrue,
    );
    expect(
      planning.candidates.map((plan) => plan.businessDate),
      isNot(contains(BusinessDate.parse('2026-08-16'))),
    );
  });

  test(
    'snapshot includes Sunday pause and record eligibility inputs',
    () async {
      await _configureWeeklyScheduleBoundary(database);
      await database.customStatement('''
      INSERT INTO habit_pauses
        (id, habit_id, starts_on, ends_on, created_at_utc)
      VALUES ('snapshot-sunday-pause', 'snapshot-habit',
              '2026-08-16', '2026-08-16', 1)
    ''');
      await database.customStatement('''
      INSERT INTO habit_records
        (habit_id, business_date, value_milli, is_complete, timezone_id,
         utc_offset_minutes, created_at_utc, updated_at_utc, write_source)
      VALUES ('snapshot-habit', '2026-08-16', 1000, 1, 'Asia/Shanghai',
              480, 1, 1, 'app')
    ''');

      final snapshot = await repository.load(
        capturedAtUtc: DateTime.utc(2026, 8, 9),
        timezoneId: 'Asia/Shanghai',
        platformCapacity: 128,
      );
      final eligibility = snapshot.habits.single.eligibility;

      expect(eligibility.scheduleVersions, hasLength(2));
      expect(eligibility.pauses.single.startsOn.toString(), '2026-08-16');
      expect(eligibility.records.single.businessDate.toString(), '2026-08-16');
    },
  );
}

Future<void> _insertHabit(AppDatabase database) async {
  await database.customStatement('''
    INSERT INTO habits
      (id, name, record_type, unit, target_value_milli, widget_step_milli,
       color_token, sort_order, status, starts_on, created_at_utc,
       updated_at_utc)
    VALUES ('snapshot-habit', 'Read', 'boolean', 'done', 1000, 1000,
            'blue', 0, 'active', '2035-01-01', 1, 1)
  ''');
  await database.customStatement('''
    INSERT INTO habit_schedule_versions
      (id, habit_id, kind, weekdays_mask, weekly_target_days,
       daily_target_value_milli, effective_from, effective_until,
       created_at_utc)
    VALUES ('snapshot-schedule', 'snapshot-habit', 'weekdays', 127, 7,
            1000, '2035-01-01', NULL, 1)
  ''');
}

Future<void> _insertConfig(AppDatabase database, {required int enabled}) {
  return database.customStatement(
    '''
      INSERT INTO habit_reminder_configs
        (habit_id, enabled, follow_up_count, follow_up_interval_minutes,
         created_at_utc, updated_at_utc)
      VALUES ('snapshot-habit', ?, 0, 30, 1, 1)
    ''',
    [enabled],
  );
}

Future<void> _configureWeeklyScheduleBoundary(AppDatabase database) async {
  await database.customStatement(
    "UPDATE habits SET starts_on = '2026-01-01' "
    "WHERE id = 'snapshot-habit'",
  );
  await database.customStatement(
    "DELETE FROM habit_schedule_versions WHERE habit_id = 'snapshot-habit'",
  );
  await database.customStatement('''
    INSERT INTO habit_schedule_versions
      (id, habit_id, kind, weekdays_mask, weekly_target_days,
       daily_target_value_milli, effective_from, effective_until,
       created_at_utc)
    VALUES
      ('snapshot-old-quota', 'snapshot-habit', 'weekly_quota', 0, 7,
       1000, '2026-01-05', '2026-08-16', 1),
      ('snapshot-new-weekdays', 'snapshot-habit', 'weekdays', 127, 7,
       1000, '2026-08-16', NULL, 2)
  ''');
  await _insertConfig(database, enabled: 1);
  await database.customStatement('''
    INSERT INTO habit_reminder_times
      (id, habit_id, minute_of_day, created_at_utc, updated_at_utc)
    VALUES ('snapshot-time', 'snapshot-habit', 1200, 1, 1)
  ''');
}
