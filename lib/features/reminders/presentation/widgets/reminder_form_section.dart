import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ReminderFormSection extends StatefulWidget {
  const ReminderFormSection({
    required this.draft,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  static const enabledSwitchKey = ValueKey('reminder-enabled-switch');
  static const addTimeButtonKey = ValueKey('reminder-add-time-button');
  static ValueKey<String> deleteTimeKey(int minuteOfDay) =>
      ValueKey('reminder-delete-time-$minuteOfDay');

  final ReminderFormDraft draft;
  final ValueChanged<ReminderFormDraft> onChanged;
  final bool enabled;

  @override
  State<ReminderFormSection> createState() => _ReminderFormSectionState();
}

class _ReminderFormSectionState extends State<ReminderFormSection> {
  final _addTimeFocusNode = FocusNode();
  String? _announcement;

  @override
  void dispose() {
    _addTimeFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final atLimit = draft.minuteOfDays.length >= 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          key: ReminderFormSection.enabledSwitchKey,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.reminderFormTitle),
          subtitle: Text(
            draft.enabled
                ? l10n.reminderEnabledLabel
                : l10n.reminderDisabledLabel,
          ),
          value: draft.enabled,
          onChanged: widget.enabled
              ? (value) {
                  if (value) {
                    _pickFirstTime();
                  } else {
                    _disableWithAnnouncement();
                  }
                }
              : null,
        ),
        if (draft.enabled) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final minute in draft.minuteOfDays)
                InputChip(
                  label: Text(_formatMinute(minute)),
                  deleteIcon: Icon(
                    Icons.close,
                    key: ReminderFormSection.deleteTimeKey(minute),
                  ),
                  deleteButtonTooltipMessage: l10n.reminderDeleteTimeTooltip(
                    _formatMinute(minute),
                  ),
                  onDeleted: widget.enabled ? () => _removeTime(minute) : null,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: ReminderFormSection.addTimeButtonKey,
              focusNode: _addTimeFocusNode,
              onPressed: !widget.enabled || atLimit ? null : _pickAnotherTime,
              icon: const Icon(Icons.add_alarm_outlined),
              label: Text(l10n.reminderAddTimeAction),
            ),
          ),
          if (atLimit)
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(l10n.reminderTimeLimitHint),
            ),
          const SizedBox(height: 16),
          Text(l10n.reminderFollowUpStartHint),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            initialValue: draft.followUpCount,
            decoration: InputDecoration(
              labelText: l10n.reminderFollowUpCountLabel,
            ),
            items: [
              for (var count = 0; count <= 3; count++)
                DropdownMenuItem(
                  value: count,
                  child: Text(l10n.reminderFollowUpCountValue(count)),
                ),
            ],
            onChanged: widget.enabled
                ? (count) {
                    if (count == null) return;
                    widget.onChanged(
                      draft.setFollowUp(
                        count: count,
                        intervalMinutes: draft.followUpIntervalMinutes,
                      ),
                    );
                  }
                : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: draft.followUpIntervalMinutes,
            decoration: InputDecoration(
              labelText: l10n.reminderFollowUpIntervalLabel,
            ),
            items: [
              for (final interval in const [10, 30, 60, 120])
                DropdownMenuItem(
                  value: interval,
                  child: Text(l10n.reminderMinuteValue(interval)),
                ),
            ],
            onChanged: widget.enabled
                ? (interval) {
                    if (interval == null) return;
                    widget.onChanged(
                      draft.setFollowUp(
                        count: draft.followUpCount,
                        intervalMinutes: interval,
                      ),
                    );
                  }
                : null,
          ),
        ],
        if (_announcement case final announcement?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(liveRegion: true, child: Text(announcement)),
          ),
      ],
    );
  }

  Future<void> _pickFirstTime() async {
    final selected = await _showPicker();
    if (selected == null || !mounted) return;
    widget.onChanged(widget.draft.confirmFirstTime(_toMinute(selected)));
  }

  Future<void> _pickAnotherTime() async {
    final selected = await _showPicker();
    if (selected == null || !mounted) return;
    try {
      widget.onChanged(widget.draft.addTime(_toMinute(selected)));
      setState(() => _announcement = null);
    } on ReminderFormValidationException catch (error) {
      final l10n = AppLocalizations.of(context);
      final message = switch (error.code) {
        'reminder_time_duplicate' => l10n.reminderDuplicateTimeMessage,
        'reminder_time_limit_exceeded' => l10n.reminderTimeLimitHint,
        _ => l10n.reminderInvalidTimeMessage,
      };
      setState(() => _announcement = message);
      _addTimeFocusNode.requestFocus();
    }
  }

  Future<TimeOfDay?> _showPicker() => showTimePicker(
    context: context,
    initialTime: const TimeOfDay(hour: 20, minute: 0),
    helpText: AppLocalizations.of(context).reminderTimePickerHelp,
  );

  void _removeTime(int minute) {
    final updated = widget.draft.removeTime(minute);
    widget.onChanged(updated);
    if (!updated.enabled) {
      setState(
        () => _announcement = AppLocalizations.of(
          context,
        ).reminderClosedAnnouncement,
      );
    }
  }

  void _disableWithAnnouncement() {
    widget.onChanged(widget.draft.disable());
    setState(
      () => _announcement = AppLocalizations.of(
        context,
      ).reminderClosedAnnouncement,
    );
  }
}

int _toMinute(TimeOfDay value) => value.hour * 60 + value.minute;

String _formatMinute(int minuteOfDay) {
  final hour = minuteOfDay ~/ 60;
  final minute = minuteOfDay % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}
