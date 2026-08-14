import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

const _minimumCalendarCellExtent = 48.0;

class BusinessMonthGrid extends StatelessWidget {
  const BusinessMonthGrid({
    required this.value,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final CalendarMonthProjection value;
  final BusinessDate? selected;
  final ValueChanged<BusinessDate> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gridWidth =
              constraints.maxWidth < _minimumCalendarCellExtent * 7
              ? _minimumCalendarCellExtent * 7
              : constraints.maxWidth;
          final cellHeight =
              MediaQuery.textScalerOf(
                context,
              ).scale(_minimumCalendarCellExtent) +
              4;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: gridWidth,
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: cellHeight,
                ),
                itemCount: value.cells.length,
                itemBuilder: (context, index) {
                  final cell = value.cells[index];
                  final isSelected = cell.businessDate == selected;
                  return Semantics(
                    key: const ValueKey('calendar-grid-cell'),
                    excludeSemantics: true,
                    button: cell.inMonth,
                    selected: isSelected,
                    label: _semantics(l10n, cell),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: cell.inMonth
                          ? () => onSelected(cell.businessDate)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primaryContainer
                                : null,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${cell.businessDate.day}',
                                style: TextStyle(
                                  color: cell.inMonth
                                      ? null
                                      : Theme.of(context).disabledColor,
                                ),
                              ),
                              if (cell.summary != null)
                                Icon(
                                  _icon(cell.summary!),
                                  size: 16,
                                  color: _color(
                                    context,
                                    cell.summary!.hardGoalStatus,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  String _semantics(AppLocalizations l10n, CalendarGridCell cell) {
    if (!cell.inMonth || cell.summary == null) {
      return '${cell.businessDate}，${l10n.calendarOutsideMonth}';
    }
    final summary = cell.summary!;
    return '${cell.businessDate}，${_status(l10n, summary.hardGoalStatus)}，'
        '${l10n.calendarCompletedRecords(summary.completedEligibleRecordCount)}';
  }

  String _status(AppLocalizations l10n, CalendarHardGoalStatus status) =>
      switch (status) {
        CalendarHardGoalStatus.future => l10n.calendarFuture,
        CalendarHardGoalStatus.noGoal => l10n.calendarNoDailyGoal,
        CalendarHardGoalStatus.complete => l10n.calendarDailyGoalComplete,
        CalendarHardGoalStatus.partial => l10n.calendarDailyGoalPartial,
        CalendarHardGoalStatus.missed => l10n.calendarDailyGoalMissed,
      };

  IconData _icon(CalendarDayProjection summary) =>
      switch (summary.hardGoalStatus) {
        CalendarHardGoalStatus.future => Icons.schedule_outlined,
        CalendarHardGoalStatus.noGoal => Icons.remove_circle_outline,
        CalendarHardGoalStatus.complete => Icons.check_circle_outline,
        CalendarHardGoalStatus.partial => Icons.timelapse_outlined,
        CalendarHardGoalStatus.missed => Icons.cancel_outlined,
      };

  Color _color(BuildContext context, CalendarHardGoalStatus status) {
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      CalendarHardGoalStatus.future => colors.onSurfaceVariant,
      CalendarHardGoalStatus.noGoal => colors.outline,
      CalendarHardGoalStatus.complete => colors.primary,
      CalendarHardGoalStatus.partial => colors.tertiary,
      CalendarHardGoalStatus.missed => colors.error,
    };
  }
}
