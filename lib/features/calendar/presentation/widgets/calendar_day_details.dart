import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/presentation/record_value_codec.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class CalendarDayDetails extends StatelessWidget {
  const CalendarDayDetails({
    required this.day,
    required this.onEdit,
    super.key,
  });

  final CalendarDateDetails? day;
  final ValueChanged<CalendarHabitDayProjection> onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = day;
    if (value == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text(l10n.calendarSelectDate)),
        ),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${value.businessDate}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(_hardGoal(l10n, value.summary.hardGoalStatus)),
                Text(
                  l10n.calendarCompletedRecords(
                    value.summary.completedEligibleRecordCount,
                  ),
                ),
                if (value.habits.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(l10n.calendarNoHabitData),
                  ),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: value.habits.length,
          itemBuilder: (context, index) {
            final habit = value.habits[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                child: ListTile(
                  title: Text(habit.name),
                  subtitle: Text(
                    _detail(
                      l10n,
                      habit,
                      isFuture:
                          value.summary.hardGoalStatus ==
                          CalendarHardGoalStatus.future,
                    ),
                  ),
                  trailing: habit.canEdit
                      ? TextButton(
                          onPressed: () => onEdit(habit),
                          child: Text(l10n.calendarBackfill),
                        )
                      : null,
                ),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  String _hardGoal(AppLocalizations l10n, CalendarHardGoalStatus status) =>
      switch (status) {
        CalendarHardGoalStatus.future => l10n.calendarFuture,
        CalendarHardGoalStatus.noGoal => l10n.calendarNoDailyGoal,
        CalendarHardGoalStatus.complete => l10n.calendarDailyGoalComplete,
        CalendarHardGoalStatus.partial => l10n.calendarDailyGoalPartial,
        CalendarHardGoalStatus.missed => l10n.calendarDailyGoalMissed,
      };

  String _detail(
    AppLocalizations l10n,
    CalendarHabitDayProjection habit, {
    required bool isFuture,
  }) {
    final reason = switch (habit.source) {
      DailyRequirementSource.scheduled =>
        isFuture
            ? l10n.calendarFuture
            : habit.record?.isComplete == true
            ? l10n.calendarHabitComplete
            : l10n.calendarHabitIncomplete,
      DailyRequirementSource.paused => l10n.calendarHabitPaused,
      DailyRequirementSource.offSchedule => l10n.calendarHabitOffSchedule,
      DailyRequirementSource.lifecycleExcluded => l10n.calendarHabitBeforeStart,
    };
    final target = _measure(
      l10n,
      habit.effectiveTargetValueMilli,
      habit.recordType,
      habit.unit,
    );
    final actual = habit.record == null
        ? l10n.calendarNoRecordWithTarget(target)
        : l10n.calendarActualAndTarget(
            _measure(
              l10n,
              habit.record!.valueMilli,
              habit.recordType,
              habit.unit,
            ),
            target,
          );
    final quota = habit.quotaProgress;
    final week = quota == null
        ? ''
        : '，${l10n.calendarWeekProgress(quota.completedDays, quota.effectiveTargetDays)}';
    return '$reason，$actual$week';
  }

  String _measure(
    AppLocalizations l10n,
    int milli,
    RecordType type,
    String unit,
  ) {
    final value = type == RecordType.boolean
        ? milli >= 1000
              ? l10n.calendarHabitComplete
              : l10n.calendarHabitIncomplete
        : formatRecordValue(milli, type);
    return type == RecordType.boolean ? value : '$value $unit';
  }
}
