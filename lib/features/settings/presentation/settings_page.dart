import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.settingsTab)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(localizations.appearanceSettingsTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/appearance'),
          ),
          ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: Text(localizations.rolloverSettingsTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/rollover'),
          ),
        ],
      ),
    );
  }
}
