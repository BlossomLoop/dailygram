import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HabitDetailPage extends ConsumerStatefulWidget {
  const HabitDetailPage({required this.habitId, super.key});

  final String habitId;

  @override
  ConsumerState<HabitDetailPage> createState() => _HabitDetailPageState();
}

class _HabitDetailPageState extends ConsumerState<HabitDetailPage> {
  bool _writing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final habit = ref.watch(habitByIdProvider(widget.habitId));
    final schedule = ref.watch(habitScheduleForEditProvider(widget.habitId));
    final reminder = ref.watch(habitReminderConfigProvider(widget.habitId));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.habitDetailTitle)),
      body: _buildBody(l10n, habit, schedule, reminder),
    );
  }

  Widget _buildBody(
    AppLocalizations l10n,
    AsyncValue<Habit?> habit,
    AsyncValue<HabitScheduleVersion?> schedule,
    AsyncValue<ReminderConfig> reminder,
  ) {
    if (habit.isLoading || schedule.isLoading || reminder.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (habit.hasError || schedule.hasError || reminder.hasError) {
      return _ReadFailure(
        onRetry: () {
          ref.invalidate(habitByIdProvider(widget.habitId));
          ref.invalidate(habitScheduleForEditProvider(widget.habitId));
          ref.invalidate(habitReminderConfigProvider(widget.habitId));
        },
      );
    }
    final habitValue = habit.value;
    if (habitValue == null) return _MissingHabit(onBack: _backToHabits);
    final scheduleValue = schedule.value;
    if (scheduleValue == null) {
      return _ReadFailure(
        onRetry: () =>
            ref.invalidate(habitScheduleForEditProvider(widget.habitId)),
      );
    }
    return _buildDetail(l10n, habitValue, scheduleValue, reminder.requireValue);
  }

  Widget _buildDetail(
    AppLocalizations l10n,
    Habit habit,
    HabitScheduleVersion schedule,
    ReminderConfig reminder,
  ) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(habit.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          _DetailRow(
            label: l10n.habitDetailType,
            value: _recordType(l10n, habit.recordType),
          ),
          _DetailRow(
            label: l10n.habitDetailTarget,
            value:
                '${_formatTarget(habit.recordType, schedule.dailyTargetValueMilli)} ${habit.unit}',
          ),
          _DetailRow(label: l10n.habitDetailUnit, value: habit.unit),
          _DetailRow(
            label: l10n.habitDetailSchedule,
            value: _schedule(l10n, schedule),
          ),
          _DetailRow(
            label: l10n.habitDetailEffectiveDate,
            value: schedule.effectiveFrom.toString(),
          ),
          _DetailRow(
            label: l10n.habitDetailStatus,
            value: _status(l10n, habit.status),
          ),
          _DetailRow(
            label: l10n.habitDetailReminder,
            value: _reminderSummary(l10n, reminder),
          ),
          const SizedBox(height: 20),
          FilledButton.tonalIcon(
            onPressed: _writing ? null : () => _chooseHistoricalDate(habit),
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(l10n.historicalRecordTitle),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _writing
                ? null
                : () => context.push('/statistics/${habit.id}'),
            icon: const Icon(Icons.insights_outlined),
            label: Text('查看${l10n.statisticsTab}'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _writing
                ? null
                : () => context.push('/habits/${habit.id}/edit'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(l10n.editHabitTitle),
          ),
          const SizedBox(height: 12),
          ..._statusActions(l10n, habit),
        ],
      ),
    );
  }

  List<Widget> _statusActions(AppLocalizations l10n, Habit habit) {
    final actions = <Widget>[];
    if (habit.status == HabitStatus.active) {
      actions.add(
        _actionButton(
          l10n.pauseHabitAction,
          () => _confirmAndRun(
            label: l10n.pauseHabitAction,
            operation: () =>
                ref.read(habitManagementControllerProvider).pause(habit.id),
          ),
        ),
      );
    } else if (habit.status == HabitStatus.paused) {
      actions.add(
        _actionButton(
          l10n.resumeHabitAction,
          () => _confirmAndRun(
            label: l10n.resumeHabitAction,
            operation: () =>
                ref.read(habitManagementControllerProvider).resume(habit.id),
          ),
        ),
      );
    } else {
      actions.add(
        _actionButton(
          l10n.restoreHabitAction,
          () => _confirmAndRun(
            label: l10n.restoreHabitAction,
            operation: () =>
                ref.read(habitManagementControllerProvider).restore(habit.id),
          ),
        ),
      );
    }
    if (habit.status != HabitStatus.archived) {
      actions
        ..add(const SizedBox(height: 12))
        ..add(
          _actionButton(
            l10n.archiveHabitAction,
            () => _confirmAndRun(
              label: l10n.archiveHabitAction,
              operation: () =>
                  ref.read(habitManagementControllerProvider).archive(habit.id),
            ),
          ),
        );
    } else {
      actions
        ..add(const SizedBox(height: 24))
        ..add(
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: _writing ? null : () => _deletePermanently(habit.id),
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(l10n.deleteHabitPermanentlyAction),
          ),
        );
    }
    return actions;
  }

  Widget _actionButton(String label, VoidCallback onPressed) =>
      FilledButton.tonal(
        onPressed: _writing ? null : onPressed,
        child: Text(label),
      );

  Future<void> _confirmAndRun({
    required String label,
    required Future<HabitManagementWriteResult> Function() operation,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text(l10n.habitOperationConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.confirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(operation);
  }

  Future<void> _chooseHistoricalDate(Habit habit) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      final today = await ref.read(currentBusinessDateProvider.future);
      if (!mounted) return;
      if (habit.startsOn > today) {
        _showMessage(AppLocalizations.of(context).habitNotStartedYet);
        return;
      }
      setState(() => _writing = false);
      final selected = await showDatePicker(
        context: context,
        initialDate: DateTime(today.year, today.month, today.day),
        firstDate: DateTime(
          habit.startsOn.year,
          habit.startsOn.month,
          habit.startsOn.day,
        ),
        lastDate: DateTime(today.year, today.month, today.day),
      );
      if (selected != null && mounted) {
        final date = BusinessDate(selected.year, selected.month, selected.day);
        await context.push('/habits/${habit.id}/history/$date');
      }
    } catch (_) {
      if (mounted) {
        _showMessage(AppLocalizations.of(context).habitOperationFailed);
      }
    } finally {
      if (mounted && _writing) setState(() => _writing = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _deletePermanently(String habitId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteHabitPermanentlyTitle),
        content: Text(l10n.deleteHabitPermanentlyMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancelAction),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteHabitPermanentlyAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await _run(
      () => ref.read(habitManagementControllerProvider).delete(habitId),
    );
    if (result == HabitManagementWriteResult.success && mounted) {
      _backToHabits();
    }
  }

  Future<HabitManagementWriteResult> _run(
    Future<HabitManagementWriteResult> Function() operation,
  ) async {
    if (_writing) return HabitManagementWriteResult.busy;
    setState(() => _writing = true);
    final result = await operation();
    if (!mounted) return result;
    final l10n = AppLocalizations.of(context);
    setState(() => _writing = false);
    final message = switch (result) {
      HabitManagementWriteResult.success => null,
      HabitManagementWriteResult.failure => l10n.habitOperationFailed,
      HabitManagementWriteResult.busy => l10n.habitOperationBusy,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    return result;
  }

  void _backToHabits() {
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/habits');
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value),
  );
}

class _MissingHabit extends StatelessWidget {
  const _MissingHabit({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppLocalizations.of(context).habitNotFound),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onBack,
          child: Text(AppLocalizations.of(context).backToHabitsAction),
        ),
      ],
    ),
  );
}

