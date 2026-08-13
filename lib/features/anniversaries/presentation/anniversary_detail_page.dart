import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_presentation_format.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AnniversaryDetailPage extends ConsumerWidget {
  const AnniversaryDetailPage({required this.anniversaryId, super.key});

  final String anniversaryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(anniversaryDetailProjectionProvider(anniversaryId));
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.anniversaryTitle),
        actions: [
          IconButton(
            tooltip: l10n.anniversaryEditAction,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            onPressed: () => context.push('/anniversaries/$anniversaryId/edit'),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.anniversaryReadFailed)),
        data: (projection) => projection == null
            ? Center(child: Text(l10n.anniversaryNotFound))
            : _Detail(projection),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.value);

  final AnniversaryProjection value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final anniversary = value.anniversary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          anniversary.name,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(anniversaryRuleText(l10n, anniversary.dateSpec)),
        Text(anniversaryDateText(anniversary.dateSpec)),
        const SizedBox(height: 16),
        Text(
          anniversaryDaysText(l10n, value),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (value.previousDate != null)
          Text(
            l10n.anniversaryPreviousDate(localDateText(value.previousDate!)),
          ),
        if (value.nextDate != null)
          Text(l10n.anniversaryNextDate(localDateText(value.nextDate!))),
        const SizedBox(height: 24),
        Text(
          l10n.anniversaryRemindersLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (anniversary.status == AnniversaryStatus.archived)
          Text(l10n.anniversaryArchivedRemindersInactive)
        else if (anniversary.reminders.isEmpty)
          Text(l10n.anniversaryNoReminders)
        else
          for (final reminder in anniversary.reminders)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                reminder.enabled
                    ? Icons.notifications_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: Text(
                reminder.enabled
                    ? l10n.anniversaryReminderSummary(
                        reminder.daysBefore,
                        minuteOfDayText(reminder.minuteOfDay),
                      )
                    : '${l10n.anniversaryReminderSummary(reminder.daysBefore, minuteOfDayText(reminder.minuteOfDay))} · ${l10n.anniversaryReminderDisabled}',
              ),
            ),
      ],
    );
  }
}
