import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'idx_habit_schedule_versions_habit_effective_from',
  columns: {#habitId, #effectiveFrom},
)
class HabitScheduleVersions extends Table {
  TextColumn get id => text()();

  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();

  TextColumn get kind => text()();

  IntColumn get weekdaysMask => integer()();

  IntColumn get weeklyTargetDays => integer()();

  IntColumn get dailyTargetValueMilli => integer()();

  TextColumn get effectiveFrom => text()();

  TextColumn get effectiveUntil => text().nullable()();

  IntColumn get createdAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(id)) > 0)',
    "CHECK (kind IN ('weekdays', 'weekly_quota'))",
    'CHECK ('
        "(kind = 'weekdays' AND weekdays_mask BETWEEN 1 AND 127 "
        'AND weekly_target_days = '
        '((weekdays_mask >> 0) & 1) + ((weekdays_mask >> 1) & 1) + '
        '((weekdays_mask >> 2) & 1) + ((weekdays_mask >> 3) & 1) + '
        '((weekdays_mask >> 4) & 1) + ((weekdays_mask >> 5) & 1) + '
        '((weekdays_mask >> 6) & 1)) '
        "OR (kind = 'weekly_quota' AND weekdays_mask = 0 "
        'AND weekly_target_days BETWEEN 1 AND 7))',
    'CHECK (daily_target_value_milli > 0)',
    "CHECK (length(effective_from) = 10 AND effective_from GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(effective_from, '+0 days') IS NOT NULL "
        "AND date(effective_from, '+0 days') = effective_from "
        'AND CAST(substr(effective_from, 1, 4) AS INTEGER) '
        'BETWEEN 1 AND 9999)',
    "CHECK (effective_until IS NULL OR (length(effective_until) = 10 "
        "AND effective_until GLOB "
        "'[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' "
        "AND date(effective_until, '+0 days') IS NOT NULL "
        "AND date(effective_until, '+0 days') = effective_until "
        'AND CAST(substr(effective_until, 1, 4) AS INTEGER) '
        'BETWEEN 1 AND 9999 '
        'AND effective_until > effective_from))',
    "CHECK (kind <> 'weekly_quota' OR ("
        "strftime('%w', effective_from) IS NOT NULL "
        "AND strftime('%w', effective_from) = '1'))",
    'CHECK (created_at_utc >= 0)',
  ];

  @override
  String get tableName => 'habit_schedule_versions';
}
