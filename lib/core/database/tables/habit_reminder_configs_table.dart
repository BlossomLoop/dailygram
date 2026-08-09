import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

class HabitReminderConfigs extends Table {
  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  BoolColumn get enabled => boolean()();

  IntColumn get followUpCount => integer().withDefault(const Constant(2))();

  IntColumn get followUpIntervalMinutes =>
      integer().withDefault(const Constant(30))();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {habitId};

  @override
  List<String> get customConstraints => [
    'CHECK (enabled IN (0, 1))',
    'CHECK (follow_up_count BETWEEN 0 AND 3)',
    'CHECK (follow_up_interval_minutes IN (10, 30, 60, 120))',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'habit_reminder_configs';
}
