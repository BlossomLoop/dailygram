import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ScheduleEditor extends StatelessWidget {
  const ScheduleEditor({
    required this.kind,
    required this.weekdaysMask,
    required this.weeklyTargetDays,
    required this.enabled,
    required this.onKindChanged,
    required this.onWeekdaysMaskChanged,
    required this.onWeeklyTargetDaysChanged,
    super.key,
  });

  final HabitScheduleDraftKind kind;
  final int weekdaysMask;
  final int weeklyTargetDays;
  final bool enabled;
  final ValueChanged<HabitScheduleDraftKind> onKindChanged;
  final ValueChanged<int> onWeekdaysMaskChanged;
  final ValueChanged<int> onWeeklyTargetDaysChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final weekdayLabels = [
      l10n.habitWeekMonday,
      l10n.habitWeekTuesday,
      l10n.habitWeekWednesday,
      l10n.habitWeekThursday,
      l10n.habitWeekFriday,
      l10n.habitWeekSaturday,
      l10n.habitWeekSunday,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<HabitScheduleDraftKind>(
          segments: [
            ButtonSegment(
              value: HabitScheduleDraftKind.weekdays,
              label: Text(l10n.habitScheduleWeekdays),
            ),
            ButtonSegment(
              value: HabitScheduleDraftKind.weeklyQuota,
              label: Text(l10n.habitScheduleWeeklyQuota),
            ),
          ],
          selected: {kind},
          onSelectionChanged: enabled
              ? (selection) => onKindChanged(selection.single)
              : null,
        ),
        const SizedBox(height: 12),
        if (kind == HabitScheduleDraftKind.weekdays)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(7, (index) {
              final bit = 1 << index;
              return FilterChip(
                label: Text(weekdayLabels[index]),
                selected: weekdaysMask & bit != 0,
                onSelected: enabled
                    ? (selected) => onWeekdaysMaskChanged(
                        selected ? weekdaysMask | bit : weekdaysMask & ~bit,
                      )
                    : null,
              );
            }),
          )
        else
          DropdownButtonFormField<int>(
            key: const ValueKey('habit-weekly-target-days'),
            initialValue: weeklyTargetDays,
            decoration: InputDecoration(labelText: l10n.habitWeeklyTargetDays),
            items: List.generate(
              7,
              (index) => DropdownMenuItem(
                value: index + 1,
                child: Text('${index + 1}'),
              ),
            ),
            onChanged: enabled
                ? (value) {
                    if (value != null) onWeeklyTargetDaysChanged(value);
                  }
                : null,
          ),
      ],
    );
  }
}
