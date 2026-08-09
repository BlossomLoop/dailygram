import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_habit_reminder_times_habit_minute',
  columns: {#habitId, #minuteOfDay},
  unique: true,
)
class HabitReminderTimes extends Table {
  TextColumn get id => text()();

  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  IntColumn get minuteOfDay => integer()();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    'CHECK (minute_of_day BETWEEN 0 AND 1439)',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'habit_reminder_times';
}
