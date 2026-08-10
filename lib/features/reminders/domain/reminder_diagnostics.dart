enum ReminderDiagnosticsResult { idle, success, partial, failure }

enum ReminderDiagnosticsErrorCode {
  reconcileRetry,
  permissionBlocked,
  channelBlocked,
  payloadInvalid,
  capacityWaiting,
}

enum ReminderDiagnosticsRecoveryEvent {
  boot,
  timeChanged,
  timezoneChanged,
  exactAlarmPermissionChanged,
}

final class ReminderDiagnostics {
  const ReminderDiagnostics({
    required this.requestedGeneration,
    required this.completedGeneration,
    required this.scheduledCount,
    required this.retryCount,
    required this.capacityWaitingCount,
    required this.lastResult,
    required this.lastErrorCode,
    required this.lastRecoveryEvent,
    required this.lastReconciledAtUtc,
    required this.lastRecoveryAtUtc,
  });

  final int requestedGeneration;
  final int completedGeneration;
  final int scheduledCount;
  final int retryCount;
  final int capacityWaitingCount;
  final ReminderDiagnosticsResult lastResult;
  final ReminderDiagnosticsErrorCode? lastErrorCode;
  final ReminderDiagnosticsRecoveryEvent? lastRecoveryEvent;
  final DateTime? lastReconciledAtUtc;
  final DateTime? lastRecoveryAtUtc;

  bool get hasRuntimeData =>
      requestedGeneration != 0 ||
      completedGeneration != 0 ||
      scheduledCount != 0 ||
      retryCount != 0 ||
      capacityWaitingCount != 0 ||
      lastResult != ReminderDiagnosticsResult.idle ||
      lastErrorCode != null ||
      lastRecoveryEvent != null ||
      lastReconciledAtUtc != null ||
      lastRecoveryAtUtc != null;
}

abstract interface class ReminderDiagnosticsReader {
  Future<ReminderDiagnostics> read();
}
