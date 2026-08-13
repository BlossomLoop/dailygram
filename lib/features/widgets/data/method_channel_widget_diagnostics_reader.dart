import 'package:dailygram/features/widgets/domain/widget_diagnostics.dart';
import 'package:flutter/services.dart';

final class MethodChannelWidgetDiagnosticsReader
    implements WidgetDiagnosticsReader {
  const MethodChannelWidgetDiagnosticsReader({
    this.channel = const MethodChannel('com.dailygram.reminder/widgets'),
  });

  static const _expectedKeys = <String>{
    'configuredCount',
    'liveTodayCount',
    'liveSingleCount',
    'staleBindingCount',
    'lastResult',
    'lastUpdatedAtUtc',
  };

  final MethodChannel channel;

  @override
  Future<WidgetDiagnostics> read() async {
    final response = await channel.invokeMethod<Object?>(
      'readWidgetDiagnostics',
    );
    if (response is! Map ||
        response.length != _expectedKeys.length ||
        !response.keys.every(_expectedKeys.contains)) {
      throw const FormatException('Invalid widget diagnostics response.');
    }

    final configuredCount = _readCount(response, 'configuredCount');
    final liveTodayCount = _readCount(response, 'liveTodayCount');
    final liveSingleCount = _readCount(response, 'liveSingleCount');
    final staleBindingCount = _readCount(response, 'staleBindingCount');
    final lastResult = switch (response['lastResult']) {
      'idle' => WidgetDiagnosticsResult.idle,
      'success' => WidgetDiagnosticsResult.success,
      'database_busy' => WidgetDiagnosticsResult.databaseBusy,
      'database_missing' => WidgetDiagnosticsResult.databaseMissing,
      'upgrade_required' => WidgetDiagnosticsResult.upgradeRequired,
      'error' => WidgetDiagnosticsResult.error,
      _ => throw const FormatException('Invalid widget diagnostics response.'),
    };
    final timestamp = response['lastUpdatedAtUtc'];
    if (lastResult == WidgetDiagnosticsResult.idle
        ? timestamp != null
        : timestamp is! int || timestamp < 0) {
      throw const FormatException('Invalid widget diagnostics response.');
    }

    return WidgetDiagnostics(
      configuredCount: configuredCount,
      liveTodayCount: liveTodayCount,
      liveSingleCount: liveSingleCount,
      staleBindingCount: staleBindingCount,
      lastResult: lastResult,
      lastUpdatedAtUtc: timestamp == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true),
    );
  }

  int _readCount(Map<Object?, Object?> response, String key) {
    final value = response[key];
    if (value is! int || value < 0) {
      throw const FormatException('Invalid widget diagnostics response.');
    }
    return value;
  }
}
