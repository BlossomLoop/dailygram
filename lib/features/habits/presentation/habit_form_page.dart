import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_form_draft.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/application/habit_schedule_preview.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/presentation/widgets/record_type_selector.dart';
import 'package:dailygram/features/habits/presentation/widgets/schedule_editor.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:go_router/go_router.dart';

class HabitFormPage extends ConsumerStatefulWidget {
  const HabitFormPage({this.habitId, super.key});

  static const nameFieldKey = ValueKey('habit-name-field');
  static const unitAnchorKey = ValueKey('habit-unit-anchor');
  static const targetAnchorKey = ValueKey('habit-target-anchor');
  static const scheduleEditorKey = ValueKey('habit-schedule-editor');
  static const widgetStepAnchorKey = ValueKey('habit-widget-step-anchor');
  static const saveButtonKey = ValueKey('habit-save-button');
  static const skipCreateButtonKey = ValueKey('habit-skip-create-button');

  final String? habitId;

  bool get isEditing => habitId != null;

  @override
  ConsumerState<HabitFormPage> createState() => _HabitFormPageState();
}

class _HabitFormPageState extends ConsumerState<HabitFormPage> {
  final _nameController = TextEditingController();
  final _unitController = TextEditingController();
  final _targetController = TextEditingController();
  final _stepController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _unitFocusNode = FocusNode();
  final _targetFocusNode = FocusNode();
  final _stepFocusNode = FocusNode();
  final _scheduleFocusNode = FocusNode();
  final _formScrollController = ScrollController();
  final _nameAnchorKey = GlobalKey();
  final _unitAnchorKey = GlobalKey();
  final _targetAnchorKey = GlobalKey();
  final _scheduleAnchorKey = GlobalKey();
  final _stepAnchorKey = GlobalKey();

