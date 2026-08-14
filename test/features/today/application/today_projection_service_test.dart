import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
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

  test('legacy mixed week keeps quota records out of weekdays progress', () {
    final habit = _habit(id: 'mixed');
    final transition = today;
    final quota = _quotaSchedule(habit.id, monday: monday, targetDays: 2);
    final weekdays = _weekdaysSchedule(
      habit.id,
      id: 'schedule-mixed-weekdays',
      monday: transition,
      weekdaysMask: 0x1f,
    );
    final schedules = [
      HabitScheduleVersion(
        id: quota.id,
        habitId: quota.habitId,
        kind: quota.kind,
        weekdaysMask: quota.weekdaysMask,
        weeklyTargetDays: quota.weeklyTargetDays,
        dailyTargetValueMilli: quota.dailyTargetValueMilli,
        effectiveFrom: quota.effectiveFrom,
        effectiveUntil: transition,
        createdAtUtc: quota.createdAtUtc,
      ),
      weekdays,
    ];

    final result = const TodayProjectionService().project(
      businessDate: today,
      habits: [habit],
      schedules: schedules,
      pauses: const [],
      records: [
        _record(habit.id, monday, valueMilli: 1000, isComplete: true),
        _record(
          habit.id,
          monday.addDays(1),
          valueMilli: 1000,
          isComplete: true,
        ),
      ],
    );

    expect(result.single.weeklyCompletedDays, 0);
    expect(result.single.weeklyTargetDays, 3);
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

  test('due ordinary reminders lead unfinished habits before stable order', () {
    final dueLaterOrder = _habit(id: 'due-b', sortOrder: 9);
    final dueFirstById = _habit(id: 'due-a', sortOrder: 9);
    final notDue = _habit(id: 'not-due', sortOrder: 0);
    final completed = _habit(id: 'completed', sortOrder: 0);
    final habits = [notDue, dueLaterOrder, completed, dueFirstById];
    final schedules = habits
        .map(
          (habit) =>
              _weekdaysSchedule(habit.id, monday: monday, weekdaysMask: 0x7f),
        )
        .toList();

    final result = const TodayProjectionService().project(
      businessDate: today,
      capturedAtUtc: DateTime.utc(2026, 8, 5, 12),
      timezoneId: 'Asia/Shanghai',
      rolloverMinute: 0,
      habits: habits,
      schedules: schedules,
      pauses: const [],
      records: [
        _record(completed.id, today, valueMilli: 1000, isComplete: true),
      ],
      reminderConfigs: [
        _reminder(dueLaterOrder.id, 19 * 60),
        _reminder(dueFirstById.id, 19 * 60),
        _reminder(notDue.id, 21 * 60),
        _reminder(completed.id, 19 * 60),
      ],
    );

    expect(result.map((item) => item.habit.id), [
      'due-a',
      'due-b',
      'not-due',
      'completed',
    ]);
    expect(result.map((item) => item.isReminderDue), [
      true,
      true,
      false,
      false,
    ]);
  });

  test('rollover assigns an early wall time to the prior business date', () {
    final habit = _habit(id: 'after-midnight');
    final schedule = _weekdaysSchedule(
      habit.id,
      monday: monday,
      weekdaysMask: 0x7f,
    );
    final config = _reminder(habit.id, 2 * 60);

    List<bool> projectAt(DateTime capturedAtUtc) =>
        const TodayProjectionService()
            .project(
              businessDate: today,
              capturedAtUtc: capturedAtUtc,
              timezoneId: 'Asia/Shanghai',
              rolloverMinute: 4 * 60,
              habits: [habit],
              schedules: [schedule],
              pauses: const [],
              records: const [],
              reminderConfigs: [config],
            )
            .map((item) => item.isReminderDue)
            .toList();

    expect(projectAt(DateTime.utc(2026, 8, 5, 17, 30)), [false]);
    expect(projectAt(DateTime.utc(2026, 8, 5, 18)), [true]);
  });

  test('weekly quota reached before today is not marked reminder due', () {
    final habit = _habit(id: 'quota-reached');
    final schedule = _quotaSchedule(habit.id, monday: monday, targetDays: 2);

    final result = const TodayProjectionService().project(
      businessDate: today,
      capturedAtUtc: DateTime.utc(2026, 8, 5, 12),
      timezoneId: 'Asia/Shanghai',
      rolloverMinute: 0,
      habits: [habit],
      schedules: [schedule],
      pauses: const [],
      records: [
        _record(habit.id, monday, valueMilli: 1000, isComplete: true),
        _record(
          habit.id,
          monday.addDays(1),
          valueMilli: 1000,
          isComplete: true,
        ),
      ],
      reminderConfigs: [_reminder(habit.id, 8 * 60)],
    );

    expect(result, hasLength(1));
    expect(result.single.isReminderDue, isFalse);
  });
}

ReminderConfig _reminder(String habitId, int minuteOfDay) {
  final result = ReminderConfig.create(
    habitId: habitId,
    enabled: true,
    minuteOfDays: [minuteOfDay],
  );
  return (result as ReminderConfigSuccess).value;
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
  String? id,
  required BusinessDate monday,
  required int weekdaysMask,
}) {
  return HabitScheduleVersion(
    id: id ?? 'schedule-$habitId',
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
