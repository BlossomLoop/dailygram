import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/app/theme/app_theme.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DailyGramApp extends ConsumerStatefulWidget {
  const DailyGramApp({this.router, super.key});

  final GoRouter? router;

  @override
  ConsumerState<DailyGramApp> createState() => _DailyGramAppState();
}

class _DailyGramAppState extends ConsumerState<DailyGramApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _coordinateReminderLifecycle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _coordinateReminderLifecycle();
    }
  }

  void _coordinateReminderLifecycle() {
    unawaited(ref.read(reminderLifecycleResumeProvider)());
    unawaited(ref.read(statisticsExternalResumeProvider)());
    refreshWidgetsBestEffort(ref.read(widgetRefreshGatewayProvider));
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref
        .watch(appPreferencesProvider)
        .maybeWhen(
          data: (preferences) => toFlutterThemeMode(preferences.themeMode),
          orElse: () => ThemeMode.system,
        );

    return MaterialApp.router(
      restorationScopeId: 'dailygram-app',
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: widget.router ?? appRouter,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

ThemeMode toFlutterThemeMode(AppThemePreference value) => switch (value) {
  AppThemePreference.system => ThemeMode.system,
  AppThemePreference.light => ThemeMode.light,
  AppThemePreference.dark => ThemeMode.dark,
};
