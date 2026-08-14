import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class StatisticsSummaryCard extends StatelessWidget {
  const StatisticsSummaryCard({required this.value, super.key});

  final PeriodStatistics value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rate = value.completionRate;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.statisticsCompletionRate,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              rate == null
                  ? l10n.statisticsNotApplicable
                  : '${(rate * 100).round()}%',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.statisticsCompletedUnits(
                value.completedUnits,
                value.targetUnits,
              ),
            ),
            Text(l10n.statisticsEligibleHabits(value.eligibleHabitCount)),
            if (value.eligibleHabitCount == 0)
              Text(l10n.statisticsDataInsufficient),
            if (value.provisional) Text(l10n.statisticsProvisional),
          ],
        ),
      ),
    );
  }
}
