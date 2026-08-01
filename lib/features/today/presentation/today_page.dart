import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  static const habitsButtonKey = ValueKey('today-all-habits');
  static const createHabitButtonKey = ValueKey('today-create-habit');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.todayTab),
        actions: [
          IconButton(
            key: createHabitButtonKey,
            tooltip: l10n.createHabitTitle,
            onPressed: () => context.push('/habits/new'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.foundationPlaceholder, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton.tonalIcon(
                key: habitsButtonKey,
                onPressed: () => context.push('/habits'),
                icon: const Icon(Icons.checklist),
                label: Text(l10n.habitsTitle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
