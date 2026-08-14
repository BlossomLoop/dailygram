import 'dart:collection';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';

enum ProjectionMutation {
  record,
  schedule,
  pause,
  archiveRestore,
  delete,
  externalResume,
}

final class CalendarMonthKey {
  factory CalendarMonthKey(int year, int month) {
    try {
      final candidate = CalendarMonthKey._(year, month);
      candidate.fromInclusive;
      candidate.toInclusive;
      return candidate;
    } on ArgumentError {
      throw ArgumentError.value(
        (year: year, month: month),
        'year/month',
        'The complete calendar month must fit within BusinessDate.',
      );
    }
  }

  const CalendarMonthKey._(this.year, this.month);

  final int year;
  final int month;

  BusinessDate get fromInclusive => BusinessDate(year, month, 1);

  BusinessDate get toInclusive => month == 12
      ? BusinessDate(year + 1, 1, 1).addDays(-1)
      : BusinessDate(year, month + 1, 1).addDays(-1);

  @override
  bool operator ==(Object other) =>
      other is CalendarMonthKey && year == other.year && month == other.month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => '$year-${month.toString().padLeft(2, '0')}';
}

final class HabitTrendKey {
  HabitTrendKey({
    required this.habitId,
    required StatisticsPeriod period,
    required BusinessDate anchorBusinessDate,
  }) : periodKey = StatisticsPeriodKey(
         period: period,
         anchorBusinessDate: anchorBusinessDate,
       );

  final String habitId;
  final StatisticsPeriodKey periodKey;

  StatisticsPeriod get period => periodKey.period;
  BusinessDate get anchorBusinessDate => periodKey.anchorBusinessDate;

  @override
  bool operator ==(Object other) =>
      other is HabitTrendKey &&
      habitId == other.habitId &&
      periodKey == other.periodKey;

  @override
  int get hashCode => Object.hash(habitId, periodKey);
}

final class HabitLifetimeKey {
  const HabitLifetimeKey(this.habitId);

  final String habitId;

  @override
  bool operator ==(Object other) =>
      other is HabitLifetimeKey && habitId == other.habitId;

  @override
  int get hashCode => habitId.hashCode;
}

abstract interface class HabitSegmentInvalidationTarget {
  void invalidateRecord({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  });

  void invalidateFrom({
    required String habitId,
    required BusinessDate fromInclusive,
  });

  void invalidatePause(PauseProjectionCommit commit);

  void disposeHabit(String habitId);

  void invalidateExternalCurrentPeriod(BusinessDate today);
}

abstract interface class HabitProjectionInvalidator {
  void observe(Object key);
  void unobserve(Object key);

  void recordCommitted({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  });

  void scheduleCommitted({
    required String habitId,
    required BusinessDate effectiveFrom,
  });

  void pauseCommitted(PauseProjectionCommit commit);

  void lifecycleCommitted({
    required String habitId,
    required BusinessDate from,
  });

  void habitDeleted(String habitId);
  void externalCurrentPeriodChanged(BusinessDate today);
}

