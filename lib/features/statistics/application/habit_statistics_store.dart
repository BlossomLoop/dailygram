import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/data/statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';

final class HabitStatisticsStore implements HabitSegmentInvalidationTarget {
  HabitStatisticsStore({
    StatisticsReadRepository? reader,
    StatisticsReadRepository Function()? readerFactory,
    this.requirementProjector = const DailyRequirementProjector(),
    this.quotaCalculator = const WeeklyQuotaCalculator(),
  }) : assert(reader != null || readerFactory != null),
       assert(reader == null || readerFactory == null),
       _readerFactory = readerFactory ?? (() => reader!);

  final StatisticsReadRepository Function() _readerFactory;
  final DailyRequirementProjector requirementProjector;
  final WeeklyQuotaCalculator quotaCalculator;
  final Map<String, Map<CalendarMonthKey, _HabitMonthSegment>> _segments = {};
  final Map<String, int> _requestedGeneration = {};
  final Map<String, int> _publishedGeneration = {};
  int _segmentBuildCount = 0;

  Future<HabitLifetimeStatistics?> loadHabitLifetime({
    required String habitId,
    required BusinessDate startsOn,
    required BusinessDate throughInclusive,
    required BusinessDate openBusinessDate,
  }) async {
    final generation = (_requestedGeneration[habitId] ?? 0) + 1;
    _requestedGeneration[habitId] = generation;
    if (throughInclusive < startsOn) {
      if (!_isCurrent(habitId, generation)) return null;
      _publishedGeneration[habitId] = generation;
      return HabitLifetimeStatistics(
        habitId: habitId,
        cumulativeAchievedHabitDays: 0,
        currentContinuity: 0,
        longestContinuity: 0,
        continuityUnit: ContinuityUnit.day,
      );
    }

    final local = Map<CalendarMonthKey, _HabitMonthSegment>.of(
      _segments[habitId] ?? const {},
    );
    final projectionStartsOn = startsOn.addDays(1 - startsOn.weekday);
    final required = _monthKeys(projectionStartsOn, throughInclusive);
    final missing = required
        .where((key) {
          final segment = local[key];
          if (segment == null) return true;
          final neededFrom = key.fromInclusive < projectionStartsOn
              ? projectionStartsOn
              : key.fromInclusive;
          final neededTo = key.toInclusive > throughInclusive
              ? throughInclusive
              : key.toInclusive;
          final expectedOpenBusinessDate =
              openBusinessDate >= neededFrom && openBusinessDate <= neededTo
              ? openBusinessDate
              : null;
          return segment.fromInclusive != neededFrom ||
              segment.toInclusive != neededTo ||
              segment.openBusinessDate != expectedOpenBusinessDate ||
              segment.lastClosedQuotaWeekStart !=
                  _lastClosedQuotaWeekStart(
                    key: key,
                    projectionStartsOn: projectionStartsOn,
                    throughInclusive: throughInclusive,
                  );
        })
        .toList(growable: false);

    if (missing.isNotEmpty) {
      final first = missing.first;
      final last = missing.last;
      final segmentFrom = first.fromInclusive < projectionStartsOn
          ? projectionStartsOn
          : first.fromInclusive;
      final segmentTo = last.toInclusive > throughInclusive
          ? throughInclusive
          : last.toInclusive;
      final quotaTail = segmentTo.addDays(7 - segmentTo.weekday);
      final queryTo = quotaTail < throughInclusive
          ? quotaTail
          : throughInclusive;
      final snapshot = await _readerFactory().loadHabitHistory(
        habitId: habitId,
        fromInclusive: segmentFrom,
        toInclusive: queryTo,
      );
      if (!_isCurrent(habitId, generation)) return null;
      final rebuilt = _buildSegments(
        snapshot: snapshot,
        habitId: habitId,
        startsOn: startsOn,
        projectionStartsOn: projectionStartsOn,
        throughInclusive: throughInclusive,
        openBusinessDate: openBusinessDate,
        keys: _monthKeys(segmentFrom, segmentTo),
      );
      local.addAll(rebuilt);
      _segmentBuildCount += rebuilt.length;
    }

    if (!_isCurrent(habitId, generation)) return null;
    final result = _foldSegments(
      habitId: habitId,
      segments: [for (final key in required) local[key]!],
    );
    if (!_isCurrent(habitId, generation)) return null;
    _segments[habitId] = local;
    _publishedGeneration[habitId] = generation;
    return result;
  }

