import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('record mutation emits the closed natural and owner key set once', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final date = BusinessDate.parse('2026-08-31');

    invalidator.recordCommitted(
      habitId: 'h1',
      date: date,
      scheduleKind: ScheduleKind.weeklyQuota,
    );

    expect(emitted.toSet(), {
      CalendarMonthKey(2026, 8),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: date,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: date,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.week,
        anchorBusinessDate: date,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.month,
        anchorBusinessDate: date,
      ),
      const HabitLifetimeKey('h1'),
    });
    expect(emitted, hasLength(emitted.toSet().length));
    expect(target.records, [
      (habitId: 'h1', date: date, scheduleKind: ScheduleKind.weeklyQuota),
    ]);
  });

  test(
    'quota Tuesday invalidates its Monday owner month without weekday spill',
    () {
      final target = _InvalidationTargetFake();
      final emitted = <Object>[];
      final invalidator = DefaultHabitProjectionInvalidator(
        target: target,
        onInvalidate: emitted.add,
      );
      final date = BusinessDate.parse('2026-09-01');
      final august = StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: BusinessDate.parse('2026-08-31'),
      );
      final september = StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: date,
      );

      invalidator.recordCommitted(
        habitId: 'h1',
        date: date,
        scheduleKind: ScheduleKind.weeklyQuota,
      );
      expect(emitted, contains(august));
      expect(emitted, isNot(contains(september)));
      expect(emitted, contains(CalendarMonthKey(2026, 9)));
      expect(emitted, isNot(contains(CalendarMonthKey(2026, 8))));

      emitted.clear();
      invalidator.recordCommitted(
        habitId: 'h1',
        date: date,
        scheduleKind: ScheduleKind.weekdays,
      );
      expect(emitted, isNot(contains(august)));
      expect(emitted, contains(september));
      expect(emitted, isNot(contains(CalendarMonthKey(2026, 8))));

      emitted.clear();
      invalidator.recordCommitted(
        habitId: 'h1',
        date: date,
        scheduleKind: null,
      );
      expect(emitted, contains(CalendarMonthKey(2026, 9)));
      expect(emitted, contains(september));
      expect(emitted, isNot(contains(august)));
    },
  );

  test('calendar month keys reject invalid and overflowing ranges', () {
    expect(() => CalendarMonthKey(2026, 0), throwsArgumentError);
    expect(() => CalendarMonthKey(2026, 13), throwsArgumentError);
    expect(() => CalendarMonthKey(9999, 12), throwsArgumentError);
  });

  test('a Tuesday schedule change invalidates its observed owner month', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final boundary = BusinessDate.parse('2026-09-01');
    final augustPeriod = StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: BusinessDate.parse('2026-08-01'),
    );
    final augustCalendar = CalendarMonthKey(2026, 8);
    final augustTrend = HabitTrendKey(
      habitId: 'h1',
      period: StatisticsPeriod.month,
      anchorBusinessDate: BusinessDate.parse('2026-08-01'),
    );
    for (final key in [augustPeriod, augustCalendar, augustTrend]) {
      invalidator.observe(key);
    }

    invalidator.scheduleCommitted(habitId: 'h1', effectiveFrom: boundary);

    expect(emitted, contains(augustPeriod));
    expect(emitted, isNot(contains(augustCalendar)));
    expect(emitted, isNot(contains(augustTrend)));
    expect(target.from, [(habitId: 'h1', from: boundary)]);
  });

  test('shared observation remains active until its last owner leaves', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final october = StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: BusinessDate.parse('2026-10-01'),
    );
    final boundary = BusinessDate.parse('2026-09-01');

    invalidator.observe(october);
    invalidator.observe(october);
    invalidator.unobserve(october);
    invalidator.scheduleCommitted(habitId: 'h1', effectiveFrom: boundary);
    expect(emitted, contains(october));

    emitted.clear();
    invalidator.unobserve(october);
    invalidator.scheduleCommitted(habitId: 'h1', effectiveFrom: boundary);
    expect(emitted, isNot(contains(october)));
  });

  test('closing an open pause invalidates the exact future observed set', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final august = BusinessDate.parse('2026-08-10');
    final september = BusinessDate.parse('2026-09-10');
    final october = BusinessDate.parse('2026-10-10');
    final observed = <Object>[
      for (final date in [august, september, october]) ...[
        CalendarMonthKey(date.year, date.month),
        StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: date,
        ),
        HabitTrendKey(
          habitId: 'h1',
          period: StatisticsPeriod.month,
          anchorBusinessDate: date,
        ),
      ],
      HabitTrendKey(
        habitId: 'other',
        period: StatisticsPeriod.month,
        anchorBusinessDate: october,
      ),
      const HabitLifetimeKey('h1'),
    ];
    for (final key in observed) {
      invalidator.observe(key);
    }
    final commit = PauseProjectionCommit(
      habitId: 'h1',
      startsOn: BusinessDate.parse('2026-08-15'),
      previousEndsOn: null,
      currentEndsOn: BusinessDate.parse('2026-09-01'),
    );

    invalidator.pauseCommitted(commit);

    final projectionFrom = BusinessDate.parse('2026-09-02');
    expect(emitted.toSet(), {
      CalendarMonthKey(2026, 9),
      CalendarMonthKey(2026, 10),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: projectionFrom,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: august,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: september,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: october,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.week,
        anchorBusinessDate: projectionFrom,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.month,
        anchorBusinessDate: september,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.month,
        anchorBusinessDate: october,
      ),
      const HabitLifetimeKey('h1'),
    });
    expect(target.pauses, [commit]);
  });

  test(
    'schedule and pause mutations filter observed keys by range and habit',
    () {
      final target = _InvalidationTargetFake();
      final emitted = <Object>[];
      final invalidator = DefaultHabitProjectionInvalidator(
        target: target,
        onInvalidate: emitted.add,
      );
      final july = BusinessDate.parse('2026-07-10');
      final august = BusinessDate.parse('2026-08-10');
      final september = BusinessDate.parse('2026-09-10');
      final observed = <Object>[
        CalendarMonthKey(2026, 7),
        CalendarMonthKey(2026, 8),
        CalendarMonthKey(2026, 9),
        StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: july,
        ),
        StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: august,
        ),
        StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: september,
        ),
        HabitTrendKey(
          habitId: 'h1',
          period: StatisticsPeriod.month,
          anchorBusinessDate: july,
        ),
        HabitTrendKey(
          habitId: 'h1',
          period: StatisticsPeriod.month,
          anchorBusinessDate: august,
        ),
        HabitTrendKey(
          habitId: 'h1',
          period: StatisticsPeriod.month,
          anchorBusinessDate: september,
        ),
        HabitTrendKey(
          habitId: 'other',
          period: StatisticsPeriod.month,
          anchorBusinessDate: september,
        ),
        const HabitLifetimeKey('h1'),
      ];
      for (final key in observed) {
        invalidator.observe(key);
      }

      invalidator.scheduleCommitted(
        habitId: 'h1',
        effectiveFrom: BusinessDate.parse('2026-08-15'),
      );

      expect(emitted, contains(CalendarMonthKey(2026, 8)));
      expect(emitted, contains(CalendarMonthKey(2026, 9)));
      expect(emitted, isNot(contains(CalendarMonthKey(2026, 7))));
      expect(
        emitted,
        isNot(
          contains(
            HabitTrendKey(
              habitId: 'other',
              period: StatisticsPeriod.month,
              anchorBusinessDate: september,
            ),
          ),
        ),
      );
      expect(target.from, [
        (habitId: 'h1', from: BusinessDate.parse('2026-08-15')),
      ]);

      emitted.clear();
      invalidator.pauseCommitted(
        PauseProjectionCommit(
          habitId: 'h1',
          startsOn: BusinessDate.parse('2026-08-20'),
          previousEndsOn: null,
          currentEndsOn: null,
        ),
      );
      expect(emitted, contains(CalendarMonthKey(2026, 8)));
      expect(emitted, contains(CalendarMonthKey(2026, 9)));
      expect(emitted, isNot(contains(CalendarMonthKey(2026, 7))));
      expect(target.pauses, [
        PauseProjectionCommit(
          habitId: 'h1',
          startsOn: BusinessDate.parse('2026-08-20'),
          previousEndsOn: null,
          currentEndsOn: null,
        ),
      ]);
    },
  );

  test('delete and external resume touch only observed related keys', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final august = BusinessDate.parse('2026-08-20');
    final keys = <Object>[
      CalendarMonthKey(2026, 8),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: august,
      ),
      HabitTrendKey(
        habitId: 'h1',
        period: StatisticsPeriod.month,
        anchorBusinessDate: august,
      ),
      HabitTrendKey(
        habitId: 'h2',
        period: StatisticsPeriod.month,
        anchorBusinessDate: august,
      ),
      const HabitLifetimeKey('h1'),
      const HabitLifetimeKey('h2'),
    ];
    for (final key in keys) {
      invalidator.observe(key);
    }

    invalidator.habitDeleted('h1');
    expect(emitted, contains(const HabitLifetimeKey('h1')));
    expect(emitted, isNot(contains(const HabitLifetimeKey('h2'))));
    expect(target.disposed, ['h1']);

    emitted.clear();
    invalidator.externalCurrentPeriodChanged(august);
    expect(emitted, contains(CalendarMonthKey(2026, 8)));
    expect(emitted, contains(const HabitLifetimeKey('h2')));
    expect(target.external, [august]);
  });

  test('external resume includes the previous quota-owner month', () {
    final target = _InvalidationTargetFake();
    final emitted = <Object>[];
    final invalidator = DefaultHabitProjectionInvalidator(
      target: target,
      onInvalidate: emitted.add,
    );
    final today = BusinessDate.parse('2026-09-01');

    invalidator.externalCurrentPeriodChanged(today);

    expect(
      emitted,
      contains(
        StatisticsPeriodKey(
          period: StatisticsPeriod.month,
          anchorBusinessDate: BusinessDate.parse('2026-08-31'),
        ),
      ),
    );
    expect(emitted, contains(CalendarMonthKey(2026, 9)));
    expect(emitted, isNot(contains(CalendarMonthKey(2026, 8))));
    expect(target.external, [today]);
  });
}

final class _InvalidationTargetFake implements HabitSegmentInvalidationTarget {
  final records =
      <({String habitId, BusinessDate date, ScheduleKind? scheduleKind})>[];
  final from = <({String habitId, BusinessDate from})>[];
  final pauses = <PauseProjectionCommit>[];
  final disposed = <String>[];
  final external = <BusinessDate>[];

  @override
  void invalidateRecord({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  }) {
    records.add((habitId: habitId, date: date, scheduleKind: scheduleKind));
  }

  @override
  void invalidateFrom({
    required String habitId,
    required BusinessDate fromInclusive,
  }) {
    from.add((habitId: habitId, from: fromInclusive));
  }

  @override
  void invalidatePause(PauseProjectionCommit commit) => pauses.add(commit);

  @override
  void disposeHabit(String habitId) => disposed.add(habitId);

  @override
  void invalidateExternalCurrentPeriod(BusinessDate today) {
    external.add(today);
  }
}
