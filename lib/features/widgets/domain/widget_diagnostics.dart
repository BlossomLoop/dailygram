enum WidgetDiagnosticsResult {
  idle,
  success,
  databaseBusy,
  databaseMissing,
  upgradeRequired,
  error,
}

final class WidgetDiagnostics {
  const WidgetDiagnostics({
    required this.configuredCount,
    required this.liveTodayCount,
    required this.liveSingleCount,
    required this.staleBindingCount,
    required this.lastResult,
    required this.lastUpdatedAtUtc,
  });

  final int configuredCount;
  final int liveTodayCount;
  final int liveSingleCount;
  final int staleBindingCount;
  final WidgetDiagnosticsResult lastResult;
  final DateTime? lastUpdatedAtUtc;
}

abstract interface class WidgetDiagnosticsReader {
  Future<WidgetDiagnostics> read();
}
