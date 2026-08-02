import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/today/application/today_projection_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = BusinessDate.parse('2026-08-05');
  final monday = BusinessDate.parse('2026-08-03');

  test('projects eligible habits and weekly progress with stable ordering', () {
    final quota = _habit(id: 'quota', sortOrder: 1);
    final firstById = _habit(id: 'a', sortOrder: 2);
    final secondById = _habit(id: 'b', sortOrder: 2);
    final complete = _habit(id: 'complete', sortOrder: 0);
    final offSchedule = _habit(id: 'off-schedule', sortOrder: 0);
    final pausedByInterval = _habit(id: 'paused-interval', sortOrder: 0);
    final pausedByStatus = _habit(
      id: 'paused-status',
      sortOrder: 0,
      status: HabitStatus.paused,
    );
    final archived = _habit(
      id: 'archived',
      sortOrder: 0,
      status: HabitStatus.archived,
    );
    final future = _habit(
      id: 'future',
      sortOrder: 0,
      startsOn: today.addDays(1),
    );
    final habits = [
      secondById,
      complete,
      archived,
      quota,
      pausedByStatus,
      firstById,
      offSchedule,
      pausedByInterval,
      future,
    ];
    final schedules = [
      _quotaSchedule(quota.id, monday: monday, targetDays: 3),
      _weekdaysSchedule(firstById.id, monday: monday, weekdaysMask: 0x7f),
      _weekdaysSchedule(secondById.id, monday: monday, weekdaysMask: 0x7f),
      _weekdaysSchedule(complete.id, monday: monday, weekdaysMask: 0x7f),
      _weekdaysSchedule(offSchedule.id, monday: monday, weekdaysMask: 1),
      _weekdaysSchedule(
        pausedByInterval.id,
        monday: monday,
        weekdaysMask: 0x7f,
      ),
      _weekdaysSchedule(pausedByStatus.id, monday: monday, weekdaysMask: 0x7f),
      _weekdaysSchedule(archived.id, monday: monday, weekdaysMask: 0x7f),
      _weekdaysSchedule(future.id, monday: monday, weekdaysMask: 0x7f),
    ];
    final pauses = [
      HabitPause(
        id: 'pause-1',
        habitId: pausedByInterval.id,
        startsOn: today,
        endsOn: today,
        createdAtUtc: DateTime.utc(2026, 8, 5),
      ),
    ];
    final records = [
      _record(quota.id, monday, valueMilli: 1000, isComplete: true),
      _record(quota.id, monday.addDays(1), valueMilli: 1000, isComplete: true),
      _record(complete.id, today, valueMilli: 5000, isComplete: true),
    ];

    final result = const TodayProjectionService().project(
      businessDate: today,
      habits: habits,
      schedules: schedules,
      pauses: pauses,
      records: records,
    );

    expect(result.map((item) => item.habit.id), [
      'quota',
      'a',
      'b',
      'complete',
    ]);
    expect(result.first.valueMilli, 0);
    expect(result.first.weeklyCompletedDays, 2);
    expect(result.first.weeklyTargetDays, 3);
    expect(
      result.last.valueMilli,
      5000,
      reason: 'over-target value is retained',
    );
    expect(result.last.targetValueMilli, 1000);
    expect(result.last.isComplete, isTrue);
    expect(() => result.clear(), throwsUnsupportedError);
  });

  test('fixed weekdays only appear on an eligible execution day', () {
    final habit = _habit(id: 'monday-only');
    final schedule = _weekdaysSchedule(
      habit.id,
      monday: monday,
      weekdaysMask: 1,
    );

    final mondayItems = const TodayProjectionService().project(
      businessDate: monday,
      habits: [habit],
      schedules: [schedule],
      pauses: const [],
      records: const [],
    );
    final wednesdayItems = const TodayProjectionService().project(
      businessDate: today,
      habits: [habit],
      schedules: [schedule],
      pauses: const [],
      records: const [],
    );

    expect(mondayItems, hasLength(1));
    expect(mondayItems.single.valueMilli, 0);
    expect(wednesdayItems, isEmpty);
  });

  test('weekly quota shrinks to available days for a midweek start', () {
    final habit = _habit(id: 'midweek', startsOn: today);
    final schedule = _quotaSchedule(habit.id, monday: monday, targetDays: 7);
    final pause = HabitPause(
      id: 'pause-after-start',
      habitId: habit.id,
      startsOn: today.addDays(1),
      endsOn: today.addDays(1),
      createdAtUtc: DateTime.utc(2026, 8, 5),
    );

    final result = const TodayProjectionService().project(
      businessDate: today,
      habits: [habit],
      schedules: [schedule],
      pauses: [pause],
      records: const [],
    );

    expect(result, hasLength(1));
    expect(result.single.weeklyCompletedDays, 0);
    expect(
      result.single.weeklyTargetDays,
      4,
      reason: 'Wednesday through Sunday minus the Thursday pause',
    );
  });

  test('fixed weekdays can start midweek without a pre-start schedule', () {
    final habit = _habit(id: 'new-fixed', startsOn: today);
    final schedule = _weekdaysSchedule(
      habit.id,
      monday: today,
      weekdaysMask: 1 << (today.weekday - 1),
    );

    final result = const TodayProjectionService().project(
      businessDate: today,
      habits: [habit],
      schedules: [schedule],
      pauses: const [],
      records: const [],
    );

    expect(result.map((item) => item.habit.id), ['new-fixed']);
  });
}

Habit _habit({
  required String id,
  int sortOrder = 0,
  HabitStatus status = HabitStatus.active,
  BusinessDate? startsOn,
}) {
  return Habit(
    id: id,
    name: id,
    recordType: RecordType.count,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: sortOrder,
    status: status,
    startsOn: startsOn ?? BusinessDate.parse('2026-01-01'),
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
}

HabitScheduleVersion _weekdaysSchedule(
  String habitId, {
  required BusinessDate monday,
  required int weekdaysMask,
}) {
  return HabitScheduleVersion(
    id: 'schedule-$habitId',
    habitId: habitId,
    kind: ScheduleKind.weekdays,
    weekdaysMask: weekdaysMask,
    weeklyTargetDays: _bitCount(weekdaysMask),
    dailyTargetValueMilli: 1000,
    effectiveFrom: monday,
    createdAtUtc: DateTime.utc(2026),
  );
}

HabitScheduleVersion _quotaSchedule(
  String habitId, {
  required BusinessDate monday,
  required int targetDays,
}) {
  return HabitScheduleVersion(
    id: 'schedule-$habitId',
    habitId: habitId,
    kind: ScheduleKind.weeklyQuota,
    weekdaysMask: 0,
    weeklyTargetDays: targetDays,
    dailyTargetValueMilli: 1000,
    effectiveFrom: monday,
    createdAtUtc: DateTime.utc(2026),
  );
}

HabitRecord _record(
  String habitId,
  BusinessDate date, {
  required int valueMilli,
  required bool isComplete,
}) {
  return HabitRecord(
    habitId: habitId,
    businessDate: date,
    valueMilli: valueMilli,
    isComplete: isComplete,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
    writeSource: WriteSource.app,
  );
}

int _bitCount(int value) {
  var remaining = value;
  var count = 0;
  while (remaining != 0) {
    count += remaining & 1;
    remaining >>= 1;
  }
  return count;
}
