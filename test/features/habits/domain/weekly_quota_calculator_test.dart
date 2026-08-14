import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = WeeklyQuotaCalculator();

  test('reports zero, below-target, exact, and over-target complete weeks', () {
    final results = calculator.calculate(
      requirements: [
        ..._quotaWeek(monday: '2026-06-29', completedDays: const {}),
        ..._quotaWeek(monday: '2026-07-06', completedDays: const {1, 2, 3}),
        ..._quotaWeek(monday: '2026-07-13', completedDays: const {1, 2, 3, 4}),
        ..._quotaWeek(
          monday: '2026-07-20',
          completedDays: const {1, 2, 3, 4, 5},
        ),
      ],
      asOf: _date('2026-08-03'),
    );

    expect(
      results
          .map(
            (week) =>
                (week.configuredTargetDays, week.completedDays, week.achieved),
          )
          .toList(),
      const [(4, 0, false), (4, 3, false), (4, 4, true), (4, 5, true)],
    );
    expect(results.map((week) => week.status).toList(), const [
      WeeklyQuotaStatus.missed,
      WeeklyQuotaStatus.missed,
      WeeklyQuotaStatus.achieved,
      WeeklyQuotaStatus.achieved,
    ]);
    for (final week in results) {
      expect(week.availableDays, 7);
      expect(week.effectiveTargetDays, 4);
      expect(week.isCompleteWeek, isTrue);
      expect(week.provisional, isFalse);
      expect(week.skipped, isFalse);
    }
  });

  test('supports configured target extremes one and seven', () {
    final results = calculator.calculate(
      requirements: [
        ..._quotaWeek(
          monday: '2026-07-06',
          scheduleId: 'quota-one',
          targetDays: 1,
          completedDays: const {7},
        ),
        ..._quotaWeek(
          monday: '2026-07-13',
          scheduleId: 'quota-seven',
          targetDays: 7,
          completedDays: const {1, 2, 3, 4, 5, 6, 7},
        ),
      ],
      asOf: _date('2026-07-27'),
    );

    expect(
      results
          .map(
            (week) => (
              week.configuredTargetDays,
              week.effectiveTargetDays,
              week.completedDays,
              week.achieved,
            ),
          )
          .toList(),
      const [(1, 1, 1, true), (7, 7, 7, true)],
    );
  });

  test('reduces the effective target to the number of available days', () {
    final result = calculator.calculate(
      requirements: _quotaWeek(
        targetDays: 7,
        pausedDays: const {2, 6},
        completedDays: const {1, 3, 4, 5, 7},
      ),
      asOf: _date('2026-08-10'),
    );

    expect(result, hasLength(1));
    expect(result.single.configuredTargetDays, 7);
    expect(result.single.availableDays, 5);
    expect(result.single.effectiveTargetDays, 5);
    expect(result.single.completedDays, 5);
    expect(result.single.achieved, isTrue);
    expect(result.single.skipped, isFalse);
  });

  test('marks a fully paused complete week as skipped without an outcome', () {
    final result = calculator.calculate(
      requirements: _quotaWeek(pausedDays: const {1, 2, 3, 4, 5, 6, 7}),
      asOf: _date('2026-08-10'),
    );

    expect(result.single.availableDays, 0);
    expect(result.single.effectiveTargetDays, 0);
    expect(result.single.completedDays, 0);
    expect(result.single.skipped, isTrue);
    expect(result.single.isCompleteWeek, isTrue);
    expect(result.single.provisional, isFalse);
    expect(result.single.achieved, isNull);
    expect(result.single.status, WeeklyQuotaStatus.skipped);
  });

  test(
    'keeps the current week provisional and ignores future completed records',
    () {
      final result = calculator.calculate(
        requirements: _quotaWeek(
          targetDays: 2,
          pausedDays: const {3},
          completedDays: const {1, 2, 4},
        ),
        asOf: _date('2026-08-04'),
      );

      expect(result.single.availableDays, 6);
      expect(result.single.effectiveTargetDays, 2);
      expect(result.single.completedDays, 2);
      expect(result.single.isCompleteWeek, isFalse);
      expect(result.single.provisional, isTrue);
      expect(result.single.skipped, isFalse);
      expect(result.single.achieved, isNull);
      expect(result.single.status, WeeklyQuotaStatus.provisional);
    },
  );

  test('a fully paused current week is provisional rather than skipped', () {
    final result = calculator.calculate(
      requirements: _quotaWeek(pausedDays: const {1, 2, 3, 4, 5, 6, 7}),
      asOf: _date('2026-08-05'),
    );

    expect(result.single.status, WeeklyQuotaStatus.provisional);
    expect(result.single.isCompleteWeek, isFalse);
    expect(result.single.provisional, isTrue);
    expect(result.single.skipped, isFalse);
    expect(result.single.achieved, isNull);
  });

  test('a week becomes complete only after its Sunday has ended', () {
    final requirements = _quotaWeek(targetDays: 1, completedDays: const {7});

    final onSunday = calculator.calculate(
      requirements: requirements,
      asOf: _date('2026-08-09'),
    );
    final onNextMonday = calculator.calculate(
      requirements: requirements,
      asOf: _date('2026-08-10'),
    );

    expect(onSunday.single.completedDays, 1);
    expect(onSunday.single.status, WeeklyQuotaStatus.provisional);
    expect(onSunday.single.provisional, isTrue);
    expect(onSunday.single.achieved, isNull);
    expect(onNextMonday.single.isCompleteWeek, isTrue);
    expect(onNextMonday.single.provisional, isFalse);
    expect(onNextMonday.single.status, WeeklyQuotaStatus.achieved);
    expect(onNextMonday.single.achieved, isTrue);
  });

  test('uses Monday keys across a year boundary and sorts unordered input', () {
    final input = [
      ..._quotaWeek(
        monday: '2026-01-05',
        scheduleId: 'quota-2026',
        completedDays: const {1, 2, 3, 4},
      ).reversed,
      ..._quotaWeek(
        monday: '2025-12-29',
        scheduleId: 'quota-2025',
        completedDays: const {4, 5, 6, 7},
      ).reversed,
    ];
    final snapshot = List<DailyRequirement>.of(input);

    final result = calculator.calculate(
      requirements: input,
      asOf: _date('2026-01-12'),
    );

    expect(result.map((week) => week.weekStartsOn).toList(), [
      _date('2025-12-29'),
      _date('2026-01-05'),
    ]);
    expect(result.map((week) => week.scheduleId).toList(), [
      'quota-2025',
      'quota-2026',
    ]);
    expect(input, snapshot);
    expect(() => result.clear(), throwsUnsupportedError);
  });

  test('ignores a complete pure weekdays week', () {
    final result = calculator.calculate(
      requirements: [
        ..._weekdaysWeek('2026-07-27'),
        ..._quotaWeek(scheduleId: 'quota-only'),
      ],
      asOf: _date('2026-08-10'),
    );

    expect(result, hasLength(1));
    expect(result.single.weekStartsOn, _date('2026-08-03'));
    expect(result.single.scheduleId, 'quota-only');
  });

  test('ignores a partial pure weekdays edge group', () {
    final result = calculator.calculate(
      requirements: [
        _weekdaysRequirement(_date('2026-08-02')),
        ..._quotaWeek(scheduleId: 'quota-only'),
      ],
      asOf: _date('2026-08-10'),
    );

    expect(result, hasLength(1));
    expect(result.single.weekStartsOn, _date('2026-08-03'));
    expect(result.single.scheduleId, 'quota-only');
  });

  test('rejects duplicate business dates in either input order', () {
    final week = _quotaWeek();

    for (final input in [
      [...week, week.first],
      [week.first, ...week],
    ]) {
      expect(
        () => calculator.calculate(
          requirements: input,
          asOf: _date('2026-08-10'),
        ),
        throwsStateError,
      );
    }
  });

  test('rejects requirements belonging to different habits', () {
    expect(
      () => calculator.calculate(
        requirements: [
          ..._quotaWeek(monday: '2026-07-20', habitId: 'habit-1'),
          ..._quotaWeek(monday: '2026-08-03', habitId: 'habit-2'),
        ],
        asOf: _date('2026-08-10'),
      ),
      throwsStateError,
    );
  });

  test('rejects a partial Monday-to-Sunday projection', () {
    expect(
      () => calculator.calculate(
        requirements: _quotaWeek().take(6).toList(),
        asOf: _date('2026-08-10'),
      ),
      throwsStateError,
    );
  });

  test('uses the first quota version and rejects conflicting targets', () {
    final scheduleConflict = _quotaWeek(
      scheduleIdsByDay: const {1: 'quota-old'},
    );
    final targetConflict = _quotaWeek(targetDaysByDay: const {1: 3});

    final result = calculator.calculate(
      requirements: scheduleConflict,
      asOf: _date('2026-08-10'),
    );
    expect(result.single.scheduleId, 'quota-old');
    expect(
      () => calculator.calculate(
        requirements: targetConflict,
        asOf: _date('2026-08-10'),
      ),
      throwsStateError,
    );
  });

  test('partitions a legacy mixed quota and weekdays week', () {
    final input = _quotaWeek();
    for (var index = 3; index < input.length; index++) {
      input[index] = _weekdaysRequirement(input[index].businessDate);
    }

    final result = calculator.calculate(
      requirements: input,
      asOf: _date('2026-08-10'),
    );

    expect(result, hasLength(1));
    expect(result.single.scheduleId, 'quota-1');
    expect(result.single.availableDays, 3);
    expect(result.single.effectiveTargetDays, 3);
    expect(result.single.completedDays, 0);
    expect(result.single.status, WeeklyQuotaStatus.missed);
  });

  test('mixed week rejects conflicting quota targets', () {
    final input = _quotaWeek(targetDaysByDay: const {3: 3});
    for (var index = 3; index < input.length; index++) {
      input[index] = _weekdaysRequirement(input[index].businessDate);
    }

    expect(
      () =>
          calculator.calculate(requirements: input, asOf: _date('2026-08-10')),
      throwsStateError,
    );
  });

  test('a fully lifecycle-excluded quota week is skipped', () {
    final input = _quotaWeek();
    for (var index = 0; index < input.length; index++) {
      final day = input[index];
      input[index] = DailyRequirement(
        habitId: day.habitId,
        businessDate: day.businessDate,
        scheduleId: day.scheduleId,
        scheduleKind: day.scheduleKind,
        weeklyTargetDays: day.weeklyTargetDays,
        dailyTargetValueMilli: day.dailyTargetValueMilli,
        eligibleForProgress: false,
        required: false,
        source: DailyRequirementSource.lifecycleExcluded,
        record: day.record,
      );
    }

    final result = calculator.calculate(
      requirements: input,
      asOf: _date('2026-08-10'),
    );

    expect(result.single.availableDays, 0);
    expect(result.single.status, WeeklyQuotaStatus.skipped);
  });

  test('rejects quota targets outside the one-to-seven invariant', () {
    for (final target in [0, 8]) {
      expect(
        () => calculator.calculate(
          requirements: _quotaWeek(targetDays: target),
          asOf: _date('2026-08-10'),
        ),
        throwsStateError,
      );
    }
  });

  test('returns an immutable empty result for empty input', () {
    final result = calculator.calculate(
      requirements: const [],
      asOf: _date('2026-08-10'),
    );

    expect(result, isEmpty);
    expect(() => result.clear(), throwsUnsupportedError);
  });
}

