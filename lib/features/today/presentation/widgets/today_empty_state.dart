import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class TodayEmptyState extends StatelessWidget {
  const TodayEmptyState({
    required this.onCreateHabit,
    required this.onOpenHabits,
    required this.onCreateAnniversary,
    required this.allHabitsButtonKey,
    super.key,
  });

  final VoidCallback onCreateHabit;
  final VoidCallback onOpenHabits;
  final VoidCallback onCreateAnniversary;
  final Key allHabitsButtonKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_outline, size: 64, color: colors.primary),
              const SizedBox(height: 20),
              Text(
                l10n.todayEmptyTitle,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.todayEmptyBody,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onCreateHabit,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.todayCreateFirstHabit),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onCreateAnniversary,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(l10n.todayAddAnniversary),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: allHabitsButtonKey,
                  onPressed: onOpenHabits,
                  icon: const Icon(Icons.checklist),
                  label: Text(l10n.habitsTitle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
