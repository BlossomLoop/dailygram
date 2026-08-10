import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/presentation/record_value_codec.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class TodayHabitCard extends StatelessWidget {
  const TodayHabitCard({
    required this.item,
    required this.pending,
    required this.failureMessage,
    required this.onRecord,
    required this.onOpenDetails,
    super.key,
  });

  final TodayHabitItem item;
  final bool pending;
  final String? failureMessage;
  final VoidCallback onRecord;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final statusLabel = item.isComplete
        ? l10n.todayCompleteStatus
        : l10n.todayIncompleteStatus;
    final progress = item.targetValueMilli == 0
        ? 0.0
        : (item.valueMilli / item.targetValueMilli).clamp(0.0, 1.0);

    return Card(
      key: ValueKey('today-card-${item.habit.id}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('today-details-${item.habit.id}'),
        onTap: onOpenDetails,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.habit.name,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    label: statusLabel,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.isComplete
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(statusLabel),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.todayValueProgress(
                  formatRecordValue(item.valueMilli, item.habit.recordType),
                  formatRecordValue(
                    item.targetValueMilli,
                    item.habit.recordType,
                  ),
                  item.habit.unit,
                ),
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              Semantics(
                label: statusLabel,
                value: '${(progress * 100).round()}%',
                child: LinearProgressIndicator(value: progress),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.todayWeeklyProgress(
                  item.weeklyCompletedDays,
                  item.weeklyTargetDays,
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (item.isReminderDue) ...[
                const SizedBox(height: 10),
                Semantics(
                  label: l10n.todayReminderDueHint,
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        const Icon(Icons.schedule, size: 18),
                        const SizedBox(width: 6),
                        Text(l10n.todayReminderDueHint),
                      ],
                    ),
                  ),
                ),
              ],
              if (failureMessage case final message?) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: ValueKey('today-action-${item.habit.id}'),
                  onPressed: pending ? null : onRecord,
                  icon: pending
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(_actionIcon),
                  label: Text(
                    pending ? l10n.todaySavingAction : _actionLabel(l10n),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData get _actionIcon => switch (item.habit.recordType) {
    RecordType.boolean => item.isComplete ? Icons.undo : Icons.check,
    RecordType.count || RecordType.number || RecordType.duration => Icons.add,
  };

  String _actionLabel(AppLocalizations l10n) {
    return switch (item.habit.recordType) {
      RecordType.boolean =>
        item.isComplete
            ? l10n.todayBooleanUndoAction
            : l10n.todayBooleanCompleteAction,
      RecordType.count => l10n.todayCountAction,
      RecordType.number || RecordType.duration => l10n.todayIncrementAction(
        formatRecordValue(item.habit.widgetStepMilli, item.habit.recordType),
        item.habit.unit,
      ),
    };
  }
}