  HabitFormDraft? _draft;
  HabitScheduleVersion? _initialSchedule;
  BusinessDate? _minimumCreateStartsOn;
  String? _errorMessage;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _targetController.dispose();
    _stepController.dispose();
    _nameFocusNode.dispose();
    _unitFocusNode.dispose();
    _targetFocusNode.dispose();
    _stepFocusNode.dispose();
    _scheduleFocusNode.dispose();
    _formScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? l10n.editHabitTitle : l10n.createHabitTitle,
        ),
        actions: [
          if (!widget.isEditing && !Navigator.of(context).canPop())
            TextButton(
              key: HabitFormPage.skipCreateButtonKey,
              onPressed: _submitting ? null : () => context.go('/today'),
              child: Text(l10n.habitSkipCreateAction),
            ),
        ],
      ),
      body: _buildBody(l10n),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    final today = ref.watch(currentBusinessDateProvider);
    if (widget.isEditing) {
      final habit = ref.watch(habitByIdProvider(widget.habitId!));
      final schedule = ref.watch(habitScheduleForEditProvider(widget.habitId!));
      if (habit.isLoading || today.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (habit.hasError || today.hasError) {
        return _SafeState(message: l10n.habitReadFailed);
      }
      if (habit.value == null) {
        return _SafeState(message: l10n.habitNotFound);
      }
      if (schedule.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (schedule.hasError || schedule.value == null) {
        return _SafeState(message: l10n.habitReadFailed);
      }
      _initializeEdit(
        habit.requireValue!,
        schedule.requireValue!,
        today.requireValue,
      );
    } else {
      if (today.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (today.hasError) return _SafeState(message: l10n.habitReadFailed);
      _initializeCreate(l10n, today.requireValue);
    }
    return _buildForm(l10n, today.requireValue);
  }

  void _initializeCreate(AppLocalizations l10n, BusinessDate today) {
    if (_draft != null) return;
    _minimumCreateStartsOn = today;
    _setDraft(
      HabitFormDraft.defaults(
        recordType: RecordType.count,
        unit: _defaultUnit(l10n, RecordType.count),
        startsOn: today,
      ),
    );
  }

  void _initializeEdit(
    Habit habit,
    HabitScheduleVersion schedule,
    BusinessDate today,
  ) {
    if (_draft != null) return;
    _initialSchedule = schedule;
    _setDraft(
      HabitFormDraft(
        name: habit.name,
        recordType: habit.recordType,
        unit: habit.unit,
        targetValueMilli: schedule.dailyTargetValueMilli,
        widgetStepMilli: habit.widgetStepMilli,
        colorToken: habit.colorToken,
        scheduleKind: schedule.kind == ScheduleKind.weekdays
            ? HabitScheduleDraftKind.weekdays
            : HabitScheduleDraftKind.weeklyQuota,
        weekdaysMask: schedule.kind == ScheduleKind.weekdays
            ? schedule.weekdaysMask
            : 0x7f,
        weeklyTargetDays: schedule.weeklyTargetDays,
        startsOn: previewWeekdaysEffectiveDate(
          today: today,
          habitStartsOn: habit.startsOn,
        ),
      ),
    );
  }

  void _setDraft(HabitFormDraft draft) {
    _draft = draft;
    _nameController.text = draft.name;
    _unitController.text = draft.unit;
    _targetController.text = _formatValue(
      draft.targetValueMilli,
      draft.recordType,
    );
    _stepController.text = _formatValue(
      draft.widgetStepMilli,
      draft.recordType,
    );
  }

  Widget _buildForm(AppLocalizations l10n, BusinessDate today) {
    final draft = _draft!;
    final effectiveDate = _effectiveDate(draft, today);
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _formScrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (_errorMessage != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: MaterialBanner(
                      content: Text(_errorMessage!),
                      actions: [
                        TextButton(
                          onPressed: () => setState(() => _errorMessage = null),
                          child: Text(l10n.confirmAction),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                _SectionTitle(l10n.habitNameSection),
                Container(
                  key: _nameAnchorKey,
                  child: TextFormField(
                    key: HabitFormPage.nameFieldKey,
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    enabled: !_submitting,
                    maxLength: 60,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: l10n.habitNameLabel),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: draft.colorToken,
                  decoration: InputDecoration(labelText: l10n.habitColorLabel),
                  items: [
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
                  onChanged: _submitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(
                              () => _draft = draft.copyWith(colorToken: value),
                            );
                          }
                        },
                ),
                const SizedBox(height: 24),
                _SectionTitle(l10n.habitRecordSection),
                RecordTypeSelector(
                  value: draft.recordType,
                  enabled: !widget.isEditing && !_submitting,
                  onChanged: _changeRecordType,
                ),
                const SizedBox(height: 12),
                Container(
                  key: _unitAnchorKey,
                  child: TextFormField(
                    key: HabitFormPage.unitAnchorKey,
                    controller: _unitController,
                    focusNode: _unitFocusNode,
                    enabled: !_submitting,
                    decoration: InputDecoration(labelText: l10n.habitUnitLabel),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  key: _targetAnchorKey,
                  child: TextFormField(
                    key: HabitFormPage.targetAnchorKey,
                    controller: _targetController,
                    focusNode: _targetFocusNode,
                    enabled:
                        !_submitting && draft.recordType != RecordType.boolean,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.habitTargetLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _SectionTitle(l10n.habitScheduleSection),
                Container(
                  key: _scheduleAnchorKey,
                  child: Focus(
                    key: HabitFormPage.scheduleEditorKey,
                    focusNode: _scheduleFocusNode,
                    child: ScheduleEditor(
                      kind: draft.scheduleKind,
                      weekdaysMask: draft.weekdaysMask,
                      weeklyTargetDays: draft.weeklyTargetDays,
                      enabled: !_submitting,
                      onKindChanged: (value) => setState(
                        () => _draft = draft.copyWith(scheduleKind: value),
                      ),
                      onWeekdaysMaskChanged: (value) => setState(
                        () => _draft = draft.copyWith(weekdaysMask: value),
                      ),
                      onWeeklyTargetDaysChanged: (value) => setState(
                        () => _draft = draft.copyWith(weeklyTargetDays: value),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _SectionTitle(l10n.habitWidgetStepSection),
                Container(
                  key: _stepAnchorKey,
                  child: TextFormField(
                    key: HabitFormPage.widgetStepAnchorKey,
                    controller: _stepController,
                    focusNode: _stepFocusNode,
                    enabled:
                        !_submitting && draft.recordType != RecordType.boolean,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.habitWidgetStepLabel,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _SectionTitle(l10n.habitStartsOnSection),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.habitStartsOnLabel),
                  subtitle: Text(
                    effectiveDate.when(
                      data: (date) => widget.isEditing
                          ? _effectiveDateLabel(
                              l10n: l10n,
                              draft: draft,
                              today: today,
                              date: date,
                            )
                          : date.toString(),
                      loading: () => l10n.habitDateLoading,
                      error: (_, _) => l10n.habitReadFailed,
                    ),
                  ),
                  onTap: widget.isEditing || _submitting
                      ? null
                      : _chooseStartsOn,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: HabitFormPage.saveButtonKey,
                onPressed: _submitting ? null : _save,
                child: Text(
                  _submitting ? l10n.habitSavingAction : l10n.habitSaveAction,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  AsyncValue<BusinessDate> _effectiveDate(
    HabitFormDraft draft,
    BusinessDate today,
  ) {
    if (!widget.isEditing) return AsyncData(draft.startsOn);
    if (draft.scheduleKind == HabitScheduleDraftKind.weekdays) {
      return AsyncData(draft.startsOn);
    }
    return ref.watch(habitScheduleEffectiveDateProvider(widget.habitId!));
  }

  String _effectiveDateLabel({
    required AppLocalizations l10n,
    required HabitFormDraft draft,
    required BusinessDate today,
    required BusinessDate date,
  }) {
    if (draft.scheduleKind != HabitScheduleDraftKind.weeklyQuota) {
      return l10n.habitEffectiveDateHint(date.toString());
    }
    final thisMonday = today.addDays(1 - today.weekday);
    if (date == thisMonday) {
      return l10n.habitEffectiveThisMonday(date.toString());
    }
    if (date == thisMonday.addDays(7)) {
      return l10n.habitEffectiveNextMonday(date.toString());
    }
    return l10n.habitEffectiveDateHint(date.toString());
  }

  void _changeRecordType(RecordType type) {
    final current = _draft!;
    final replacement =
        HabitFormDraft.defaults(
          recordType: type,
          unit: _defaultUnit(AppLocalizations.of(context), type),
          startsOn: current.startsOn,
        ).copyWith(
          name: _nameController.text,
          colorToken: current.colorToken,
          scheduleKind: current.scheduleKind,
          weekdaysMask: current.weekdaysMask,
          weeklyTargetDays: current.weeklyTargetDays,
        );
    setState(() => _setDraft(replacement));
  }

  Future<void> _chooseStartsOn() async {
    final draft = _draft!;
    final minimum = _minimumCreateStartsOn!;
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime(
        draft.startsOn.year,
        draft.startsOn.month,
        draft.startsOn.day,
      ),
      firstDate: DateTime(minimum.year, minimum.month, minimum.day),
      lastDate: DateTime(minimum.year + 5, minimum.month, minimum.day),
    );
    if (selected != null && mounted) {
      setState(
        () => _draft = draft.copyWith(
          startsOn: BusinessDate(selected.year, selected.month, selected.day),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context);
    final parsedTarget = _parseValue(
      _targetController.text,
      _draft!.recordType,
    );
    final parsedStep = _parseValue(_stepController.text, _draft!.recordType);
    final draft = _draft!.copyWith(
      name: _nameController.text,
      unit: _unitController.text,
      targetValueMilli: parsedTarget ?? 0,
      widgetStepMilli: parsedStep ?? 0,
    );
    final errors = draft.validate();
    if (errors.isNotEmpty) {
      setState(() {
        _draft = draft;
        _errorMessage = l10n.habitFormInvalidSummary;
      });
      _focusFirstError(errors);
      return;
    }
    setState(() {
      _draft = draft;
      _submitting = true;
      _errorMessage = null;
    });
    final controller = ref.read(habitManagementControllerProvider);
    var succeeded = false;
    try {
      if (widget.isEditing) {
        final effectiveDate =
            draft.scheduleKind == HabitScheduleDraftKind.weekdays
            ? draft.startsOn
            : await ref.read(
                habitScheduleEffectiveDateProvider(widget.habitId!).future,
              );
        if (!mounted) return;
        final scheduledDraft = draft.copyWith(startsOn: effectiveDate);
        final editResult = await controller.edit(
          habitId: widget.habitId!,
          draft: scheduledDraft,
          replaceSchedule: _scheduleChanged(scheduledDraft),
        );
        if (!mounted || _writeDidNotSucceed(editResult, controller)) return;
      } else {
        final habits = await ref.read(allHabitsProvider.future);
        if (!mounted) return;
        final activeOrders = habits
            .where((habit) => habit.status == HabitStatus.active)
            .map((habit) => habit.sortOrder);
        final sortOrder = activeOrders.isEmpty
            ? 0
            : activeOrders.reduce((a, b) => a > b ? a : b) + 1;
        final createResult = await controller.create(
          draft,
          sortOrder: sortOrder,
        );
        if (!mounted || _writeDidNotSucceed(createResult, controller)) return;
      }
      succeeded = true;
    } catch (error) {
      if (mounted) {
        final cause = _unwrapProviderException(error);
        _showFailureMessage(
          cause is AppFailure
              ? _localizedFailureMessage(l10n, cause)
              : l10n.habitReadFailed,
          resetSubmitting: false,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted || !succeeded) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(true);
    } else {
      GoRouter.maybeOf(context)?.go('/today');
    }
  }

  bool _writeDidNotSucceed(
    HabitManagementWriteResult result,
    HabitManagementController controller,
  ) {
    if (result == HabitManagementWriteResult.success) return false;
    final l10n = AppLocalizations.of(context);
    final message = switch (result) {
      HabitManagementWriteResult.busy => l10n.habitOperationBusy,
      HabitManagementWriteResult.failure => switch (controller.state) {
        HabitManagementFailure(:final failure) => _localizedFailureMessage(
          l10n,
          failure,
        ),
        _ => l10n.habitOperationFailed,
      },
      HabitManagementWriteResult.success => throw StateError(
        'Success is handled before message selection.',
      ),
    };
    if (mounted) {
      _showFailureMessage(message, resetSubmitting: false);
    }
    return true;
  }

  void _showFailureMessage(String message, {bool resetSubmitting = true}) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      if (resetSubmitting) _submitting = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_formScrollController.hasClients) {
        _formScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool _scheduleChanged(HabitFormDraft draft) {
    final original = _initialSchedule!;
    final kind = draft.scheduleKind == HabitScheduleDraftKind.weekdays
        ? ScheduleKind.weekdays
        : ScheduleKind.weeklyQuota;
    return original.kind != kind ||
        original.dailyTargetValueMilli != draft.targetValueMilli ||
        (kind == ScheduleKind.weekdays &&
            original.weekdaysMask != draft.weekdaysMask) ||
        (kind == ScheduleKind.weeklyQuota &&
            original.weeklyTargetDays != draft.weeklyTargetDays);
  }

  void _focusFirstError(Map<String, String> errors) {
    final firstError = errors.keys.first;
    final focus = switch (firstError) {
      'name' => _nameFocusNode,
      'unit' => _unitFocusNode,
      'targetValueMilli' => _targetFocusNode,
      'weekdaysMask' || 'weeklyTargetDays' => _scheduleFocusNode,
      'widgetStepMilli' => _stepFocusNode,
      _ => _nameFocusNode,
    };
    focus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = switch (firstError) {
        'name' => _nameAnchorKey.currentContext,
        'unit' => _unitAnchorKey.currentContext,
        'targetValueMilli' => _targetAnchorKey.currentContext,
        'weekdaysMask' ||
        'weeklyTargetDays' => _scheduleAnchorKey.currentContext,
        'widgetStepMilli' => _stepAnchorKey.currentContext,
        _ => _nameAnchorKey.currentContext,
      };
      if (context != null) Scrollable.ensureVisible(context, alignment: 0.1);
    });
  }
}

int? _parseValue(String value, RecordType type) {
  if (type == RecordType.boolean) return 1000;
  final normalized = value.trim();
  final multiplier = type == RecordType.duration ? 60000 : 1000;
  final match = _decimalPattern.firstMatch(normalized);
  if (match == null) return null;
  final integerPart = match.group(2) ?? '0';
  final fractionalPart = match.group(3) ?? match.group(4) ?? '';
  if (integerPart.length + fractionalPart.length > _maximumSignificandDigits) {
    return null;
  }
  final exponent = int.tryParse(match.group(5) ?? '0');
  if (exponent == null) return null;
  final magnitude = BigInt.parse('$integerPart$fractionalPart');
  var scaledMagnitude = magnitude * BigInt.from(multiplier);
  final decimalPlaces = fractionalPart.length - exponent;
  if (decimalPlaces <= 0) {
    final power = -decimalPlaces;
    if (power > 18) return null;
    scaledMagnitude *= BigInt.from(10).pow(power);
  } else {
    if (decimalPlaces > 400) return null;
    final denominator = BigInt.from(10).pow(decimalPlaces);
    final quotient = scaledMagnitude ~/ denominator;
    final remainder = scaledMagnitude.remainder(denominator);
    scaledMagnitude = remainder * BigInt.two >= denominator
        ? quotient + BigInt.one
        : quotient;
  }
  final scaled = match.group(1) == '-' ? -scaledMagnitude : scaledMagnitude;
  final minimum = BigInt.from(-9223372036854775808);
  final maximum = BigInt.from(9223372036854775807);
  if (scaled < minimum || scaled > maximum) return null;
  return scaled.toInt();
}

String _formatValue(int milli, RecordType type) {
  return type == RecordType.duration
      ? _formatRatio(milli, 60000, fractionalDigits: 6)
      : _formatRatio(milli, 1000, fractionalDigits: 3);
}

String _formatRatio(
  int numerator,
  int denominator, {
  required int fractionalDigits,
}) {
  final negative = numerator < 0;
  final magnitude = numerator.abs();
  var whole = magnitude ~/ denominator;
  final remainder = magnitude.remainder(denominator);
  if (remainder == 0) return '${negative ? '-' : ''}$whole';
  final scale = BigInt.from(10).pow(fractionalDigits).toInt();
  var fraction = (remainder * scale + denominator ~/ 2) ~/ denominator;
  if (fraction == scale) {
    whole += 1;
    fraction = 0;
  }
  final fractionText = fraction
      .toString()
      .padLeft(fractionalDigits, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${negative ? '-' : ''}$whole${fractionText.isEmpty ? '' : '.$fractionText'}';
}

final RegExp _decimalPattern = RegExp(
  r'^([+-]?)(?:(\d+)(?:\.(\d*))?|\.(\d+))(?:[eE]([+-]?\d+))?$',
);
const int _maximumSignificandDigits = 400;

String _defaultUnit(AppLocalizations l10n, RecordType type) => switch (type) {
  RecordType.boolean => l10n.habitDefaultUnitBoolean,
  RecordType.count => l10n.habitDefaultUnitCount,
  RecordType.number => l10n.habitDefaultUnitNumber,
  RecordType.duration => l10n.habitDefaultUnitDuration,
};

String _localizedFailureMessage(AppLocalizations l10n, AppFailure failure) =>
    switch (failure.code) {
      'habit_form_invalid' => l10n.habitFormWriteInvalidMessage,
      'habit_management_unexpected' => l10n.habitManagementUnexpectedMessage,
      _ => failure.userMessage,
    };

Object _unwrapProviderException(Object error) {
  var cause = error;
  while (cause is ProviderException) {
    cause = cause.exception;
  }
  return cause;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _SafeState extends StatelessWidget {
  const _SafeState({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Text(message)),
  );
}
