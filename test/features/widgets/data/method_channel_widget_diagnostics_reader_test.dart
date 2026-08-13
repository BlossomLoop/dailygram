import 'package:dailygram/features/widgets/data/method_channel_widget_diagnostics_reader.dart';
import 'package:dailygram/features/widgets/domain/widget_diagnostics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.dailygram/widget-diagnostics');
  const payload = <String, Object?>{
    'configuredCount': 3,
    'liveTodayCount': 2,
    'liveSingleCount': 1,
    'staleBindingCount': 4,
    'lastResult': 'database_busy',
    'lastUpdatedAtUtc': 1786435200000,
  };

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reads only the closed widget health snapshot', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          captured = call;
          return payload;
        });

    final diagnostics = await const MethodChannelWidgetDiagnosticsReader(
      channel: channel,
    ).read();

    expect(captured?.method, 'readWidgetDiagnostics');
    expect(captured?.arguments, isNull);
    expect(diagnostics.configuredCount, 3);
    expect(diagnostics.liveTodayCount, 2);
    expect(diagnostics.liveSingleCount, 1);
    expect(diagnostics.staleBindingCount, 4);
    expect(diagnostics.lastResult, WidgetDiagnosticsResult.databaseBusy);
    expect(diagnostics.lastUpdatedAtUtc, DateTime.utc(2026, 8, 11, 8));
  });

  test('accepts only idle with a null timestamp', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => <String, Object?>{
            ...payload,
            'lastResult': 'idle',
            'lastUpdatedAtUtc': null,
          },
        );

    final diagnostics = await const MethodChannelWidgetDiagnosticsReader(
      channel: channel,
    ).read();

    expect(diagnostics.lastResult, WidgetDiagnosticsResult.idle);
    expect(diagnostics.lastUpdatedAtUtc, isNull);

    for (final invalid in <Map<String, Object?>>[
      {...payload, 'lastResult': 'idle'},
      {...payload, 'lastUpdatedAtUtc': null},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => invalid);
      expect(
        const MethodChannelWidgetDiagnosticsReader(channel: channel).read(),
        throwsFormatException,
      );
    }
  });

  test('rejects unknown result codes, invalid counts and timestamps', () async {
    for (final invalid in <Map<String, Object?>>[
      {...payload, 'lastResult': 'raw_sqlite_exception'},
      {...payload, 'configuredCount': -1},
      {...payload, 'lastUpdatedAtUtc': -1},
      {...payload, 'liveTodayCount': 1.0},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => invalid);
      expect(
        const MethodChannelWidgetDiagnosticsReader(channel: channel).read(),
        throwsFormatException,
      );
    }
  });

  test(
    'rejects any extra sensitive or future field without reflecting it',
    () async {
      for (final sensitive in const [
        'habitId',
        'name',
        'payload',
        'rawException',
      ]) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              channel,
              (_) async => {...payload, sensitive: 'private-value'},
            );
        final error = await _capture(
          const MethodChannelWidgetDiagnosticsReader(channel: channel).read,
        );
        expect(error, isA<FormatException>());
        expect(error.toString(), isNot(contains('private-value')));
        expect(error.toString(), isNot(contains(sensitive)));
      }
    },
  );
}

Future<Object> _capture(Future<Object?> Function() action) async {
  try {
    await action();
  } catch (error) {
    return error;
  }
  throw StateError('Expected failure.');
}
