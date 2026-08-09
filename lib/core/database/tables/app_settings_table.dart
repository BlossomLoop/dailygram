import 'package:drift/drift.dart';

class AppSettings extends Table {
  TextColumn get key => text()();

  TextColumn get valueJson => text()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};

  @override
  List<String> get customConstraints => [
    "CHECK (\"key\" IN ('theme_mode', 'language', 'rollover_minute', "
        "'notification_privacy', 'follow_up_default', "
        "'reminder_precision_mode', "
        "'onboarding_complete'))",
    'CHECK (COALESCE(CASE '
        'WHEN json_valid(value_json) = 0 THEN 0 '
        'WHEN "key" = \'theme_mode\' THEN '
        "(json_type(value_json) = 'text' "
        "AND json_extract(value_json, '\$') IN ('system', 'light', 'dark')) "
        'WHEN "key" = \'language\' THEN '
        "(json_type(value_json) = 'text' "
        "AND json_extract(value_json, '\$') = 'zh') "
        'WHEN "key" = \'rollover_minute\' THEN '
        "(json_type(value_json) = 'integer' "
        "AND json_extract(value_json, '\$') BETWEEN 0 AND 1439) "
        'WHEN "key" = \'notification_privacy\' THEN '
        "(json_type(value_json) IN ('true', 'false')) "
        'WHEN "key" = \'onboarding_complete\' THEN '
        "(json_type(value_json) IN ('true', 'false')) "
        'WHEN "key" = \'follow_up_default\' THEN '
        "(json_type(value_json) = 'object' "
        "AND json_type(value_json, '\$.enabled') IN ('true', 'false') "
        "AND json_type(value_json, '\$.interval_minutes') = 'integer' "
        "AND json_extract(value_json, '\$.interval_minutes') "
        "IN (10, 30, 60, 120) "
        "AND json_type(value_json, '\$.count') = 'integer' "
        "AND json_extract(value_json, '\$.count') BETWEEN 0 AND 3 "
        "AND json_remove(value_json, '\$.enabled', "
        "'\$.interval_minutes', '\$.count') = '{}') "
        'WHEN "key" = \'reminder_precision_mode\' THEN '
        "(json_type(value_json) = 'text' "
        "AND json_extract(value_json, '\$') "
        "IN ('ordinary', 'exact_preferred')) "
        'ELSE 0 END, 0) = 1)',
    'CHECK (updated_at_utc >= 0)',
  ];

  @override
  String get tableName => 'app_settings';
}