  @override
  void invalidateRecord({
    required String habitId,
    required BusinessDate date,
    required ScheduleKind? scheduleKind,
  }) {
    _advanceGeneration(habitId);
    final owner = date.addDays(1 - date.weekday);
    final keys = {
      CalendarMonthKey(date.year, date.month),
      if (scheduleKind == ScheduleKind.weeklyQuota)
        CalendarMonthKey(owner.year, owner.month),
    };
    _segments[habitId]?.removeWhere((key, _) => keys.contains(key));
  }

  @override
  void invalidateFrom({
    required String habitId,
    required BusinessDate fromInclusive,
  }) {
    _advanceGeneration(habitId);
    final owner = fromInclusive.addDays(1 - fromInclusive.weekday);
    final boundary = CalendarMonthKey(owner.year, owner.month);
    _segments[habitId]?.removeWhere(
      (key, _) => _compareMonthKeys(key, boundary) >= 0,
    );
  }

  @override
  void invalidatePause(PauseProjectionCommit commit) {
    _advanceGeneration(commit.habitId);
    final changedFrom = _pauseChangedFrom(commit);
    final owner = changedFrom.addDays(1 - changedFrom.weekday);
    final boundary = CalendarMonthKey(owner.year, owner.month);
    _segments[commit.habitId]?.removeWhere(
      (key, _) => _compareMonthKeys(key, boundary) >= 0,
    );
  }

  @override
  void disposeHabit(String habitId) {
    _advanceGeneration(habitId);
    _segments.remove(habitId);
    _publishedGeneration.remove(habitId);
  }

  @override
  void invalidateExternalCurrentPeriod(BusinessDate today) {
    final owner = today.addDays(1 - today.weekday);
    final keys = {
      CalendarMonthKey(today.year, today.month),
      CalendarMonthKey(owner.year, owner.month),
    };
    for (final habitId in _requestedGeneration.keys.toList(growable: false)) {
      _advanceGeneration(habitId);
      _segments[habitId]?.removeWhere((key, _) => keys.contains(key));
    }
  }

  List<CalendarMonthKey> cachedMonthsForTests(String habitId) {
    final result = _segments[habitId]?.keys.toList() ?? <CalendarMonthKey>[];
    result.sort(_compareMonthKeys);
    return List<CalendarMonthKey>.unmodifiable(result);
  }

  int? publishedGenerationForTests(String habitId) =>
      _publishedGeneration[habitId];

  int get segmentBuildCountForTests => _segmentBuildCount;

  bool _isCurrent(String habitId, int generation) =>
      _requestedGeneration[habitId] == generation;

  void _advanceGeneration(String habitId) {
    _requestedGeneration[habitId] = (_requestedGeneration[habitId] ?? 0) + 1;
  }

  Map<CalendarMonthKey, _HabitMonthSegment> _buildSegments({
    required StatisticsSnapshot snapshot,
    required String habitId,
    required BusinessDate startsOn,
    required BusinessDate projectionStartsOn,
    required BusinessDate throughInclusive,
    required BusinessDate openBusinessDate,
    required List<CalendarMonthKey> keys,
  }) {
    snapshot.habits.singleWhere(
      (value) => value.id == habitId,
      orElse: () => throw StateError('Missing habit $habitId.'),
    );
    final requirements = requirementProjector.project(
      habitId: habitId,
      habitStartsOn: startsOn,
      from: snapshot.coveredFromInclusive,
      to: snapshot.coveredToInclusive,
      scheduleVersions: snapshot.schedules,
      pauses: snapshot.pauses,
      records: snapshot.records,
    );
    final byDate = {
      for (final requirement in requirements)
        requirement.businessDate: requirement,
    };
    return {
      for (final key in keys)
        key: _buildSegment(
          key: key,
          projectionStartsOn: projectionStartsOn,
          throughInclusive: throughInclusive,
          openBusinessDate: openBusinessDate,
          byDate: byDate,
        ),
    };
  }

