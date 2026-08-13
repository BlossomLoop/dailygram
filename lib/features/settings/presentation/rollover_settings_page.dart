import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RolloverSettingsPage extends ConsumerStatefulWidget {
  const RolloverSettingsPage({super.key});

  @override
  ConsumerState<RolloverSettingsPage> createState() =>
      _RolloverSettingsPageState();
}

class _RolloverSettingsPageState extends ConsumerState<RolloverSettingsPage> {
  int? _draftMinute;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final preferences = ref.watch(appPreferencesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.rolloverSettingsTitle)),
      body: preferences.when(
        data: (value) {
          final selectedMinute = _draftMinute ?? value.rolloverMinute;
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  localizations.rolloverSettingsDescription,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(localizations.rolloverTimeLabel),
                  trailing: Text(
                    _formatMinute(selectedMinute),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  onTap: _saving ? null : () => _chooseTime(selectedMinute),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving
                      ? null
                      : () => _save(selectedMinute, value.rolloverMinute),
                  child: Text(localizations.saveAction),
                ),
              ],
            ),
          );
        },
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

  Future<void> _chooseTime(int minuteOfDay) async {
    final localizations = AppLocalizations.of(context);
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60),
      helpText: localizations.rolloverTimePickerHelp,
      cancelText: localizations.cancelAction,
      confirmText: localizations.confirmAction,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (selected != null && mounted) {
      setState(() => _draftMinute = selected.hour * 60 + selected.minute);
    }
  }

  Future<void> _save(int selectedMinute, int persistedMinute) async {
    if (_saving) {
      return;
    }
    if (selectedMinute == persistedMinute) {
      setState(() => _draftMinute = null);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setRolloverMinute(selectedMinute);
      refreshWidgetsBestEffort(ref.read(widgetRefreshGatewayProvider));
      if (mounted) {
        setState(() => _draftMinute = null);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _draftMinute = null);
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

String _formatMinute(int minuteOfDay) {
  final hour = minuteOfDay ~/ 60;
  final minute = minuteOfDay % 60;
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}
