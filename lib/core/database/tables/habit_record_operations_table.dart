import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_habit_record_operations_habit_date',
  columns: {#habitId, #businessDate},
)
class HabitRecordOperations extends Table {
  TextColumn get operationId => text()();

  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  TextColumn get businessDate => text()();

  TextColumn get operationType => text()();

  IntColumn get operandMilli => integer()();

  IntColumn get appliedAtUtc => integer()();

  TextColumn get writeSource => text()();

  @override
  Set<Column<Object>> get primaryKey => {operationId};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(operation_id)) > 0)',
    "CHECK (length(business_date) = 10 AND business_date GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(business_date, '+0 days') IS NOT NULL "
        "AND date(business_date, '+0 days') = business_date "
        'AND CAST(substr(business_date, 1, 4) AS INTEGER) '
        'BETWEEN 1 AND 9999)',
    "CHECK (operation_type IN ('toggle', 'increment'))",
    "CHECK ((operation_type = 'toggle' AND operand_milli = 1000) "
        "OR (operation_type = 'increment' AND operand_milli > 0))",
    'CHECK (applied_at_utc >= 0)',
    "CHECK (write_source IN ('app', 'widget'))",
  ];

  @override
  String get tableName => 'habit_record_operations';
}
