import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_habit_pauses_habit_starts_on',
  columns: {#habitId, #startsOn},
)
class HabitPauses extends Table {
  TextColumn get id => text()();

  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  TextColumn get startsOn => text()();

  TextColumn get endsOn => text().nullable()();

  IntColumn get createdAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    "CHECK (length(starts_on) = 10 AND starts_on GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(starts_on, '+0 days') IS NOT NULL "
        "AND date(starts_on, '+0 days') = starts_on "
        'AND CAST(substr(starts_on, 1, 4) AS INTEGER) BETWEEN 1 AND 9999)',
    "CHECK (ends_on IS NULL OR (length(ends_on) = 10 AND ends_on GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(ends_on, '+0 days') IS NOT NULL "
        "AND date(ends_on, '+0 days') = ends_on "
        'AND CAST(substr(ends_on, 1, 4) AS INTEGER) BETWEEN 1 AND 9999 '
        'AND ends_on >= starts_on))',
    'CHECK (created_at_utc >= 0)',
  ];

  @override
  String get tableName => 'habit_pauses';
}
