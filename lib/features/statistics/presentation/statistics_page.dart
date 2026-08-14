import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/widgets/statistics_summary_card.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class StatisticsPage extends ConsumerStatefulWidget {
  const StatisticsPage({super.key});

  @override
  ConsumerState<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends ConsumerState<StatisticsPage> {
  StatisticsPeriod _period = StatisticsPeriod.week;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(currentBusinessDateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.statisticsTab)),
      body: today.when(
        data: (date) => _buildForDate(date, l10n),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _StatisticsReadFailure(
          onRetry: () => ref.invalidate(currentBusinessDateProvider),
        ),
      ),
    );
  }

  Widget _buildForDate(BusinessDate today, AppLocalizations l10n) {
    final key = StatisticsPeriodKey(period: _period, anchorBusinessDate: today);
    final summary = ref.watch(statisticsOverviewProvider(key));
    final habits = ref.watch(allHabitsProvider);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverList.list(
            children: [
              _StatisticsPeriodControl(
                value: _period,
                onChanged: (value) => setState(() => _period = value),
              ),
              const SizedBox(height: 12),
              summary.when(
                data: (value) => StatisticsSummaryCard(value: value.aggregate),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => _StatisticsReadFailure(
                  onRetry: () =>
                      ref.invalidate(statisticsOverviewProvider(key)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.statisticsHabitListTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: habits.when(
            data: (values) => values.isEmpty
                ? SliverToBoxAdapter(child: Text(l10n.statisticsNoHabits))
                : SliverList.builder(
                    itemCount: values.length,
                    itemBuilder: (context, index) {
                      final habit = values[index];
                      return ListTile(
                        title: Text(habit.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_status(l10n, habit.status)),
                            if (summary.value?.byHabit[habit.id]
                                case final value?)
                              Text(_habitPeriodSummary(l10n, value)),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/statistics/${habit.id}'),
                      );
                    },
                  ),
            loading: () => const SliverToBoxAdapter(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => SliverToBoxAdapter(
              child: _StatisticsReadFailure(
                onRetry: () => ref.invalidate(allHabitsProvider),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatisticsPeriodControl extends StatelessWidget {
  const _StatisticsPeriodControl({
    required this.value,
    required this.onChanged,
  });

  final StatisticsPeriod value;
  final ValueChanged<StatisticsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SegmentedButton<StatisticsPeriod>(
      segments: [
        ButtonSegment(
          value: StatisticsPeriod.week,
          label: Text(l10n.statisticsWeekPeriod),
        ),
        ButtonSegment(
          value: StatisticsPeriod.month,
          label: Text(l10n.statisticsMonthPeriod),
        ),
      ],
      selected: {value},
      onSelectionChanged: (values) => onChanged(values.single),
    );
  }
}

class _StatisticsReadFailure extends StatelessWidget {
  const _StatisticsReadFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.statisticsReadFailed),
        TextButton(onPressed: onRetry, child: Text(l10n.retryAction)),
      ],
    );
  }
}

String _status(AppLocalizations l10n, HabitStatus status) => switch (status) {
  HabitStatus.active => l10n.habitStatusActive,
  HabitStatus.paused => l10n.habitStatusPaused,
  HabitStatus.archived => l10n.habitStatusArchived,
};

String _habitPeriodSummary(AppLocalizations l10n, PeriodStatistics value) {
  if (value.targetUnits == 0) return l10n.statisticsNotApplicable;
  final units = l10n.statisticsCompletedUnits(
    value.completedUnits,
    value.targetUnits,
  );
  return value.provisional
      ? '$units · ${l10n.statisticsProvisionalShort}'
      : units;
}