  _HabitMonthSegment _buildSegment({
    required CalendarMonthKey key,
    required BusinessDate projectionStartsOn,
    required BusinessDate throughInclusive,
    required BusinessDate openBusinessDate,
    required Map<BusinessDate, DailyRequirement> byDate,
  }) {
    final from = key.fromInclusive < projectionStartsOn
        ? projectionStartsOn
        : key.fromInclusive;
    final to = key.toInclusive > throughInclusive
        ? throughInclusive
        : key.toInclusive;
    final natural = <DailyRequirement>[];
    var date = from;
    while (true) {
      final requirement = byDate[date];
      if (requirement == null) {
        throw StateError('Missing requirement for $date.');
      }
      natural.add(requirement);
      if (date == to) break;
      date = date.addDays(1);
    }

    final completedHabitDays = natural
        .where(
          (value) =>
              value.eligibleForProgress && value.record?.isComplete == true,
        )
        .length;
    final weekdayEvents = natural.map((requirement) {
      if (requirement.scheduleKind != ScheduleKind.weekdays) {
        return _StreakEvent.breaker;
      }
      if (!requirement.required ||
          requirement.businessDate == openBusinessDate &&
              requirement.record?.isComplete != true) {
        return _StreakEvent.neutral;
      }
      return requirement.record?.isComplete == true
          ? _StreakEvent.success
          : _StreakEvent.breaker;
    });

    final quotaEvents = <_StreakEvent>[];
    var weekStart = key.fromInclusive.addDays(1 - key.fromInclusive.weekday);
    if (weekStart < key.fromInclusive) weekStart = weekStart.addDays(7);
    while (weekStart.month == key.month && weekStart.year == key.year) {
      final weekEnd = weekStart.addDays(6);
      if (weekStart >= projectionStartsOn && weekEnd < throughInclusive) {
        final week = <DailyRequirement>[];
        for (var offset = 0; offset < 7; offset += 1) {
          final requirement = byDate[weekStart.addDays(offset)];
          if (requirement == null) {
            throw StateError('Missing quota week starting $weekStart.');
          }
          week.add(requirement);
        }
        final result = quotaCalculator.calculate(
          requirements: week,
          asOf: throughInclusive,
        );
        if (result.isEmpty) {
          quotaEvents.add(_StreakEvent.breaker);
        } else {
          quotaEvents.add(switch (result.single.status) {
            WeeklyQuotaStatus.achieved => _StreakEvent.success,
            WeeklyQuotaStatus.missed => _StreakEvent.breaker,
            WeeklyQuotaStatus.skipped ||
            WeeklyQuotaStatus.provisional => _StreakEvent.neutral,
          });
        }
      }
      weekStart = weekStart.addDays(7);
    }

    return _HabitMonthSegment(
      key: key,
      fromInclusive: from,
      toInclusive: to,
      openBusinessDate: openBusinessDate >= from && openBusinessDate <= to
          ? openBusinessDate
          : null,
      completedHabitDays: completedHabitDays,
      weekday: _StreakSummary.fromEvents(weekdayEvents),
      quota: _StreakSummary.fromEvents(quotaEvents),
      latestKind: natural.last.scheduleKind,
      lastClosedQuotaWeekStart: _lastClosedQuotaWeekStart(
        key: key,
        projectionStartsOn: projectionStartsOn,
        throughInclusive: throughInclusive,
      ),
    );
  }
}

enum _StreakEvent { success, breaker, neutral }

final class _StreakSummary {
  const _StreakSummary({
    required this.leading,
    required this.trailing,
    required this.longest,
    required this.hasBreaker,
  });

  const _StreakSummary.empty()
    : leading = 0,
      trailing = 0,
      longest = 0,
      hasBreaker = false;

  factory _StreakSummary.fromEvents(Iterable<_StreakEvent> events) {
    var result = const _StreakSummary.empty();
    for (final event in events) {
      result = result.combine(switch (event) {
        _StreakEvent.success => const _StreakSummary(
          leading: 1,
          trailing: 1,
          longest: 1,
          hasBreaker: false,
        ),
        _StreakEvent.breaker => const _StreakSummary(
          leading: 0,
          trailing: 0,
          longest: 0,
          hasBreaker: true,
        ),
        _StreakEvent.neutral => const _StreakSummary.empty(),
      });
    }
    return result;
  }