final class DefaultHabitProjectionInvalidator
    implements HabitProjectionInvalidator {
  DefaultHabitProjectionInvalidator({
    required this.target,
    required this.onInvalidate,
  });

  final HabitSegmentInvalidationTarget target;
  final void Function(Object key) onInvalidate;
  final Map<Object, int> _observationCounts = <Object, int>{};

  Iterable<Object> get _observed => _observationCounts.keys;

  @override
  void observe(Object key) {
    _observationCounts.update(key, (count) => count + 1, ifAbsent: () => 1);
  }

  @override
  void unobserve(Object key) {
    final count = _observationCounts[key];
    if (count == null) return;
    if (count == 1) {
      _observationCounts.remove(key);
    } else {
      _observationCounts[key] = count - 1;
    }
  }

  @override
  void recordCommitted({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  }) {
    target.invalidateRecord(
      habitId: habitId,
      date: date,
      scheduleKind: scheduleKind,
    );
    _emit(
      _recordKeys(habitId: habitId, date: date, scheduleKind: scheduleKind),
    );
  }

  @override
  void scheduleCommitted({
    required String habitId,
    required BusinessDate effectiveFrom,
  }) {
    target.invalidateFrom(habitId: habitId, fromInclusive: effectiveFrom);
    _emit({
      ..._directKeys(habitId: habitId, date: effectiveFrom),
      _ownerMonthPeriod(effectiveFrom),
      ..._observed.where(
        (key) =>
            _belongsToHabitOrAggregate(key, habitId) &&
            _keyEndsOnOrAfter(key, effectiveFrom),
      ),
    });
  }

  @override
  void pauseCommitted(PauseProjectionCommit commit) {
    target.invalidatePause(commit);
    final from = commit.currentEndsOn?.addDays(1) ?? commit.startsOn;
    final result = <Object>{
      ..._directKeys(habitId: commit.habitId, date: from),
      _ownerMonthPeriod(from),
      HabitLifetimeKey(commit.habitId),
    };
    result.addAll(
      _observed.where(
        (key) =>
            _belongsToHabitOrAggregate(key, commit.habitId) &&
            _keyEndsOnOrAfter(key, from),
      ),
    );
    _emit(result);
  }

  @override
  void lifecycleCommitted({
    required String habitId,
    required BusinessDate from,
  }) {
    target.invalidateFrom(habitId: habitId, fromInclusive: from);
    _emit({
      ..._directKeys(habitId: habitId, date: from),
      ..._observed.where(
        (key) =>
            _belongsToHabitOrAggregate(key, habitId) &&
            _keyEndsOnOrAfter(key, from),
      ),
    });
  }

  @override
  void habitDeleted(String habitId) {
    target.disposeHabit(habitId);
    _emit(
      _observed.where(
        (key) =>
            key is CalendarMonthKey ||
            key is StatisticsPeriodKey ||
            key is HabitTrendKey && key.habitId == habitId ||
            key is HabitLifetimeKey && key.habitId == habitId,
      ),
    );
  }

  @override
  void externalCurrentPeriodChanged(BusinessDate today) {
    target.invalidateExternalCurrentPeriod(today);
    _emit({
      CalendarMonthKey(today.year, today.month),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: today,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: today,
      ),
      _ownerMonthPeriod(today),
      ..._observed.where(
        (key) =>
            key is HabitLifetimeKey ||
            key is HabitTrendKey && _periodContains(key.periodKey, today),
      ),
    });
  }

  Set<Object> _recordKeys({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  }) {
    final periodAnchor = scheduleKind == ScheduleKind.weeklyQuota
        ? date.addDays(1 - date.weekday)
        : date;
    return {
      CalendarMonthKey(date.year, date.month),
      StatisticsPeriodKey(
        period: StatisticsPeriod.week,
        anchorBusinessDate: date,
      ),
      StatisticsPeriodKey(
        period: StatisticsPeriod.month,
        anchorBusinessDate: periodAnchor,
      ),
      HabitTrendKey(
        habitId: habitId,
        period: StatisticsPeriod.week,
        anchorBusinessDate: date,
      ),
      HabitTrendKey(
        habitId: habitId,
        period: StatisticsPeriod.month,
        anchorBusinessDate: date,
      ),
      HabitLifetimeKey(habitId),
    };
  }

  Set<Object> _directKeys({
    required String habitId,
    required BusinessDate date,
  }) => {
    CalendarMonthKey(date.year, date.month),
    StatisticsPeriodKey(
      period: StatisticsPeriod.week,
      anchorBusinessDate: date,
    ),
    StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: date,
    ),
    HabitTrendKey(
      habitId: habitId,
      period: StatisticsPeriod.week,
      anchorBusinessDate: date,
    ),
    HabitTrendKey(
      habitId: habitId,
      period: StatisticsPeriod.month,
      anchorBusinessDate: date,
    ),
    HabitLifetimeKey(habitId),
  };

  bool _belongsToHabitOrAggregate(Object key, String habitId) =>
      key is CalendarMonthKey ||
      key is StatisticsPeriodKey ||
      key is HabitTrendKey && key.habitId == habitId ||
      key is HabitLifetimeKey && key.habitId == habitId;

  bool _keyEndsOnOrAfter(Object key, BusinessDate boundary) {
    final range = _rangeOf(key);
    return range == null || range.to >= boundary;
  }

  StatisticsPeriodKey _ownerMonthPeriod(BusinessDate date) {
    final weekStart = date.addDays(1 - date.weekday);
    return StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: weekStart,
    );
  }

  ({BusinessDate from, BusinessDate to})? _rangeOf(Object key) {
    return switch (key) {
      CalendarMonthKey() => (from: key.fromInclusive, to: key.toInclusive),
      StatisticsPeriodKey() => (
        from: key.projectionFromInclusive,
        to: key.projectionToInclusive,
      ),
      HabitTrendKey() => (
        from: key.periodKey.naturalFromInclusive,
        to: key.periodKey.naturalToInclusive,
      ),
      HabitLifetimeKey() => null,
      _ => null,
    };
  }

  bool _periodContains(StatisticsPeriodKey key, BusinessDate date) =>
      key.naturalFromInclusive <= date && key.naturalToInclusive >= date;

  void _emit(Iterable<Object> keys) {
    for (final key in LinkedHashSet<Object>.of(keys)) {
      onInvalidate(key);
    }
  }
}
