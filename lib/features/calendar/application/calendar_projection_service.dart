import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/weekly_quota_calculator.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';

final class CalendarMonthProjection {
  CalendarMonthProjection({
    required this.key,
    required this.asOf,
    required List<CalendarGridCell> cells,
    required Map<BusinessDate, CalendarDateDetails> days,
  }) : cells = List<CalendarGridCell>.unmodifiable(cells),
       _days = Map<BusinessDate, CalendarDateDetails>.unmodifiable(days);

  final CalendarMonthKey key;
  final BusinessDate asOf;
  final List<CalendarGridCell> cells;
  final Map<BusinessDate, CalendarDateDetails> _days;

  CalendarDateDetails? day(BusinessDate date) => _days[date];
}

final class CalendarGridCell {
  const CalendarGridCell({
    required this.businessDate,
    required this.inMonth,
    required this.summary,
  });

  final BusinessDate businessDate;
  final bool inMonth;
  final CalendarDayProjection? summary;
}

final class CalendarDateDetails {
  CalendarDateDetails({
    required this.businessDate,
    required this.summary,
    required List<CalendarHabitDayProjection> habits,
  }) : habits = List<CalendarHabitDayProjection>.unmodifiable(habits);

  final BusinessDate businessDate;
  final CalendarDayProjection summary;
  final List<CalendarHabitDayProjection> habits;
}

final class CalendarQuotaProgress {
  const CalendarQuotaProgress({
    required this.weekStartsOn,
    required this.completedDays,
    required this.effectiveTargetDays,
    required this.provisional,
  });

  final BusinessDate weekStartsOn;
  final int completedDays;
  final int effectiveTargetDays;
  final bool provisional;
}

final class CalendarHabitDayProjection {
  const CalendarHabitDayProjection({
    required this.habitId,
    required this.name,
    required this.recordType,
    required this.unit,
    required this.scheduleKind,
    required this.source,
    required this.record,
    required this.effectiveTargetValueMilli,
    required this.required,
    required this.eligible,
    required this.canEdit,
    required this.quotaProgress,
  });

  final String habitId;
  final String name;
  final RecordType recordType;
  final String unit;
  final ScheduleKind scheduleKind;
  final DailyRequirementSource source;
  final HabitRecord? record;
  final int effectiveTargetValueMilli;
  final bool required;
  final bool eligible;
  final bool canEdit;
  final CalendarQuotaProgress? quotaProgress;
}

final class CalendarProjectionMetrics {
  int _requirementProjectionCalls = 0;
  int _groupingWorkUnits = 0;

  int get requirementProjectionCalls => _requirementProjectionCalls;
  int get groupingWorkUnits => _groupingWorkUnits;

  void _reset() {
    _requirementProjectionCalls = 0;
    _groupingWorkUnits = 0;
  }
}

final class CalendarProjectionService {
  const CalendarProjectionService({
    this.requirementProjector = const DailyRequirementProjector(),
    this.quotaCalculator = const WeeklyQuotaCalculator(),
    this.summaryProjector = const CalendarDaySummaryProjector(),
  });

  final DailyRequirementProjector requirementProjector;
  final WeeklyQuotaCalculator quotaCalculator;
  final CalendarDaySummaryProjector summaryProjector;

  CalendarMonthProjection project({
    required StatisticsSnapshot snapshot,
    required CalendarMonthKey month,
    required BusinessDate asOf,
    CalendarProjectionMetrics? metrics,
  }) {
    metrics?._reset();
    final periodKey = StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: month.fromInclusive,
    );
    snapshot.requireCoverage(
      periodKey.projectionFromInclusive,
      periodKey.projectionToInclusive,
    );
    final schedulesByHabit = _groupByHabit(
      snapshot.schedules,
      (value) => value.habitId,
      metrics,
    );
    final pausesByHabit = _groupByHabit(
      snapshot.pauses,
      (value) => value.habitId,
      metrics,
    );
    final recordsByHabit = _groupByHabit(
      snapshot.records,
      (value) => value.habitId,
      metrics,
    );
    final requirements = <DailyRequirement>[];
    final rowsByDate = <BusinessDate, List<_SortableCalendarRow>>{};

