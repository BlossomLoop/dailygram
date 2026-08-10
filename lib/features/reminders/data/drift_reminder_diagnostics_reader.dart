import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/reminders/domain/reminder_diagnostics.dart';

final class DriftReminderDiagnosticsReader
    implements ReminderDiagnosticsReader {
  const DriftReminderDiagnosticsReader(this._database);

  final AppDatabase _database;

  @override
  Future<ReminderDiagnostics> read() async {
    final row = await (_database.select(
      _database.reminderRuntimeState,
    )..where((table) => table.singletonId.equals(1))).getSingle();
    return ReminderDiagnostics(
      requestedGeneration: row.requestedGeneration,
      completedGeneration: row.completedGeneration,
      scheduledCount: row.scheduledCount,
      retryCount: row.retryCount,
      capacityWaitingCount: row.capacityWaitingCount,
      lastResult: _result(row.lastResult),
      lastErrorCode: _error(row.lastErrorCode),
      lastRecoveryEvent: _recovery(row.lastRecoveryEvent),
      lastReconciledAtUtc: _utc(row.lastReconciledAtUtc),
      lastRecoveryAtUtc: _utc(row.lastRecoveryAtUtc),
    );
  }
}

ReminderDiagnosticsResult _result(String value) => switch (value) {
  'idle' => ReminderDiagnosticsResult.idle,
  'success' => ReminderDiagnosticsResult.success,
  'partial' => ReminderDiagnosticsResult.partial,
  'failure' => ReminderDiagnosticsResult.failure,
  _ => throw const FormatException('Unknown reminder diagnostics result.'),
};

ReminderDiagnosticsErrorCode? _error(String? value) => switch (value) {
  null => null,
  'reconcile_retry' => ReminderDiagnosticsErrorCode.reconcileRetry,
  'permission_blocked' => ReminderDiagnosticsErrorCode.permissionBlocked,
  'channel_blocked' => ReminderDiagnosticsErrorCode.channelBlocked,
  'payload_invalid' => ReminderDiagnosticsErrorCode.payloadInvalid,
  'capacity_waiting' => ReminderDiagnosticsErrorCode.capacityWaiting,
  _ => throw const FormatException('Unknown reminder diagnostics error.'),
};

ReminderDiagnosticsRecoveryEvent? _recovery(String? value) => switch (value) {
  null => null,
  'boot' => ReminderDiagnosticsRecoveryEvent.boot,
  'time_changed' => ReminderDiagnosticsRecoveryEvent.timeChanged,
  'timezone_changed' => ReminderDiagnosticsRecoveryEvent.timezoneChanged,
  'exact_alarm_permission_changed' =>
    ReminderDiagnosticsRecoveryEvent.exactAlarmPermissionChanged,
  _ => throw const FormatException('Unknown reminder recovery event.'),
};

DateTime? _utc(int? milliseconds) => milliseconds == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
