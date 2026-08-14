import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/continuity_calculator.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = ContinuityCalculator();

  test('returns zero continuity for empty input', () {
    final through = _date('2026-08-03');

    final weekdays = calculator.calculateWeekdays(
      requirements: const [],
      throughInclusive: through,
      openBusinessDate: through,
    );
    final quota = calculator.calculateWeeklyQuota(
      requirements: const [],
      throughInclusive: through,
    );

    expect(weekdays.currentRequiredDayStreak, 0);
    expect(weekdays.longestRequiredDayStreak, 0);
    expect(quota.currentAchievedWeekStreak, 0);
    expect(quota.longestAchievedWeekStreak, 0);
  });

  test(
    'weekdays counts required days and skips paused or off-schedule days',
    () {
      final input = <DailyRequirement>[
        _weekday('2026-08-03', complete: true),
        _weekday('2026-08-04', source: DailyRequirementSource.offSchedule),
        _weekday('2026-08-05', complete: true),
        _weekday('2026-08-06', source: DailyRequirementSource.paused),
        _weekday('2026-08-07', complete: true),
        _weekday('2026-08-10'),
        _weekday('2026-08-12', complete: true),
        _weekday('2026-08-14', complete: true),
        _weekday('2026-08-17', complete: true),
      ];

      final result = calculator.calculateWeekdays(
        requirements: input,
        throughInclusive: _date('2026-08-14'),
        openBusinessDate: _date('2026-08-14'),
      );

      expect(result.currentRequiredDayStreak, 2);
      expect(result.longestRequiredDayStreak, 3);
    },
  );

  test('weekdays treats an explicit incomplete record as a failure', () {
    final result = calculator.calculateWeekdays(
      requirements: [
        _weekday('2026-08-03', complete: true),
        _weekday('2026-08-05', complete: false),
        _weekday('2026-08-07', complete: true),
      ],
      throughInclusive: _date('2026-08-07'),
      openBusinessDate: _date('2026-08-07'),
    );

    expect(result.currentRequiredDayStreak, 1);
    expect(result.longestRequiredDayStreak, 1);
  });

  test('an incomplete open business date preserves yesterday streak', () {
    final today = _date('2026-08-07');
    final requirements = [
      _weekday('2026-08-03', complete: true),
      _weekday('2026-08-04', complete: true),
      _weekday('2026-08-05', complete: true),
      _weekday('2026-08-06', complete: true),
      _weekday('2026-08-07'),
    ];

    final result = calculator.calculateWeekdays(
      requirements: requirements,
      throughInclusive: today,
      openBusinessDate: today,
    );

    expect(result.currentRequiredDayStreak, 4);
    expect(result.longestRequiredDayStreak, 4);
  });

  test('a completed open business date extends the streak immediately', () {
    final today = _date('2026-08-07');
    final result = calculator.calculateWeekdays(
      requirements: [
        _weekday('2026-08-03', complete: true),
        _weekday('2026-08-04', complete: true),
        _weekday('2026-08-05', complete: true),
        _weekday('2026-08-06', complete: true),
        _weekday('2026-08-07', complete: true),
      ],
      throughInclusive: today,
      openBusinessDate: today,
    );

    expect(result.currentRequiredDayStreak, 5);
    expect(result.longestRequiredDayStreak, 5);
  });

  test('switching to quota breaks a weekday continuity segment', () {
    final result = calculator.calculateWeekdays(
      requirements: [
        _weekday('2026-08-03', complete: true),
        _quotaDay('2026-08-10', complete: true),
        _weekday('2026-08-17', complete: true),
      ],
      throughInclusive: _date('2026-08-17'),
      openBusinessDate: _date('2026-08-17'),
    );

    expect(result.currentRequiredDayStreak, 1);
    expect(result.longestRequiredDayStreak, 1);
  });

  test('quota counts achieved weeks, skips pauses, and resets on misses', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek('2026-06-29', target: 2, completed: const {1, 2}),
        ..._quotaWeek('2026-07-06', paused: _allWeekdays),
        ..._quotaWeek('2026-07-13', target: 3, completed: const {1, 2, 3}),
        ..._quotaWeek('2026-07-20', target: 3, completed: const {1, 2}),
        ..._quotaWeek('2026-07-27', target: 1, completed: const {7}),
      ],
      throughInclusive: _date('2026-08-10'),
    );

    expect(result.currentAchievedWeekStreak, 1);
    expect(result.longestAchievedWeekStreak, 2);
  });

  test('a provisional quota week neither increments nor breaks continuity', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek('2026-07-27', target: 2, completed: const {1, 2}),
        ..._quotaWeek('2026-08-03', target: 7, completed: const {}),
      ],
      throughInclusive: _date('2026-08-05'),
    );

    expect(result.currentAchievedWeekStreak, 1);
    expect(result.longestAchievedWeekStreak, 1);
  });

  test('historical quota target changes preserve weekly continuity', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek(
          '2025-12-29',
          scheduleId: 'quota-two',
          target: 2,
          completed: const {6, 7},
        ),
        ..._quotaWeek(
          '2026-01-05',
          scheduleId: 'quota-four',
          target: 4,
          completed: const {1, 2, 3, 4},
        ),
      ],
      throughInclusive: _date('2026-01-19'),
    );

    expect(result.currentAchievedWeekStreak, 2);
    expect(result.longestAchievedWeekStreak, 2);
  });

  test('a weekdays week between quota periods breaks weekly continuity', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek('2026-07-13', target: 1, completed: const {1}),
        ..._weekdaysWeek('2026-07-20'),
        ..._quotaWeek('2026-07-27', target: 1, completed: const {1}),
      ],
      throughInclusive: _date('2026-08-10'),
    );

    expect(result.currentAchievedWeekStreak, 1);
    expect(result.longestAchievedWeekStreak, 1);
  });

  test('a trailing weekdays period clears the current quota streak', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek('2026-07-13', target: 1, completed: const {1}),
        ..._weekdaysWeek('2026-07-20'),
      ],
      throughInclusive: _date('2026-07-27'),
    );

    expect(result.currentAchievedWeekStreak, 0);
    expect(result.longestAchievedWeekStreak, 1);
  });

  test('fully future quota weeks do not change the current streak', () {
    final result = calculator.calculateWeeklyQuota(
      requirements: [
        ..._quotaWeek('2026-07-27', target: 1, completed: const {1}),
        ..._quotaWeek('2026-08-17', target: 1, completed: const {1}),
      ],
      throughInclusive: _date('2026-08-05'),
    );

    expect(result.currentAchievedWeekStreak, 1);
    expect(result.longestAchievedWeekStreak, 1);
  });

  test('both calculations reject duplicate dates and multiple habits', () {
    final valid = _weekday('2026-08-03', complete: true);
    final duplicate = _weekday('2026-08-03', complete: true);
    final otherHabit = _weekday(
      '2026-08-05',
      habitId: 'habit-2',
      complete: true,
    );

    for (final calculate in <void Function(List<DailyRequirement>)>[
      (input) => calculator.calculateWeekdays(
        requirements: input,
        throughInclusive: _date('2026-08-10'),
        openBusinessDate: _date('2026-08-10'),
      ),
      (input) => calculator.calculateWeeklyQuota(
        requirements: input,
        throughInclusive: _date('2026-08-10'),
      ),
    ]) {
      expect(() => calculate([valid, duplicate]), throwsStateError);
      expect(() => calculate([valid, otherHabit]), throwsStateError);
    }
  });

  test('calculations do not reorder or mutate input', () {
    final input = <DailyRequirement>[
      _weekday('2026-08-07', complete: true),
      _weekday('2026-08-03', complete: true),
      _weekday('2026-08-05', complete: true),
    ];
    final snapshot = List<DailyRequirement>.of(input);

    calculator.calculateWeekdays(
      requirements: input,
      throughInclusive: _date('2026-08-07'),
      openBusinessDate: _date('2026-08-07'),
    );

    expect(input, snapshot);
  });
}