    for (final habit in snapshot.habits) {
      final schedules = schedulesByHabit[habit.id] ?? const [];
      if (schedules.isEmpty && month.toInclusive < habit.startsOn) {
        continue;
      }
      metrics?._requirementProjectionCalls += 1;
      final habitRequirements = requirementProjector.project(
        habitId: habit.id,
        habitStartsOn: habit.startsOn,
        from: periodKey.projectionFromInclusive,
        to: periodKey.projectionToInclusive,
        scheduleVersions: schedules,
        pauses: pausesByHabit[habit.id] ?? const [],
        records: recordsByHabit[habit.id] ?? const [],
      );
      requirements.addAll(habitRequirements);
      final quotaByWeek = {
        for (final result in quotaCalculator.calculate(
          requirements: habitRequirements,
          asOf: asOf,
        ))
          result.weekStartsOn: result,
      };
      for (final requirement in habitRequirements) {
        final date = requirement.businessDate;
        if (date < month.fromInclusive || date > month.toInclusive) continue;
        final weekStart = date.addDays(1 - date.weekday);
        final quota = quotaByWeek[weekStart];
        rowsByDate
            .putIfAbsent(date, () => [])
            .add(
              _SortableCalendarRow(
                sortOrder: habit.sortOrder,
                projection: CalendarHabitDayProjection(
                  habitId: habit.id,
                  name: habit.name,
                  recordType: habit.recordType,
                  unit: habit.unit,
                  scheduleKind: requirement.scheduleKind,
                  source: requirement.source,
                  record: requirement.record,
                  effectiveTargetValueMilli: requirement.dailyTargetValueMilli,
                  required: requirement.required,
                  eligible: requirement.eligibleForProgress,
                  canEdit: date <= asOf && date >= habit.startsOn,
                  quotaProgress:
                      requirement.scheduleKind != ScheduleKind.weeklyQuota ||
                          quota == null
                      ? null
                      : CalendarQuotaProgress(
                          weekStartsOn: quota.weekStartsOn,
                          completedDays: quota.completedDays,
                          effectiveTargetDays: quota.effectiveTargetDays,
                          provisional: quota.provisional,
                        ),
                ),
              ),
            );
      }
    }

    final summaries = summaryProjector.project(
      requirements: requirements,
      fromInclusive: periodKey.naturalFromInclusive,
      toInclusive: periodKey.naturalToInclusive,
      asOf: asOf,
    );
    final summariesByDate = {
      for (final summary in summaries) summary.businessDate!: summary,
    };

    final days = <BusinessDate, CalendarDateDetails>{};
    for (final summary in summaries) {
      final date = summary.businessDate!;
      final sortable = rowsByDate[date] ?? [];
      sortable.sort((left, right) {
        final byOrder = left.sortOrder.compareTo(right.sortOrder);
        if (byOrder != 0) return byOrder;
        final byName = left.projection.name.compareTo(right.projection.name);
        if (byName != 0) return byName;
        return left.projection.habitId.compareTo(right.projection.habitId);
      });
      days[date] = CalendarDateDetails(
        businessDate: date,
        summary: summary,
        habits: sortable.map((value) => value.projection).toList(),
      );
    }

    final firstCell = month.fromInclusive.addDays(
      1 - month.fromInclusive.weekday,
    );
    final cells = List<CalendarGridCell>.generate(42, (index) {
      final date = firstCell.addDays(index);
      final inMonth = date.year == month.year && date.month == month.month;
      return CalendarGridCell(
        businessDate: date,
        inMonth: inMonth,
        summary: inMonth ? summariesByDate[date] : null,
      );
    });
    return CalendarMonthProjection(
      key: month,
      asOf: asOf,
      cells: cells,
      days: days,
    );
  }
}

Map<String, List<T>> _groupByHabit<T>(
  Iterable<T> values,
  String Function(T value) habitIdOf,
  CalendarProjectionMetrics? metrics,
) {
  final result = <String, List<T>>{};
  for (final value in values) {
    metrics?._groupingWorkUnits += 1;
    result.putIfAbsent(habitIdOf(value), () => []).add(value);
  }
  return result;
}

final class _SortableCalendarRow {
  const _SortableCalendarRow({
    required this.sortOrder,
    required this.projection,
  });

  final int sortOrder;
  final CalendarHabitDayProjection projection;
}
