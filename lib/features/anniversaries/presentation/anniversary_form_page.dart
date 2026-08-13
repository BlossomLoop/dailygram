import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_date_editor.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_reminder_editor.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AnniversaryFormPage extends ConsumerStatefulWidget {
  const AnniversaryFormPage({this.anniversaryId, super.key});

  static const nameFieldKey = ValueKey('anniversary-name-field');
  static const saveButtonKey = ValueKey('anniversary-save-button');

  final String? anniversaryId;

  bool get isEditing => anniversaryId != null;

  @override
  ConsumerState<AnniversaryFormPage> createState() =>
      _AnniversaryFormPageState();
}

class _AnniversaryFormPageState extends ConsumerState<AnniversaryFormPage> {
  final _nameController = TextEditingController();
  AnniversaryCalendarType _calendarType = AnniversaryCalendarType.gregorian;
  AnniversaryRecurrence _recurrence = AnniversaryRecurrence.yearly;
  int? _year;
  int _month = 1;
  int _day = 1;
  bool _leapMonth = false;
  String _colorToken = 'rose';
  List<AnniversaryReminderSpec> _reminders = const [];
  AnniversaryStatus _status = AnniversaryStatus.active;
  bool _initialized = false;
  bool _submitting = false;
  String? _nameError;
  String? _yearError;
  String? _dateError;
  String? _message;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.watch(anniversaryManagementControllerProvider);
    if (widget.isEditing) {
      final value = ref.watch(anniversaryByIdProvider(widget.anniversaryId!));
      if (value.isLoading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (value.hasError) {
        return Scaffold(body: Center(child: Text(l10n.anniversaryReadFailed)));
      }
      if (value.value == null) {
        return Scaffold(body: Center(child: Text(l10n.anniversaryNotFound)));
      }
      _initialize(value.requireValue!);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing
              ? l10n.anniversaryEditTitle
              : l10n.anniversaryCreateTitle,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (_message != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_message!),
                ),
              ),
            TextField(
              key: AnniversaryFormPage.nameFieldKey,
              controller: _nameController,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: l10n.anniversaryNameLabel,
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 12),
            AnniversaryDateEditor(
              calendarType: _calendarType,
              recurrence: _recurrence,
              year: _year,
              month: _month,
              day: _day,
              leapMonth: _leapMonth,
              leapMonthAvailable: _isLeapMonthAvailable(_year, _month),
              maximumDay: _maximumDay,
              yearError: _yearError,
              dateError: _dateError,
              onCalendarChanged: (value) => setState(() {
                _calendarType = value;
                if (value == AnniversaryCalendarType.gregorian) {
                  _leapMonth = false;
                }
                _clampDay();
              }),
              onRecurrenceChanged: (value) => setState(() {
                _recurrence = value;
                if (value == AnniversaryRecurrence.once && _year == null) {
                  _year = DateTime.now().year;
                }
                _yearError = null;
                _clampDay();
              }),
              onYearChanged: (value) => setState(() {
                _year = value;
                _yearError = null;
                if (!_isLeapMonthAvailable(_year, _month)) {
                  _leapMonth = false;
                }
                _clampDay();
              }),
              onMonthChanged: (value) => setState(() {
                _month = value;
                _dateError = null;
                if (!_isLeapMonthAvailable(_year, _month)) {
                  _leapMonth = false;
                }
                _clampDay();
              }),
              onDayChanged: (value) => setState(() {
                _day = value;
                _dateError = null;
              }),
              onLeapMonthChanged: (value) => setState(() {
                _leapMonth = value;
                _dateError = null;
                _clampDay();
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _colorToken,
              decoration: InputDecoration(
                labelText: l10n.anniversaryColorLabel,
              ),
              items: [
                DropdownMenuItem(
                  value: 'rose',
                  child: Text(l10n.anniversaryColorRose),
                ),
                DropdownMenuItem(
                  value: 'blue',
                  child: Text(l10n.habitColorBlue),
                ),
                DropdownMenuItem(
                  value: 'green',
                  child: Text(l10n.habitColorGreen),
                ),
                DropdownMenuItem(
                  value: 'orange',
                  child: Text(l10n.habitColorOrange),
                ),
                DropdownMenuItem(
                  value: 'purple',
                  child: Text(l10n.habitColorPurple),
                ),
              ],
              onChanged: (value) {
                if (value != null) _colorToken = value;
              },
            ),
            const SizedBox(height: 20),
            AnniversaryReminderEditor(
              reminders: _reminders,
              onChanged: (value) => setState(() => _reminders = value),
            ),
            if (widget.isEditing && _status == AnniversaryStatus.active) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _archive,
                icon: const Icon(Icons.archive_outlined),
                label: Text(l10n.anniversaryArchiveAction),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          height: 48,
          child: FilledButton(
            key: AnniversaryFormPage.saveButtonKey,
            onPressed: _submitting ? null : _save,
            child: Text(l10n.saveAction),
          ),
        ),
      ),
    );
  }

  void _initialize(Anniversary value) {
    if (_initialized) return;
    _initialized = true;
    _nameController.text = value.name;
    _calendarType = value.dateSpec.calendarType;
    _recurrence = value.dateSpec.recurrence;
    _year = value.dateSpec.year;
    _month = value.dateSpec.month;
    _day = value.dateSpec.day;
    _leapMonth =
        value.dateSpec.leapMonth && _isLeapMonthAvailable(_year, _month);
    _colorToken = value.colorToken;
    _reminders = value.reminders;
    _status = value.status;
  }

  bool _isLeapMonthAvailable(int? year, int month) =>
      _calendarType == AnniversaryCalendarType.lunar &&
      const LunarCalendarAdapter().isLeapMonthAvailable(year, month);

  int get _maximumDay {
    if (_calendarType == AnniversaryCalendarType.gregorian) {
      final safeYear = _year ?? 2000;
      return DateTime.utc(safeYear, _month + 1, 0).day;
    }
    if (_year == null) return 30;
    try {
      return const LunarCalendarAdapter().monthLength(
        _year!,
        _month,
        leapMonth: _leapMonth,
      );
    } on UnsupportedLunarDateException {
      return 30;
    }
  }

  void _clampDay() {
    if (_day > _maximumDay) _day = _maximumDay;
  }

  Future<void> _archive() async {
    setState(() => _submitting = true);
    final result = await ref
        .read(anniversaryManagementControllerProvider)
        .archive(widget.anniversaryId!);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _message = result == AnniversaryManagementWriteResult.success
          ? null
          : AppLocalizations.of(context).anniversaryOperationFailed;
    });
    if (result == AnniversaryManagementWriteResult.success &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.anniversaryNameRequired);
      return;
    }
    if (_recurrence == AnniversaryRecurrence.once && _year == null) {
      setState(() => _yearError = l10n.anniversaryYearRequired);
      return;
    }
    AnniversaryDateSpec dateSpec;
    try {
      dateSpec = switch (_calendarType) {
        AnniversaryCalendarType.gregorian => AnniversaryDateSpec.gregorian(
          year: _year,
          month: _month,
          day: _day,
          recurrence: _recurrence,
        ),
        AnniversaryCalendarType.lunar => AnniversaryDateSpec.lunar(
          year: _year,
          month: _month,
          day: _day,
          leapMonth: _leapMonth,
          recurrence: _recurrence,
        ),
      };
    } on ArgumentError {
      setState(() => _dateError = l10n.anniversaryDateInvalid);
      return;
    }
    setState(() {
      _submitting = true;
      _nameError = null;
      _message = null;
    });
    final request = AnniversarySaveRequest(
      name: name,
      dateSpec: dateSpec,
      colorToken: _colorToken,
      reminders: _reminders,
    );
    final controller = ref.read(anniversaryManagementControllerProvider);
    final result = widget.isEditing
        ? await controller.edit(widget.anniversaryId!, request)
        : await controller.create(request);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _message = switch (result) {
        AnniversaryManagementWriteResult.success => null,
        AnniversaryManagementWriteResult.failure =>
          l10n.anniversaryOperationFailed,
        AnniversaryManagementWriteResult.busy => l10n.anniversaryOperationBusy,
      };
    });
    if (result == AnniversaryManagementWriteResult.success &&
        Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }
}
