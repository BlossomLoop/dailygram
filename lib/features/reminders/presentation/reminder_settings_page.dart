import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ReminderSettingsPage extends ConsumerStatefulWidget {
  const ReminderSettingsPage({super.key});

  @override
  ConsumerState<ReminderSettingsPage> createState() =>
      _ReminderSettingsPageState();
}

class _ReminderSettingsPageState extends ConsumerState<ReminderSettingsPage> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(ref.read(reminderSettingsControllerProvider).load);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final controller = ref.watch(reminderSettingsControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(localizations.reminderSettingsTitle)),
      body: switch (controller.state) {
        ReminderSettingsLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
        ReminderSettingsLoadFailure() => _ReadFailure(
          message: localizations.reminderSettingsReadFailed,
          retryLabel: localizations.retryAction,
          onRetry: controller.retry,
        ),
        ReminderSettingsReady state => _SettingsBody(
          state: state,
          controller: controller,
        ),
      },
    );
  }
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody({required this.state, required this.controller});

  final ReminderSettingsReady state;
  final ReminderSettingsController controller;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final snapshot = state.snapshot;
    final actionMessage = _actionMessage(localizations, state);
    final testMessage = _testMessage(localizations, state.testReminderResult);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _StatusLine(text: _permissionText(localizations, snapshot)),
        _StatusLine(
          text: snapshot.appNotificationsEnabled
              ? localizations.reminderAppNotificationsEnabled
              : localizations.reminderAppNotificationsDisabled,
        ),
        _StatusLine(
          text: snapshot.channelEnabled
              ? localizations.reminderChannelEnabled
              : localizations.reminderChannelDisabled,
        ),
        _StatusLine(
          text: snapshot.exactSchedulingAvailable
              ? localizations.reminderExactAvailable
              : localizations.reminderExactUnavailable,
        ),
        _StatusLine(
          text: localizations.reminderCapacitySummary(
            snapshot.enabledHabitCount,
            snapshot.capacity,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          localizations.reminderPrecisionSection,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        SegmentedButton<ReminderPrecisionMode>(
          segments: [
            ButtonSegment(
              value: ReminderPrecisionMode.ordinary,
              label: Text(localizations.reminderPrecisionOrdinary),
            ),
            ButtonSegment(
              value: ReminderPrecisionMode.exactPreferred,
              label: Text(localizations.reminderPrecisionExactPreferred),
            ),
          ],
          selected: {snapshot.precisionMode},
          onSelectionChanged: state.busy
              ? null
              : (values) =>
                    unawaited(controller.setPrecisionMode(values.single)),
        ),
        const SizedBox(height: 16),
        if (snapshot.permissionStatus != ReminderPermissionStatus.allowed)
          _ActionTile(
            icon: Icons.notifications_active_outlined,
            label: localizations.reminderRequestPermission,
            enabled: !state.busy,
            onTap: controller.requestNotificationPermission,
          ),
        _ActionTile(
          icon: Icons.settings_outlined,
          label: localizations.reminderOpenAppSettings,
          enabled: !state.busy,
          onTap: () => controller.openSystemSettings(
            ReminderSystemSettingsDestination.appNotifications,
          ),
        ),
        _ActionTile(
          icon: Icons.tune_outlined,
          label: localizations.reminderOpenChannelSettings,
          enabled: !state.busy,
          onTap: () => controller.openSystemSettings(
            ReminderSystemSettingsDestination.channel,
          ),
        ),
        _ActionTile(
          icon: Icons.alarm_outlined,
          label: localizations.reminderOpenExactSettings,
          enabled: !state.busy,
          onTap: () => controller.openSystemSettings(
            ReminderSystemSettingsDestination.exactAlarm,
          ),
        ),
        _ActionTile(
          icon: Icons.battery_saver_outlined,
          label: localizations.reminderOpenBatterySettings,
          enabled: !state.busy,
          onTap: () => controller.openSystemSettings(
            ReminderSystemSettingsDestination.battery,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(localizations.reminderXiaomiGuidance),
        ),
        FilledButton.icon(
          onPressed: state.busy
              ? null
              : () => unawaited(controller.sendTestReminder()),
          icon: const Icon(Icons.notification_add_outlined),
          label: Text(localizations.reminderSendTestNotification),
        ),
        if (testMessage != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(testMessage),
            ),
          ),
        if (actionMessage != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(actionMessage),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/settings/diagnostics'),
          icon: const Icon(Icons.monitor_heart_outlined),
          label: Text(localizations.reminderDiagnosticsTitle),
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(text),
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Future<Object?> Function() onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.open_in_new),
    enabled: enabled,
    onTap: enabled ? () => unawaited(onTap()) : null,
  );
}

class _ReadFailure extends StatelessWidget {
  const _ReadFailure({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => unawaited(onRetry()),
            child: Text(retryLabel),
          ),
        ],
      ),
    ),
  );
}

String _permissionText(
  AppLocalizations localizations,
  ReminderSettingsSnapshot snapshot,
) => switch (snapshot.permissionStatus) {
  ReminderPermissionStatus.allowed => localizations.reminderPermissionAllowed,
  ReminderPermissionStatus.denied => localizations.reminderPermissionDenied,
  ReminderPermissionStatus.permanentlyDenied =>
    localizations.reminderPermissionPermanentlyDenied,
};

String? _actionMessage(
  AppLocalizations localizations,
  ReminderSettingsReady state,
) => switch (state.lastActionResult) {
  ReminderSettingsActionResult.platformFailure ||
  ReminderSettingsActionResult.saveFailed =>
    localizations.reminderSettingsActionFailed,
  ReminderSettingsActionResult.coordinationDeferred =>
    localizations.reminderSettingsCoordinationDeferred,
  _ => null,
};

String? _testMessage(
  AppLocalizations localizations,
  ReminderTestNotificationResultCode? result,
) => switch (result) {
  ReminderTestNotificationResultCode.scheduled =>
    localizations.reminderTestScheduled,
  ReminderTestNotificationResultCode.permissionBlocked =>
    localizations.reminderTestPermissionBlocked,
  ReminderTestNotificationResultCode.appBlocked =>
    localizations.reminderTestAppBlocked,
  ReminderTestNotificationResultCode.channelBlocked =>
    localizations.reminderTestChannelBlocked,
  ReminderTestNotificationResultCode.platformFailure =>
    localizations.reminderTestPlatformFailure,
  null => null,
};
