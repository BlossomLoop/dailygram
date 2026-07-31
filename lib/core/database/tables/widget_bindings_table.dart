import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:drift/drift.dart';

class WidgetBindings extends Table {
  IntColumn get platformWidgetId => integer()();

  TextColumn get kind => text()();

  TextColumn get habitId =>
      text().nullable().references(Habits, #id, onDelete: KeyAction.cascade)();

  TextColumn get sizeClass => text()();

  IntColumn get updatedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {platformWidgetId};

  @override
  bool get withoutRowId => true;

  @override
  List<String> get customConstraints => [
    'CHECK (platform_widget_id BETWEEN 1 AND 2147483647)',
    "CHECK (kind IN ('today_list', 'single_habit'))",
    "CHECK ((kind = 'today_list' AND habit_id IS NULL) "
        "OR (kind = 'single_habit' AND habit_id IS NOT NULL))",
    'CHECK (length(trim(size_class)) > 0)',
    'CHECK (updated_at_utc >= 0)',
  ];

  @override
  String get tableName => 'widget_bindings';
}
