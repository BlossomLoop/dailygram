import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/app/theme/app_theme.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DailyGramApp extends ConsumerWidget {
  const DailyGramApp({this.router, super.key});

  final GoRouter? router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref
        .watch(appPreferencesProvider)
        .maybeWhen(
          data: (preferences) => toFlutterThemeMode(preferences.themeMode),
          orElse: () => ThemeMode.system,
        );

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router ?? appRouter,
    );
  }
}

ThemeMode toFlutterThemeMode(AppThemePreference value) => switch (value) {
  AppThemePreference.system => ThemeMode.system,
  AppThemePreference.light => ThemeMode.light,
  AppThemePreference.dark => ThemeMode.dark,
};
