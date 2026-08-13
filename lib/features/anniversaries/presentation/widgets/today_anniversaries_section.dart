import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_card.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class TodayAnniversariesSection extends StatelessWidget {
  const TodayAnniversariesSection({
    required this.values,
    required this.onOpen,
    required this.onOpenAll,
    required this.onCreate,
    super.key,
  });

  final List<AnniversaryProjection> values;
  final ValueChanged<String> onOpen;
  final VoidCallback onOpenAll;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.todayAnniversariesTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: onOpenAll,
              child: Text(l10n.todayOpenAnniversaries),
            ),
          ],
        ),
        if (values.isEmpty)
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.event_outlined),
            label: Text(l10n.todayAddAnniversary),
          )
        else
          for (final value in values)
            AnniversaryCard(
              value: value,
              onTap: () => onOpen(value.anniversary.id),
            ),
      ],
    );
  }
}

class TodayAnniversariesFailure extends StatelessWidget {
  const TodayAnniversariesFailure({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.anniversaryReadFailed),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: onRetry, child: Text(l10n.retryAction)),
            ],
          ),
        ),
      ),
    );
  }
}
