import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_anniversaries_status_sort',
  columns: {#status, #sortOrder, #id},
)
class Anniversaries extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get calendarType => text()();

  IntColumn get year => integer().nullable()();

  IntColumn get month => integer()();

  IntColumn get day => integer()();

  IntColumn get isLeapMonth => integer()();

  IntColumn get repeatYearly => integer()();

  TextColumn get colorToken => text()();

  IntColumn get sortOrder => integer()();

  TextColumn get status => text()();

  IntColumn get createdAtUtc => integer()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    'CHECK (length(trim(name)) BETWEEN 1 AND 60)',
    "CHECK (calendar_type IN ('gregorian', 'lunar'))",
    'CHECK (year IS NULL OR year BETWEEN 1 AND 9999)',
    "CHECK (calendar_type <> 'lunar' OR year IS NULL "
        'OR year BETWEEN 1900 AND 2100)',
    'CHECK (month BETWEEN 1 AND 12)',
    'CHECK (day BETWEEN 1 AND 31)',
    'CHECK (is_leap_month IN (0, 1))',
    "CHECK (calendar_type = 'lunar' OR is_leap_month = 0)",
    "CHECK (calendar_type = 'gregorian' OR day <= 30)",
    'CHECK (repeat_yearly IN (0, 1))',
    'CHECK (repeat_yearly = 1 OR year IS NOT NULL)',
    "CHECK (calendar_type = 'lunar' OR "
        "date(printf('%04d-%02d-%02d', COALESCE(year, 2000), month, day), "
        "'+0 days') = printf('%04d-%02d-%02d', "
        'COALESCE(year, 2000), month, day))',
    "CHECK (color_token IN ('rose', 'blue', 'green', 'orange', 'purple'))",
    'CHECK (sort_order >= 0)',
    "CHECK (status IN ('active', 'archived'))",
    'CHECK (created_at_utc >= 0)',
    'CHECK (updated_at_utc >= created_at_utc)',
  ];

  @override
  String get tableName => 'anniversaries';
}
