import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

@TableIndex(name: 'idx_habit_records_business_date', columns: {#businessDate})
class HabitRecords extends Table {
  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  TextColumn get businessDate => text()();

  IntColumn get valueMilli => integer()();

  BoolColumn get isComplete => boolean()();

  TextColumn get timezoneId => text()();

  IntColumn get utcOffsetMinutes => integer()();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  TextColumn get writeSource => text()();

  @override
  Set<Column<Object>> get primaryKey => {habitId, businessDate};

  @override
  List<String> get customConstraints => [
    "CHECK (length(business_date) = 10 AND business_date GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(business_date, '+0 days') IS NOT NULL "
        "AND date(business_date, '+0 days') = business_date "
        'AND CAST(substr(business_date, 1, 4) AS INTEGER) '
        'BETWEEN 1 AND 9999)',
    'CHECK (value_milli >= 0)',
    'CHECK (is_complete IN (0, 1))',
    'CHECK (length(trim(timezone_id)) > 0)',
    'CHECK (utc_offset_minutes BETWEEN -840 AND 840)',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
    "CHECK (write_source IN ('app', 'widget', 'import'))",
  ];

  @override
  String get tableName => 'habit_records';
}
