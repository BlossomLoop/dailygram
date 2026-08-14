import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/widgets/statistics_point_list.dart';
import 'package:dailygram/features/statistics/presentation/widgets/statistics_trend_chart.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HabitStatisticsPage extends ConsumerStatefulWidget {
  const HabitStatisticsPage({
    required this.habitId,
    this.initialPeriod = StatisticsPeriod.week,
    super.key,
  });

  final String habitId;
  final StatisticsPeriod initialPeriod;

  @override
  ConsumerState<HabitStatisticsPage> createState() =>
      _HabitStatisticsPageState();
}

class _HabitStatisticsPageState extends ConsumerState<HabitStatisticsPage> {
  late StatisticsPeriod _period;

  @override
  void initState() {
    super.initState();
    _period = widget.initialPeriod;
  }

  @override
  void didUpdateWidget(covariant HabitStatisticsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPeriod != oldWidget.initialPeriod) {
      _period = widget.initialPeriod;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final habit = ref.watch(habitByIdProvider(widget.habitId));
    final today = ref.watch(currentBusinessDateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.statisticsTab)),
      body: habit.when(
        data: (value) => value == null
            ? Center(child: Text(l10n.habitNotFound))
            : today.when(
                data: (date) => _buildContent(value, date, l10n),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => _DetailReadFailure(
                  onRetry: () => ref.invalidate(currentBusinessDateProvider),
                ),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _DetailReadFailure(
          onRetry: () => ref.invalidate(habitByIdProvider(widget.habitId)),
        ),
      ),
    );
  }

  Widget _buildContent(Habit habit, BusinessDate today, AppLocalizations l10n) {
    final trendKey = HabitTrendKey(
      habitId: habit.id,
      period: _period,
      anchorBusinessDate: today,
    );
    final lifetime = ref.watch(
      habitLifetimeProvider(HabitLifetimeKey(habit.id)),
    );
    final trend = ref.watch(habitTrendProvider(trendKey));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(habit.name, style: Theme.of(context).textTheme.headlineSmall),
        Text(
          l10n.statisticsHabitSubtitle(
            _habitStatus(l10n, habit.status),
            _recordType(l10n, habit.recordType),
          ),
        ),
        const SizedBox(height: 12),
        lifetime.when(
          data: (value) => value == null
              ? Text(l10n.habitNotFound)
              : _LifetimeCards(value: value),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _DetailReadFailure(
            onRetry: () => ref.invalidate(
              habitLifetimeProvider(HabitLifetimeKey(habit.id)),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<StatisticsPeriod>(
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
          selected: {_period},
          onSelectionChanged: _selectPeriod,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.statisticsTrendTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        trend.when(
          data: (points) {
            if (points == null) return Text(l10n.habitNotFound);
            if (points.isEmpty) return Text(l10n.statisticsTrendInsufficient);
            return Column(
              children: [
                StatisticsTrendChart(
                  recordType: habit.recordType,
                  unit: habit.unit,
                  points: points,
                ),
                Semantics(
                  container: true,
                  sortKey: OrdinalSortKey(1),
                  child: StatisticsPointList(
                    recordType: habit.recordType,
                    unit: habit.unit,
                    points: points,
                  ),
                ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _DetailReadFailure(
            onRetry: () => ref.invalidate(habitTrendProvider(trendKey)),
          ),
        ),
      ],
    );
  }

  void _selectPeriod(Set<StatisticsPeriod> values) {
    final selected = values.single;
    setState(() => _period = selected);
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final current = GoRouterState.of(context).uri;
    router.replace(
      current.replace(queryParameters: {'period': selected.name}).toString(),
    );
  }
}

class _LifetimeCards extends StatelessWidget {
  const _LifetimeCards({required this.value});

  final HabitLifetimeStatistics value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final continuity = value.continuityUnit == ContinuityUnit.week
        ? l10n.statisticsWeeks
        : l10n.statisticsDays;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _LifetimeCard(
          label: l10n.statisticsCumulativeHabitDays,
          value: l10n.statisticsDays(value.cumulativeAchievedHabitDays),
        ),
        _LifetimeCard(
          label: l10n.statisticsCurrentContinuity,
          value: continuity(value.currentContinuity),
        ),
        _LifetimeCard(
          label: l10n.statisticsLongestContinuity,
          value: continuity(value.longestContinuity),
        ),
      ],
    );
  }
}

class _LifetimeCard extends StatelessWidget {
  const _LifetimeCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(label), Text(value)],
        ),
      ),
    );
  }
}

class _DetailReadFailure extends StatelessWidget {
  const _DetailReadFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Text(l10n.statisticsReadFailed),
        TextButton(onPressed: onRetry, child: Text(l10n.retryAction)),
      ],
    );
  }
}

String _habitStatus(AppLocalizations l10n, HabitStatus status) =>
    switch (status) {
      HabitStatus.active => l10n.habitStatusActive,
      HabitStatus.paused => l10n.habitStatusPaused,
      HabitStatus.archived => l10n.habitStatusArchived,
    };

String _recordType(AppLocalizations l10n, RecordType type) => switch (type) {
  RecordType.boolean => l10n.habitRecordBoolean,
  RecordType.count => l10n.habitRecordCount,
  RecordType.number => l10n.habitRecordNumber,
  RecordType.duration => l10n.habitRecordDuration,
};