List<DailyRequirement> _quotaWeek({
  String monday = '2026-08-03',
  String habitId = 'habit-1',
  String scheduleId = 'quota-1',
  int targetDays = 4,
  Set<int> pausedDays = const {},
  Set<int> completedDays = const {},
  Map<int, String> scheduleIdsByDay = const {},
  Map<int, int> targetDaysByDay = const {},
}) {
  final weekStartsOn = _date(monday);
  return [
    for (var weekday = 1; weekday <= 7; weekday++)
      _quotaRequirement(
        date: weekStartsOn.addDays(weekday - 1),
        habitId: habitId,
        scheduleId: scheduleIdsByDay[weekday] ?? scheduleId,
        targetDays: targetDaysByDay[weekday] ?? targetDays,
        paused: pausedDays.contains(weekday),
        complete: completedDays.contains(weekday),
      ),
  ];
}

DailyRequirement _quotaRequirement({
  required BusinessDate date,
  String habitId = 'habit-1',
  required String scheduleId,
  required int targetDays,
  required bool paused,
  required bool complete,
  HabitRecord? record,
}) {
  return DailyRequirement(
    habitId: habitId,
    businessDate: date,
    scheduleId: scheduleId,
    scheduleKind: ScheduleKind.weeklyQuota,
    weeklyTargetDays: targetDays,
    dailyTargetValueMilli: 10000,
    eligibleForProgress: !paused,
    required: false,
    source: paused
        ? DailyRequirementSource.paused
        : DailyRequirementSource.scheduled,
    record:
        record ??
        (complete ? _record(date, habitId: habitId, isComplete: true) : null),
  );
}

DailyRequirement _weekdaysRequirement(
  BusinessDate date, {
  String habitId = 'habit-1',
}) {
  return DailyRequirement(
    habitId: habitId,
    businessDate: date,
    scheduleId: 'weekdays-1',
    scheduleKind: ScheduleKind.weekdays,
    weeklyTargetDays: 5,
    dailyTargetValueMilli: 10000,
    eligibleForProgress: true,
    required: true,
    source: DailyRequirementSource.scheduled,
    record: null,
  );
}

List<DailyRequirement> _weekdaysWeek(String monday) {
  final weekStartsOn = _date(monday);
  return [
    for (var offset = 0; offset < 7; offset++)
      _weekdaysRequirement(weekStartsOn.addDays(offset)),
  ];
}

HabitRecord _record(
  BusinessDate date, {
  String habitId = 'habit-1',
  required bool isComplete,
}) {
  return HabitRecord(
    habitId: habitId,
    businessDate: date,
    valueMilli: isComplete ? 10000 : 1000,
    isComplete: isComplete,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026, 8, 1),
    updatedAtUtc: DateTime.utc(2026, 8, 1),
    writeSource: WriteSource.app,
  );
}

BusinessDate _date(String value) => BusinessDate.parse(value);
