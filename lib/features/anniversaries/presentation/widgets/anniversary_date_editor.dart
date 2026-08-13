import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class AnniversaryDateEditor extends StatelessWidget {
  const AnniversaryDateEditor({
    required this.calendarType,
    required this.recurrence,
    required this.year,
    required this.month,
    required this.day,
    required this.leapMonth,
    required this.leapMonthAvailable,
    required this.onCalendarChanged,
    required this.onRecurrenceChanged,
    required this.onYearChanged,
    required this.onMonthChanged,
    required this.onDayChanged,
    required this.onLeapMonthChanged,
    super.key,
  });

  final AnniversaryCalendarType calendarType;
  final AnniversaryRecurrence recurrence;
  final int? year;
  final int month;
  final int day;
  final bool leapMonth;
  final bool leapMonthAvailable;
  final ValueChanged<AnniversaryCalendarType> onCalendarChanged;
  final ValueChanged<AnniversaryRecurrence> onRecurrenceChanged;
  final ValueChanged<int?> onYearChanged;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onDayChanged;
  final ValueChanged<bool> onLeapMonthChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<AnniversaryCalendarType>(
          initialValue: calendarType,
          decoration: InputDecoration(labelText: l10n.anniversaryCalendarLabel),
          items: [
            DropdownMenuItem(
              value: AnniversaryCalendarType.gregorian,
              child: Text(l10n.anniversaryGregorian),
            ),
            DropdownMenuItem(
              value: AnniversaryCalendarType.lunar,
              child: Text(l10n.anniversaryLunar),
            ),
          ],
          onChanged: (value) {
            if (value != null) onCalendarChanged(value);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<AnniversaryRecurrence>(
          initialValue: recurrence,
          decoration: InputDecoration(
            labelText: l10n.anniversaryRecurrenceLabel,
          ),
          items: [
            DropdownMenuItem(
              value: AnniversaryRecurrence.yearly,
              child: Text(l10n.anniversaryYearly),
            ),
            DropdownMenuItem(
              value: AnniversaryRecurrence.once,
              child: Text(l10n.anniversaryOnce),
            ),
          ],
          onChanged: (value) {
            if (value != null) onRecurrenceChanged(value);
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 128,
              child: TextFormField(
                key: ValueKey(year),
                initialValue: year?.toString() ?? '',
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.anniversaryYearLabel,
                ),
                onChanged: (value) => onYearChanged(int.tryParse(value)),
              ),
            ),
            SizedBox(
              width: 112,
              child: DropdownButtonFormField<int>(
                initialValue: month,
                decoration: InputDecoration(
                  labelText: l10n.anniversaryMonthLabel,
                ),
                items: [
                  for (var value = 1; value <= 12; value++)
                    DropdownMenuItem(value: value, child: Text('$value')),
                ],
                onChanged: (value) {
                  if (value != null) onMonthChanged(value);
                },
              ),
            ),
            SizedBox(
              width: 112,
              child: DropdownButtonFormField<int>(
                initialValue: day,
                decoration: InputDecoration(
                  labelText: l10n.anniversaryDayLabel,
                ),
                items: [
                  for (var value = 1; value <= 31; value++)
                    DropdownMenuItem(value: value, child: Text('$value')),
                ],
                onChanged: (value) {
                  if (value != null) onDayChanged(value);
                },
              ),
            ),
          ],
        ),
        if (calendarType == AnniversaryCalendarType.lunar)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.anniversaryLeapMonth),
            value: leapMonthAvailable && leapMonth,
            onChanged: leapMonthAvailable ? onLeapMonthChanged : null,
          ),
      ],
    );
  }
}