  final int leading;
  final int trailing;
  final int longest;
  final bool hasBreaker;

  _StreakSummary combine(_StreakSummary other) {
    return _StreakSummary(
      leading: hasBreaker ? leading : leading + other.leading,
      trailing: other.hasBreaker ? other.trailing : trailing + other.trailing,
      longest: _max(longest, other.longest, trailing + other.leading),
      hasBreaker: hasBreaker || other.hasBreaker,
    );
  }
}

final class _HabitMonthSegment {
  const _HabitMonthSegment({
    required this.key,
    required this.fromInclusive,
    required this.toInclusive,
    required this.openBusinessDate,
    required this.completedHabitDays,
    required this.weekday,
    required this.quota,
    required this.latestKind,
    required this.lastClosedQuotaWeekStart,
  });

  final CalendarMonthKey key;
  final BusinessDate fromInclusive;
  final BusinessDate toInclusive;
  final BusinessDate? openBusinessDate;
  final int completedHabitDays;
  final _StreakSummary weekday;
  final _StreakSummary quota;
  final ScheduleKind latestKind;
  final BusinessDate? lastClosedQuotaWeekStart;
}

BusinessDate? _lastClosedQuotaWeekStart({
  required CalendarMonthKey key,
  required BusinessDate projectionStartsOn,
  required BusinessDate throughInclusive,
}) {
  var weekStart = key.fromInclusive.addDays(1 - key.fromInclusive.weekday);
  if (weekStart < key.fromInclusive) weekStart = weekStart.addDays(7);
  BusinessDate? result;
  while (weekStart.year == key.year && weekStart.month == key.month) {
    if (weekStart >= projectionStartsOn &&
        weekStart.addDays(6) < throughInclusive) {
      result = weekStart;
    }
    weekStart = weekStart.addDays(7);
  }
  return result;
}

BusinessDate _pauseChangedFrom(PauseProjectionCommit commit) {
  final previous = commit.previousEndsOn;
  final current = commit.currentEndsOn;
  if (previous == null && current == null) return commit.startsOn;
  if (previous == null) return current!.addDays(1);
  if (current == null) return previous.addDays(1);
  final earliest = previous < current ? previous : current;
  return earliest.addDays(1);
}

HabitLifetimeStatistics _foldSegments({
  required String habitId,
  required List<_HabitMonthSegment> segments,
}) {
  var completed = 0;
  var weekday = const _StreakSummary.empty();
  var quota = const _StreakSummary.empty();
  for (final segment in segments) {
    completed += segment.completedHabitDays;
    weekday = weekday.combine(segment.weekday);
    quota = quota.combine(segment.quota);
  }
  final latestKind = segments.last.latestKind;
  final continuity = latestKind == ScheduleKind.weeklyQuota ? quota : weekday;
  return HabitLifetimeStatistics(
    habitId: habitId,
    cumulativeAchievedHabitDays: completed,
    currentContinuity: continuity.trailing,
    longestContinuity: continuity.longest,
    continuityUnit: latestKind == ScheduleKind.weeklyQuota
        ? ContinuityUnit.week
        : ContinuityUnit.day,
  );
}

List<CalendarMonthKey> _monthKeys(BusinessDate from, BusinessDate to) {
  final result = <CalendarMonthKey>[];
  var year = from.year;
  var month = from.month;
  while (year < to.year || year == to.year && month <= to.month) {
    result.add(CalendarMonthKey(year, month));
    if (month == 12) {
      year += 1;
      month = 1;
    } else {
      month += 1;
    }
  }
  return result;
}

int _compareMonthKeys(CalendarMonthKey left, CalendarMonthKey right) {
  final year = left.year.compareTo(right.year);
  return year != 0 ? year : left.month.compareTo(right.month);
}

int _max(int first, int second, int third) {
  var result = first > second ? first : second;
  if (third > result) result = third;
  return result;
}
