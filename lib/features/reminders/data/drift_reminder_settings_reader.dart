import 'package:dailygram/core/database/app_database.dart';
import 'package:drift/drift.dart';

final class DriftReminderSettingsReader {
  const DriftReminderSettingsReader(this._database);

  final AppDatabase _database;

  Future<int> readEnabledHabitCount() async {
    final count = _database.habitReminderConfigs.habitId.count();
    final query = _database.selectOnly(_database.habitReminderConfigs)
      ..addColumns([count])
      ..where(_database.habitReminderConfigs.enabled.equals(true));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> readRequestedGeneration() async {
    final row = await (_database.select(
      _database.reminderRuntimeState,
    )..where((table) => table.singletonId.equals(1))).getSingle();
    return row.requestedGeneration;
  }
}