const _allWeekdays = {1, 2, 3, 4, 5, 6, 7};

List<DailyRequirement> _quotaWeek(
  String monday, {
  String habitId = 'habit-1',
  String scheduleId = 'quota-1',
  int target = 4,
  Set<int> completed = const {},
  Set<int> paused = const {},
}) {
  final startsOn = _date(monday);
  return [
    for (var weekday = 1; weekday <= 7; weekday++)
      _quotaDay(
        startsOn.addDays(weekday - 1).toString(),
        habitId: habitId,
        scheduleId: scheduleId,
        target: target,
        complete: completed.contains(weekday),
        paused: paused.contains(weekday),
      ),
  ];
}

List<DailyRequirement> _weekdaysWeek(String monday) {
  final startsOn = _date(monday);
  return [
    for (var offset = 0; offset < 7; offset++)
      _weekday(
        startsOn.addDays(offset).toString(),
        source: offset < 5
            ? DailyRequirementSource.scheduled
            : DailyRequirementSource.offSchedule,
        complete: offset < 5,
      ),
  ];
}

DailyRequirement _weekday(
  String date, {
  String habitId = 'habit-1',
  bool? complete,
  DailyRequirementSource source = DailyRequirementSource.scheduled,
}) {
  final businessDate = _date(date);
  final eligible = source == DailyRequirementSource.scheduled;
  return DailyRequirement(
    habitId: habitId,
    businessDate: businessDate,
    scheduleId: 'weekdays-1',
    scheduleKind: ScheduleKind.weekdays,
    weeklyTargetDays: 3,
    dailyTargetValueMilli: 1000,
    eligibleForProgress: eligible,
    required: eligible,
    source: source,
    record: complete == null
        ? null
        : _record(businessDate, habitId: habitId, complete: complete),
  );
}

DailyRequirement _quotaDay(
  String date, {
  String habitId = 'habit-1',
  String scheduleId = 'quota-1',
  int target = 4,
  bool complete = false,
  bool paused = false,
}) {
  final businessDate = _date(date);
  return DailyRequirement(
    habitId: habitId,
    businessDate: businessDate,
    scheduleId: scheduleId,
    scheduleKind: ScheduleKind.weeklyQuota,
    weeklyTargetDays: target,
    dailyTargetValueMilli: 1000,
    eligibleForProgress: !paused,
    required: false,
    source: paused
        ? DailyRequirementSource.paused
        : DailyRequirementSource.scheduled,
    record: complete
        ? _record(businessDate, habitId: habitId, complete: true)
        : null,
  );
}

HabitRecord _record(
  BusinessDate businessDate, {
  required String habitId,
  required bool complete,
}) {
  return HabitRecord(
    habitId: habitId,
    businessDate: businessDate,
    valueMilli: complete ? 1000 : 500,
    isComplete: complete,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026, 8, 1),
    updatedAtUtc: DateTime.utc(2026, 8, 1),
    writeSource: WriteSource.app,
  );
}

BusinessDate _date(String value) => BusinessDate.parse(value);
