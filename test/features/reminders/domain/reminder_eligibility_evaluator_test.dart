import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_eligibility_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const evaluator = ReminderEligibilityEvaluator();

  test('fixed weekdays use the schedule effective on the candidate date', () {
    final snapshot = _snapshot(
      schedules: [
        _weekdays('old', '2026-08-03', 1 << (DateTime.monday - 1)),
        _weekdays('new', '2026-08-10', 1 << (DateTime.tuesday - 1)),
      ],
    );

    expect(evaluator.evaluate(snapshot, _date('2026-08-10')).eligible, isFalse);
    expect(evaluator.evaluate(snapshot, _date('2026-08-11')).eligible, isTrue);
  });

  test('pause and completion suppress a scheduled date', () {
    final paused = _snapshot(pauses: [_pause('2026-08-04', '2026-08-04')]);
    final completed = _snapshot(records: [_record('2026-08-04', true)]);

    expect(
      evaluator.evaluate(paused, _date('2026-08-04')).reason,
      ReminderIneligibilityReason.paused,
    );
    expect(
      evaluator.evaluate(completed, _date('2026-08-04')).reason,
      ReminderIneligibilityReason.completed,
    );
    expect(
      evaluator.evaluate(_snapshot(), _date('2026-08-04')).eligible,
      isTrue,
    );
  });

  test(
    'weekly quota resets on Monday and suppresses only an achieved week',
    () {
      final snapshot = _snapshot(
        schedules: [
          _quota('quota-a', '2026-08-03', 2),
          _quota('quota-b', '2026-08-10', 3),
        ],
        records: [_record('2026-08-03', true), _record('2026-08-04', true)],
      );

      expect(
        evaluator.evaluate(snapshot, _date('2026-08-09')).reason,
        ReminderIneligibilityReason.weeklyQuotaReached,
      );
      expect(
        evaluator.evaluate(snapshot, _date('2026-08-10')).eligible,
        isTrue,
      );
    },
  );

  test('weekly quota ignores completion recorded on a paused date', () {
    final snapshot = _snapshot(
      schedules: [_quota('quota', '2026-08-03', 2)],
      pauses: [_pause('2026-08-03', '2026-08-03')],
      records: [_record('2026-08-03', true), _record('2026-08-04', true)],
    );

    expect(evaluator.evaluate(snapshot, _date('2026-08-05')).eligible, isTrue);
  });

  test(
    'archived, pre-start, off-schedule and missing schedules fail closed',
    () {
      expect(
        evaluator
            .evaluate(
              _snapshot(status: HabitStatus.archived),
              _date('2026-08-04'),
            )
            .reason,
        ReminderIneligibilityReason.inactiveHabit,
      );
      expect(
        evaluator.evaluate(_snapshot(), _date('2026-08-02')).reason,
        ReminderIneligibilityReason.beforeHabitStart,
      );
      expect(
        evaluator
            .evaluate(
              _snapshot(schedules: [_weekdays('monday', '2026-08-03', 1)]),
              _date('2026-08-04'),
            )
            .reason,
        ReminderIneligibilityReason.offSchedule,
      );
      expect(
        () => evaluator.evaluate(
          _snapshot(schedules: const []),
          _date('2026-08-04'),
        ),
        throwsStateError,
      );
    },
  );

  test('eligibility snapshot is isolated from caller list mutation', () {
    final schedules = [_weekdays('daily', '2026-08-03', 0x7f)];
    final records = <HabitRecord>[];
    final snapshot = _snapshot(schedules: schedules, records: records);

    schedules.clear();
    records.add(_record('2026-08-04', true));

    expect(evaluator.evaluate(snapshot, _date('2026-08-04')).eligible, isTrue);
    expect(() => snapshot.scheduleVersions.clear(), throwsUnsupportedError);
  });
}

ReminderEligibilitySnapshot _snapshot({
  HabitStatus status = HabitStatus.active,
  List<HabitScheduleVersion>? schedules,
  List<HabitPause> pauses = const [],
  List<HabitRecord> records = const [],
}) => ReminderEligibilitySnapshot(
  habit: Habit(
    id: 'habit-1',
    name: 'Exercise',
    recordType: RecordType.boolean,
    unit: 'done',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: status,
    startsOn: _date('2026-08-03'),
    createdAtUtc: DateTime.utc(2026, 8, 1),
    updatedAtUtc: DateTime.utc(2026, 8, 1),
  ),
  scheduleVersions: schedules ?? [_weekdays('daily', '2026-08-03', 0x7f)],
  pauses: pauses,
  records: records,
);

HabitScheduleVersion _weekdays(String id, String from, int mask) =>
    HabitScheduleVersion(
      id: id,
      habitId: 'habit-1',
      kind: ScheduleKind.weekdays,
      weekdaysMask: mask,
      weeklyTargetDays: _bits(mask),
      dailyTargetValueMilli: 1000,
      effectiveFrom: _date(from),
      effectiveUntil: id == 'old' ? _date('2026-08-10') : null,
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );

HabitScheduleVersion _quota(String id, String from, int target) =>
    HabitScheduleVersion(
      id: id,
      habitId: 'habit-1',
      kind: ScheduleKind.weeklyQuota,
      weekdaysMask: 0,
      weeklyTargetDays: target,
      dailyTargetValueMilli: 1000,
      effectiveFrom: _date(from),
      effectiveUntil: id == 'quota-a' ? _date('2026-08-10') : null,
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );

HabitPause _pause(String from, String to) => HabitPause(
  id: 'pause-$from',
  habitId: 'habit-1',
  startsOn: _date(from),
  endsOn: _date(to),
  createdAtUtc: DateTime.utc(2026, 8, 1),
);

HabitRecord _record(String date, bool complete) => HabitRecord(
  habitId: 'habit-1',
  businessDate: _date(date),
  valueMilli: complete ? 1000 : 0,
  isComplete: complete,
  timezoneId: 'Asia/Shanghai',
  utcOffsetMinutes: 480,
  createdAtUtc: DateTime.utc(2026, 8, 1),
  updatedAtUtc: DateTime.utc(2026, 8, 1),
  writeSource: WriteSource.app,
);

int _bits(int value) => value.toRadixString(2).replaceAll('0', '').length;
BusinessDate _date(String value) => BusinessDate.parse(value);
