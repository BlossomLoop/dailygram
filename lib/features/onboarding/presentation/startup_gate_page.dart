import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class StartupGatePage extends ConsumerStatefulWidget {
  const StartupGatePage({super.key});

  static const routePath = '/startup';
  static const retryButtonKey = ValueKey('startup-retry-button');

  @override
  ConsumerState<StartupGatePage> createState() => _StartupGatePageState();
}

class _StartupGatePageState extends ConsumerState<StartupGatePage> {
  String? _scheduledTarget;
  int _navigationGeneration = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ref
        .watch(appPreferencesProvider)
        .when(
          data: (preferences) {
            _scheduleNavigation(
              preferences.onboardingComplete ? '/today' : '/onboarding',
            );
            return _LoadingState(label: l10n.startupLoadingLabel);
          },
          loading: () => _LoadingState(label: l10n.startupLoadingLabel),
          error: (error, _) => _ErrorState(
            message: error is AppFailure
                ? error.userMessage
                : l10n.startupReadFailedMessage,
            onRetry: _retry,
          ),
        );
  }

  void _scheduleNavigation(String target) {
    if (_scheduledTarget == target) return;
    _scheduledTarget = target;
    final generation = ++_navigationGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _navigationGeneration) return;
      final currentPath = GoRouterState.of(context).uri.path;
      if (currentPath != StartupGatePage.routePath || currentPath == target) {
        return;
      }
      context.go(target);
    });
  }

  void _retry() {
    _scheduledTarget = null;
    _navigationGeneration += 1;
    ref.invalidate(appPreferencesProvider);
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Semantics(
          label: label,
          liveRegion: true,
          child: const CircularProgressIndicator(),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(liveRegion: true, child: Text(message)),
                const SizedBox(height: 16),
                FilledButton(
                  key: StartupGatePage.retryButtonKey,
                  onPressed: onRetry,
                  child: Text(l10n.retryAction),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
