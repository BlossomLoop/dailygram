import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppearanceSettingsPage extends ConsumerStatefulWidget {
  const AppearanceSettingsPage({super.key});

  @override
  ConsumerState<AppearanceSettingsPage> createState() =>
      _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState
    extends ConsumerState<AppearanceSettingsPage> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final preferences = ref.watch(appPreferencesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.appearanceSettingsTitle)),
      body: preferences.when(
        data: (value) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                localizations.themeSettingsLabel,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            RadioGroup<AppThemePreference>(
              groupValue: value.themeMode,
              onChanged: _saving
                  ? (_) {}
                  : (themeMode) {
                      if (themeMode != null && themeMode != value.themeMode) {
                        _saveTheme(themeMode);
                      }
                    },
              child: Column(
                children: [
                  RadioListTile<AppThemePreference>(
                    value: AppThemePreference.system,
                    enabled: !_saving,
                    title: Text(localizations.themeSystemLabel),
                  ),
                  RadioListTile<AppThemePreference>(
                    value: AppThemePreference.light,
                    enabled: !_saving,
                    title: Text(localizations.themeLightLabel),
                  ),
                  RadioListTile<AppThemePreference>(
                    value: AppThemePreference.dark,
                    enabled: !_saving,
                    title: Text(localizations.themeDarkLabel),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              title: Text(localizations.languageSettingsLabel),
              subtitle: Text(localizations.simplifiedChineseLabel),
            ),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(localizations.settingsReadFailedMessage),
          ),
        ),
      ),
    );
  }

  Future<void> _saveTheme(AppThemePreference themeMode) async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(appSettingsRepositoryProvider).setThemeMode(themeMode);
    } catch (_) {
      if (mounted) {
        _showFailure();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showFailure() {
    final localizations = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(localizations.settingsWriteFailedMessage)),
      );
  }
}