class _ReadFailure extends StatelessWidget {
  const _ReadFailure({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(AppLocalizations.of(context).habitReadFailed),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).retryAction),
        ),
      ],
    ),
  );
}

String _recordType(AppLocalizations l10n, RecordType value) => switch (value) {
  RecordType.boolean => l10n.habitRecordBoolean,
  RecordType.count => l10n.habitRecordCount,
  RecordType.number => l10n.habitRecordNumber,
  RecordType.duration => l10n.habitRecordDuration,
};

String _status(AppLocalizations l10n, HabitStatus value) => switch (value) {
  HabitStatus.active => l10n.habitStatusActive,
  HabitStatus.paused => l10n.habitStatusPaused,
  HabitStatus.archived => l10n.habitStatusArchived,
};

String _schedule(AppLocalizations l10n, HabitScheduleVersion value) {
  if (value.kind == ScheduleKind.weeklyQuota) {
    return l10n.habitScheduleWeeklyQuotaSummary(value.weeklyTargetDays);
  }
  final weekdayNames = [
    l10n.habitWeekMonday,
    l10n.habitWeekTuesday,
    l10n.habitWeekWednesday,
    l10n.habitWeekThursday,
    l10n.habitWeekFriday,
    l10n.habitWeekSaturday,
    l10n.habitWeekSunday,
  ];
  final selected = [
    for (var index = 0; index < weekdayNames.length; index++)
      if (value.weekdaysMask & (1 << index) != 0) weekdayNames[index],
  ];
  return l10n.habitScheduleWeekdaysSummary(
    selected.join(l10n.habitWeekdaySeparator),
  );
}

String _reminderSummary(AppLocalizations l10n, ReminderConfig value) {
  if (!value.enabled) return l10n.habitReminderDisabledSummary;
  final times = value.minuteOfDays.map(_formatReminderMinute).join('、');
  return l10n.habitReminderEnabledSummary(
    times,
    value.followUpCount,
    value.followUpIntervalMinutes,
  );
}

String _formatReminderMinute(int minuteOfDay) {
  final hour = minuteOfDay ~/ 60;
  final minute = minuteOfDay % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

String _formatMilli(int value) {
  if (value % 1000 == 0) return '${value ~/ 1000}';
  return (value / 1000)
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

String _formatTarget(RecordType recordType, int value) {
  if (recordType != RecordType.duration) return _formatMilli(value);
  if (value % 60000 == 0) return '${value ~/ 60000}';
  return (value / 60000)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
