import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  static const startButtonKey = ValueKey('onboarding-start-button');

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  bool _pending = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.onboardingTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                children: [
                  Text(
                    l10n.onboardingIntroduction,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  _OnboardingBenefit(
                    icon: Icons.lock_outline,
                    title: l10n.onboardingLocalDataTitle,
                    body: l10n.onboardingLocalDataBody,
                  ),
                  const SizedBox(height: 12),
                  _OnboardingBenefit(
                    icon: Icons.notifications_outlined,
                    title: l10n.onboardingReminderTitle,
                    body: l10n.onboardingReminderBody,
                  ),
                  const SizedBox(height: 12),
                  _OnboardingBenefit(
                    icon: Icons.backup_outlined,
                    title: l10n.onboardingBackupTitle,
                    body: l10n.onboardingBackupBody,
                  ),
                ],
              ),
            ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: OnboardingPage.startButtonKey,
                  onPressed: _pending ? null : _completeOnboarding,
                  child: Text(
                    _pending
                        ? l10n.onboardingStartingAction
                        : l10n.onboardingStartAction,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _completeOnboarding() async {
    if (_pending) return;
    final repository = ref.read(appSettingsRepositoryProvider);
    final unknownErrorMessage = AppLocalizations.of(
      context,
    ).onboardingWriteFailedMessage;
    setState(() {
      _pending = true;
      _errorMessage = null;
    });
    try {
      await repository.setOnboardingComplete(true);
      if (!mounted) return;
      context.go('/habits/new');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _errorMessage = error is AppFailure
            ? error.userMessage
            : unknownErrorMessage;
      });
    }
  }
}

class _OnboardingBenefit extends StatelessWidget {
  const _OnboardingBenefit({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(body),
          ],
        ),
      ),
    );
  }
}
