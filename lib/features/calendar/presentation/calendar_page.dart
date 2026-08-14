import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/calendar/presentation/widgets/business_month_grid.dart';
import 'package:dailygram/features/calendar/presentation/widgets/calendar_day_details.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  CalendarMonthKey? _month;
  BusinessDate? _selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(currentBusinessDateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.calendarTab)),
      body: today.when(
        data: (businessDate) {
          _month ??= CalendarMonthKey(businessDate.year, businessDate.month);
          if (_selected == null &&
              _month!.year == businessDate.year &&
              _month!.month == businessDate.month) {
            _selected = businessDate;
          }
          return _buildMonth(_month!, l10n);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _CalendarReadFailure(
          message: l10n.calendarReadFailed,
          retryLabel: l10n.retryAction,
          onRetry: () => ref.invalidate(currentBusinessDateProvider),
        ),
      ),
    );
  }

  Widget _buildMonth(CalendarMonthKey month, AppLocalizations l10n) {
    final projection = ref.watch(calendarMonthProvider(month));
    return projection.when(
      skipLoadingOnRefresh: projection.hasValue,
      skipError: projection.hasValue,
      data: (value) => CustomScrollView(
        slivers: [
          if (projection.hasError)
            SliverToBoxAdapter(
              child: _CalendarRefreshFailure(
                message: l10n.calendarReadFailed,
                retryLabel: l10n.retryAction,
                onRetry: () => ref.invalidate(calendarMonthProvider(month)),
              ),
            ),
          SliverToBoxAdapter(child: _monthHeader(month, l10n)),
          SliverToBoxAdapter(
            child: BusinessMonthGrid(
              value: value,
              selected: _selected,
              onSelected: (date) => setState(() => _selected = date),
            ),
          ),
          CalendarDayDetails(
            day: _selected == null ? null : value.day(_selected!),
            onEdit: (habit) {
              final date = _selected;
              if (date == null || !habit.canEdit) return;
              context.push('/habits/${habit.habitId}/history/$date');
            },
          ),
        ],
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _CalendarReadFailure(
        message: l10n.calendarReadFailed,
        retryLabel: l10n.retryAction,
        onRetry: () => ref.invalidate(calendarMonthProvider(month)),
      ),
    );
  }

  Widget _monthHeader(CalendarMonthKey month, AppLocalizations l10n) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          key: const ValueKey('calendar-previous-month'),
          tooltip: l10n.calendarPreviousMonth,
          onPressed: _canChangeMonth(-1) ? () => _changeMonth(-1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            l10n.calendarMonthTitle(month.year, month.month),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          key: const ValueKey('calendar-next-month'),
          tooltip: l10n.calendarNextMonth,
          onPressed: _canChangeMonth(1) ? () => _changeMonth(1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  void _changeMonth(int delta) {
    final current = _month!;
    final zeroBased = current.year * 12 + current.month - 1 + delta;
    final year = zeroBased ~/ 12;
    final month = zeroBased % 12 + 1;
    setState(() {
      _month = CalendarMonthKey(year, month);
      _selected = null;
    });
  }

  bool _canChangeMonth(int delta) {
    final current = _month!;
    final zeroBased = current.year * 12 + current.month - 1 + delta;
    try {
      CalendarMonthKey(zeroBased ~/ 12, zeroBased % 12 + 1);
      return true;
    } on ArgumentError {
      return false;
    }
  }
}

class _CalendarRefreshFailure extends StatelessWidget {
  const _CalendarRefreshFailure({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(message)),
            TextButton(onPressed: onRetry, child: Text(retryLabel)),
          ],
        ),
      ),
    );
  }
}

class _CalendarReadFailure extends StatelessWidget {
  const _CalendarReadFailure({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          FilledButton.tonal(onPressed: onRetry, child: Text(retryLabel)),
        ],
      ),
    );
  }
}
