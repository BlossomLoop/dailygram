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
    required this.maximumDay,
    required this.yearError,
    required this.dateError,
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
  final int maximumDay;
  final String? yearError;
  final String? dateError;
  final ValueChanged<AnniversaryCalendarType> onCalendarChanged;
  final ValueChanged<AnniversaryRecurrence> onRecurrenceChanged;
  final ValueChanged<int?> onYearChanged;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onDayChanged;
  final ValueChanged<bool> onLeapMonthChanged;

  static const yearFieldKey = ValueKey('anniversary-year-field');
  static const monthFieldKey = ValueKey('anniversary-month-field');
  static const dayFieldKey = ValueKey('anniversary-day-field');
  static const gregorianDateButtonKey = ValueKey(
    'anniversary-gregorian-date-button',
  );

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
        if (calendarType == AnniversaryCalendarType.gregorian)
          InputDecorator(
            decoration: InputDecoration(
              labelText: l10n.anniversaryChooseDate,
              errorText: dateError ?? yearError,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    year == null
                        ? '${month.toString().padLeft(2, '0')}-'
                              '${day.toString().padLeft(2, '0')}'
                        : '${year.toString().padLeft(4, '0')}-'
                              '${month.toString().padLeft(2, '0')}-'
                              '${day.toString().padLeft(2, '0')}',
                  ),
                ),
                TextButton(
                  key: gregorianDateButtonKey,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _pickGregorianDate(context),
                  child: Text(l10n.anniversaryChooseDate),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 128,
                child: DropdownButtonFormField<int>(
                  key: yearFieldKey,
                  initialValue: year,
                  decoration: InputDecoration(
                    labelText: l10n.anniversaryYearLabel,
                    errorText: yearError,
                  ),
                  items: [
                    if (recurrence == AnniversaryRecurrence.yearly)
                      DropdownMenuItem<int>(
                        value: null,
                        child: Text(l10n.anniversaryNoYear),
                      ),
                    for (var value = 1900; value <= 2100; value++)
                      DropdownMenuItem<int>(
                        value: value,
                        child: Text('$value'),
                      ),
                  ],
                  onChanged: onYearChanged,
                ),
              ),
              SizedBox(
                width: 112,
                child: DropdownButtonFormField<int>(
                  key: monthFieldKey,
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
                  key: dayFieldKey,
                  initialValue: day,
                  decoration: InputDecoration(
                    labelText: l10n.anniversaryDayLabel,
                    errorText: dateError,
                  ),
                  items: [
                    for (var value = 1; value <= maximumDay; value++)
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

  Future<void> _pickGregorianDate(BuildContext context) async {
    final initialYear = (year ?? DateTime.now().year).clamp(1, 9999);
    final initialDay = day.clamp(
      1,
      DateTime.utc(initialYear, month + 1, 0).day,
    );
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime(initialYear, month, initialDay),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (selected == null) return;
    if (recurrence == AnniversaryRecurrence.once || year != null) {
      onYearChanged(selected.year);
    }
    onMonthChanged(selected.month);
    onDayChanged(selected.day);
  }
}
