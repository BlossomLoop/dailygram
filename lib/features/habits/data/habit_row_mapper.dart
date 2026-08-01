import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart' as domain;

final class HabitRowMapper {
  const HabitRowMapper();

  domain.Habit fromRow(drift_db.Habit row) {
    return domain.Habit(
      id: row.id,
      name: row.name,
      recordType: domain.RecordType.fromDatabaseCode(row.recordType),
      unit: row.unit,
      targetValueMilli: row.targetValueMilli,
      widgetStepMilli: row.widgetStepMilli,
      colorToken: row.colorToken,
      sortOrder: row.sortOrder,
      status: domain.HabitStatus.fromDatabaseCode(row.status),
      startsOn: BusinessDate.parse(row.startsOn),
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAtUtc,
        isUtc: true,
      ),
    );
  }

  drift_db.HabitsCompanion toCompanion(domain.Habit habit) {
    return drift_db.HabitsCompanion.insert(
      id: habit.id,
      name: habit.name,
      recordType: habit.recordType.databaseCode,
      unit: habit.unit,
      targetValueMilli: habit.targetValueMilli,
      widgetStepMilli: habit.widgetStepMilli,
      colorToken: habit.colorToken,
      sortOrder: habit.sortOrder,
      status: habit.status.databaseCode,
      startsOn: habit.startsOn.toString(),
      createdAtUtc: habit.createdAtUtc.toUtc().millisecondsSinceEpoch,
      updatedAtUtc: habit.updatedAtUtc.toUtc().millisecondsSinceEpoch,
    );
  }
}
