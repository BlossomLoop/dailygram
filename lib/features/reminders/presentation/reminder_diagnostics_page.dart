import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/widget_providers.dart';
import 'package:dailygram/features/reminders/application/reminder_diagnostics_controller.dart';
import 'package:dailygram/features/reminders/domain/reminder_diagnostics.dart';
import 'package:dailygram/features/widgets/domain/widget_diagnostics.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReminderDiagnosticsPage extends ConsumerStatefulWidget {
  const ReminderDiagnosticsPage({super.key});

  @override
  ConsumerState<ReminderDiagnosticsPage> createState() =>
      _ReminderDiagnosticsPageState();
}

class _ReminderDiagnosticsPageState
    extends ConsumerState<ReminderDiagnosticsPage> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      ref.read(reminderDiagnosticsControllerProvider).load,
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final controller = ref.watch(reminderDiagnosticsControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(localizations.reminderDiagnosticsTitle)),
      body: switch (controller.state) {
        ReminderDiagnosticsLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
        ReminderDiagnosticsLoadFailure() => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  localizations.reminderDiagnosticsReadFailed,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => unawaited(controller.retry()),
                  child: Text(localizations.retryAction),
                ),
              ],
            ),
          ),
        ),
        ReminderDiagnosticsReady state => _DiagnosticsBody(
          diagnostics: state.diagnostics,
        ),
      },
    );
  }
}

class _DiagnosticsBody extends ConsumerWidget {
  const _DiagnosticsBody({required this.diagnostics});

  final ReminderDiagnostics diagnostics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localizations = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!diagnostics.hasRuntimeData)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(localizations.reminderDiagnosticsNoData),
            ),
          Text(
            localizations.reminderRequestedGeneration(
              diagnostics.requestedGeneration,
            ),
          ),
          Text(
            localizations.reminderCompletedGeneration(
              diagnostics.completedGeneration,
            ),
          ),
          Text(
            localizations.reminderScheduledCount(diagnostics.scheduledCount),
          ),
          Text(localizations.reminderRetryCount(diagnostics.retryCount)),
          Text(
            localizations.reminderCapacityWaitingCount(
              diagnostics.capacityWaitingCount,
            ),
          ),
          const SizedBox(height: 12),
          Text(_lastResult(localizations, diagnostics.lastResult)),
          Text(_lastError(localizations, diagnostics.lastErrorCode)),
          Text(_lastRecovery(localizations, diagnostics.lastRecoveryEvent)),
          if (diagnostics.lastReconciledAtUtc != null)
            Text(
              localizations.reminderLastReconciledAt(
                _formatLocalDateTime(context, diagnostics.lastReconciledAtUtc!),
              ),
            ),
          if (diagnostics.lastRecoveryAtUtc != null)
            Text(
              localizations.reminderLastRecoveryAt(
                _formatLocalDateTime(context, diagnostics.lastRecoveryAtUtc!),
              ),
            ),
          const SizedBox(height: 24),
          Text(
            localizations.widgetDiagnosticsSectionTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          switch (ref.watch(widgetDiagnosticsProvider)) {
            AsyncData(:final value) => _WidgetDiagnosticsContent(value),
            AsyncError() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(localizations.widgetDiagnosticsReadFailed),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => ref.invalidate(widgetDiagnosticsProvider),
                  child: Text(localizations.widgetDiagnosticsRetry),
                ),
              ],
            ),
            _ => const Align(
              alignment: Alignment.centerLeft,
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          },
        ],
      ),
    );
  }
}

class _WidgetDiagnosticsContent extends StatelessWidget {
  const _WidgetDiagnosticsContent(this.diagnostics);

  final WidgetDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(localizations.widgetConfiguredCount(diagnostics.configuredCount)),
        Text(localizations.widgetLiveTodayCount(diagnostics.liveTodayCount)),
        Text(localizations.widgetLiveSingleCount(diagnostics.liveSingleCount)),
        Text(
          localizations.widgetStaleBindingCount(diagnostics.staleBindingCount),
        ),
        Text(_widgetLastResult(localizations, diagnostics.lastResult)),
        if (diagnostics.lastUpdatedAtUtc case final lastUpdatedAtUtc?)
          Text(
            localizations.widgetLastUpdatedAt(
              _formatLocalDateTime(context, lastUpdatedAtUtc),
            ),
          ),
      ],
    );
  }
}

String _widgetLastResult(
  AppLocalizations localizations,
  WidgetDiagnosticsResult result,
) => switch (result) {
  WidgetDiagnosticsResult.idle => localizations.reminderLastResultIdle,
  WidgetDiagnosticsResult.success => localizations.widgetLastResultSuccess,
  WidgetDiagnosticsResult.databaseBusy => localizations.widgetLastResultBusy,
  WidgetDiagnosticsResult.databaseMissing =>
    localizations.widgetLastResultDatabaseMissing,
  WidgetDiagnosticsResult.upgradeRequired =>
    localizations.widgetLastResultUpgradeRequired,
  WidgetDiagnosticsResult.error => localizations.widgetLastResultError,
};

String _lastResult(
  AppLocalizations localizations,
  ReminderDiagnosticsResult result,
) => switch (result) {
  ReminderDiagnosticsResult.idle => localizations.reminderLastResultIdle,
  ReminderDiagnosticsResult.success => localizations.reminderLastResultSuccess,
  ReminderDiagnosticsResult.partial => localizations.reminderLastResultPartial,
  ReminderDiagnosticsResult.failure => localizations.reminderLastResultFailure,
};

String _lastError(
  AppLocalizations localizations,
  ReminderDiagnosticsErrorCode? code,
) => switch (code) {
  null => localizations.reminderLastErrorNone,
  ReminderDiagnosticsErrorCode.reconcileRetry =>
    localizations.reminderLastErrorRetry,
  ReminderDiagnosticsErrorCode.permissionBlocked =>
    localizations.reminderLastErrorPermission,
  ReminderDiagnosticsErrorCode.channelBlocked =>
    localizations.reminderLastErrorChannel,
  ReminderDiagnosticsErrorCode.payloadInvalid =>
    localizations.reminderLastErrorPayload,
  ReminderDiagnosticsErrorCode.capacityWaiting =>
    localizations.reminderLastErrorCapacity,
};

String _lastRecovery(
  AppLocalizations localizations,
  ReminderDiagnosticsRecoveryEvent? event,
) => switch (event) {
  null => localizations.reminderLastRecoveryNone,
  ReminderDiagnosticsRecoveryEvent.boot =>
    localizations.reminderLastRecoveryBoot,
  ReminderDiagnosticsRecoveryEvent.timeChanged =>
    localizations.reminderLastRecoveryTime,
  ReminderDiagnosticsRecoveryEvent.timezoneChanged =>
    localizations.reminderLastRecoveryTimezone,
  ReminderDiagnosticsRecoveryEvent.exactAlarmPermissionChanged =>
    localizations.reminderLastRecoveryExact,
};

String _formatLocalDateTime(BuildContext context, DateTime utc) {
  final local = utc.toLocal();
  final material = MaterialLocalizations.of(context);
  final date = material.formatFullDate(local);
  final time = material.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '$date $time';
}
