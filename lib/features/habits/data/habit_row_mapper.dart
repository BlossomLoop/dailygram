import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart' as domain;
import 'package:dailygram/features/habits/domain/habit_pause.dart'
    as pause_domain;
import 'package:dailygram/features/habits/domain/habit_record.dart'
    as record_domain;
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart'
    as schedule_domain;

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

  schedule_domain.HabitScheduleVersion scheduleFromRow(
    drift_db.HabitScheduleVersion row,
  ) {
    return schedule_domain.HabitScheduleVersion(
      id: row.id,
      habitId: row.habitId,
      kind: schedule_domain.ScheduleKind.fromDatabaseCode(row.kind),
      weekdaysMask: row.weekdaysMask,
      weeklyTargetDays: row.weeklyTargetDays,
      dailyTargetValueMilli: row.dailyTargetValueMilli,
      effectiveFrom: BusinessDate.parse(row.effectiveFrom),
      effectiveUntil: row.effectiveUntil == null
          ? null
          : BusinessDate.parse(row.effectiveUntil!),
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
    );
  }

  pause_domain.HabitPause pauseFromRow(drift_db.HabitPause row) {
    return pause_domain.HabitPause(
      id: row.id,
      habitId: row.habitId,
      startsOn: BusinessDate.parse(row.startsOn),
      endsOn: row.endsOn == null ? null : BusinessDate.parse(row.endsOn!),
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
    );
  }

  record_domain.HabitRecord recordFromRow(drift_db.HabitRecord row) {
    return record_domain.HabitRecord(
      habitId: row.habitId,
      businessDate: BusinessDate.parse(row.businessDate),
      valueMilli: row.valueMilli,
      isComplete: row.isComplete,
      timezoneId: row.timezoneId,
      utcOffsetMinutes: row.utcOffsetMinutes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAtUtc,
        isUtc: true,
      ),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAtUtc,
        isUtc: true,
      ),
      writeSource: record_domain.WriteSource.fromDatabaseCode(row.writeSource),
    );
  }
}
