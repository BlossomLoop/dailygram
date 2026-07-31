import 'package:drift/drift.dart';

class Habits extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get recordType => text()();

  TextColumn get unit => text()();

  IntColumn get targetValueMilli => integer()();

  IntColumn get widgetStepMilli => integer()();

  TextColumn get colorToken => text()();

  IntColumn get sortOrder => integer()();

  TextColumn get status => text()();

  TextColumn get startsOn => text()();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    'CHECK (length(trim(name)) BETWEEN 1 AND 60)',
    "CHECK (record_type IN ('boolean', 'count', 'number', 'duration'))",
    'CHECK (length(trim(unit)) > 0)',
    "CHECK ((record_type = 'boolean' AND target_value_milli = 1000) "
        "OR (record_type <> 'boolean' AND target_value_milli > 0))",
    'CHECK (widget_step_milli > 0)',
    'CHECK (length(trim(color_token)) > 0)',
    'CHECK (sort_order >= 0)',
    "CHECK (status IN ('active', 'paused', 'archived'))",
    "CHECK (length(starts_on) = 10 AND starts_on GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(starts_on, '+0 days') IS NOT NULL "
        "AND date(starts_on, '+0 days') = starts_on "
        'AND CAST(substr(starts_on, 1, 4) AS INTEGER) BETWEEN 1 AND 9999)',
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'habits';
}
