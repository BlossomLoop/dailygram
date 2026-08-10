import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_settings_reader.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftReminderSettingsReader reader;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    reader = DriftReminderSettingsReader(database);
    await _insertHabit(database, 'enabled');
    await _insertHabit(database, 'disabled');
  });

  tearDown(() => database.close());

  test('reads enabled habit count and requested generation only', () async {
    await database
        .into(database.habitReminderConfigs)
        .insert(
          HabitReminderConfigsCompanion.insert(
            habitId: 'enabled',
            enabled: true,
            createdAtUtc: 1,
            updatedAtUtc: 1,
          ),
        );
    await database
        .into(database.habitReminderConfigs)
        .insert(
          HabitReminderConfigsCompanion.insert(
            habitId: 'disabled',
            enabled: false,
            createdAtUtc: 1,
            updatedAtUtc: 1,
          ),
        );
    await (database.update(
      database.reminderRuntimeState,
    )..where((row) => row.singletonId.equals(1))).write(
      const ReminderRuntimeStateCompanion(requestedGeneration: Value(7)),
    );

    expect(await reader.readEnabledHabitCount(), 1);
    expect(await reader.readRequestedGeneration(), 7);
  });
}

Future<void> _insertHabit(AppDatabase database, String id) {
  return database.customStatement(
    '''
    INSERT INTO habits
      (id, name, record_type, unit, target_value_milli, widget_step_milli,
       color_token, sort_order, status, starts_on, created_at_utc,
       updated_at_utc)
    VALUES (?, 'Read', 'count', 'page', 1000, 1000, 'sage', 0, 'active',
            '2026-08-03', 1, 1)
    ''',
    [id],
  );
}
