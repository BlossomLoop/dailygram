import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/anniversaries/data/drift_anniversary_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftAnniversaryRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftAnniversaryRepository(database);
  });

  tearDown(() => database.close());

  test('maps a sorted immutable anniversary aggregate in two reads', () async {
    await _insertAnniversary(
      database,
      id: 'archived',
      name: 'Archived',
      sortOrder: 0,
      status: 'archived',
    );
    await _insertAnniversary(
      database,
      id: 'active-b',
      name: 'Active B',
      sortOrder: 1,
      status: 'active',
    );
    await _insertAnniversary(
      database,
      id: 'active-a',
      name: 'Active A',
      sortOrder: 0,
      status: 'active',
    );
    await database.customStatement('''
      INSERT INTO anniversary_reminders
        (id, anniversary_id, days_before, minute_of_day, enabled,
         created_at_utc, updated_at_utc)
      VALUES ('reminder-a', 'active-a', 7, 480, 1, 1, 1)
    ''');

    final result = await repository.list();

    expect(result.map((value) => value.id), [
      'active-a',
      'active-b',
      'archived',
    ]);
    expect(result.first.reminders.single.daysBefore, 7);
    expect(result.first.reminders.single.minuteOfDay, 480);
    expect(() => result.add(result.first), throwsUnsupportedError);
    expect(() => result.first.reminders.clear(), throwsUnsupportedError);
  });

  test(
    'returns stable reminder row identities for transaction merging',
    () async {
      await _insertAnniversary(
        database,
        id: 'active-a',
        name: 'Active A',
        sortOrder: 0,
        status: 'active',
      );
      await database.customStatement('''
      INSERT INTO anniversary_reminders
        (id, anniversary_id, days_before, minute_of_day, enabled,
         created_at_utc, updated_at_utc)
      VALUES ('reminder-a', 'active-a', 7, 480, 1, 11, 12)
    ''');

      final reminders = await repository.listReminderRecords('active-a');

      expect(reminders.single.id, 'reminder-a');
      expect(reminders.single.anniversaryId, 'active-a');
      expect(
        reminders.single.createdAtUtc,
        DateTime.fromMillisecondsSinceEpoch(11, isUtc: true),
      );
      expect(
        reminders.single.updatedAtUtc,
        DateTime.fromMillisecondsSinceEpoch(12, isUtc: true),
      );
    },
  );

  test('keeps legacy v4 free-text color rows readable', () async {
    await database.customStatement('PRAGMA ignore_check_constraints = ON');
    await database.customStatement('''
      INSERT INTO anniversaries
        (id, name, calendar_type, year, month, day, is_leap_month,
         repeat_yearly, color_token, sort_order, status, created_at_utc,
         updated_at_utc)
      VALUES ('legacy-color', 'Legacy', 'gregorian', NULL, 8, 8, 0, 1,
              'custom', 0, 'active', 1, 1)
    ''');
    await database.customStatement('PRAGMA ignore_check_constraints = OFF');

    final result = await repository.list();

    expect(result.single.id, 'legacy-color');
    expect(result.single.colorToken, 'rose');
  });
}

Future<void> _insertAnniversary(
  AppDatabase database, {
  required String id,
  required String name,
  required int sortOrder,
  required String status,
}) {
  return database.customStatement(
    '''
      INSERT INTO anniversaries
        (id, name, calendar_type, year, month, day, is_leap_month,
         repeat_yearly, color_token, sort_order, status, created_at_utc,
         updated_at_utc)
      VALUES (?, ?, 'gregorian', NULL, 8, 8, 0, 1, 'rose', ?, ?, 1, 1)
    ''',
    [id, name, sortOrder, status],
  );
}
