import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_presentation_format.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class AnniversaryReminderEditor extends StatelessWidget {
  const AnniversaryReminderEditor({
    required this.reminders,
    required this.onChanged,
    super.key,
  });

  final List<AnniversaryReminderSpec> reminders;
  final ValueChanged<List<AnniversaryReminderSpec>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.anniversaryRemindersLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (var index = 0; index < reminders.length; index++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<int>(
                    value: reminders[index].daysBefore,
                    items: {0, 1, 3, 7, 14, 30, reminders[index].daysBefore}
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text('$value 天前'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      _replace(
                        index,
                        AnniversaryReminderSpec(
                          daysBefore: value,
                          minuteOfDay: reminders[index].minuteOfDay,
                          enabled: reminders[index].enabled,
                        ),
                      );
                    },
                  ),
                  OutlinedButton(
                    onPressed: () => _pickTime(context, index),
                    child: Text(minuteOfDayText(reminders[index].minuteOfDay)),
                  ),
                  Switch(
                    value: reminders[index].enabled,
                    onChanged: (value) => _replace(
                      index,
                      AnniversaryReminderSpec(
                        daysBefore: reminders[index].daysBefore,
                        minuteOfDay: reminders[index].minuteOfDay,
                        enabled: value,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.anniversaryDeleteAction,
                    onPressed: () {
                      final next = List<AnniversaryReminderSpec>.of(reminders)
                        ..removeAt(index);
                      onChanged(next);
                    },
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ],
              ),
            ),
          ),
        if (reminders.length < 5)
          OutlinedButton.icon(
            onPressed: () {
              final days = reminders.map((value) => value.daysBefore).toSet();
              var nextDay = 0;
              while (days.contains(nextDay)) {
                nextDay += 1;
              }
              onChanged([
                ...reminders,
                AnniversaryReminderSpec(
                  daysBefore: nextDay,
                  minuteOfDay: 9 * 60,
                  enabled: false,
                ),
              ]);
            },
            icon: const Icon(Icons.add_alert_outlined),
            label: Text(l10n.anniversaryAddReminder),
          ),
      ],
    );
  }

  void _replace(int index, AnniversaryReminderSpec value) {
    final next = List<AnniversaryReminderSpec>.of(reminders)..[index] = value;
    onChanged(next);
  }

  Future<void> _pickTime(BuildContext context, int index) async {
    final current = reminders[index];
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current.minuteOfDay ~/ 60,
        minute: current.minuteOfDay % 60,
      ),
    );
    if (selected == null) return;
    _replace(
      index,
      AnniversaryReminderSpec(
        daysBefore: current.daysBefore,
        minuteOfDay: selected.hour * 60 + selected.minute,
        enabled: current.enabled,
      ),
    );
  }
}
