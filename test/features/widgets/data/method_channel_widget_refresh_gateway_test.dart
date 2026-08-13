import 'package:dailygram/features/widgets/data/method_channel_widget_refresh_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.dailygram/widget-refresh');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('requests the single native refresh method with no arguments', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          captured = call;
          return null;
        });

    await const MethodChannelWidgetRefreshGateway(channel: channel).refresh();

    expect(captured?.method, 'refreshWidgets');
    expect(captured?.arguments, isNull);
  });

  test('rejects a non-null native success payload', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => <String, Object?>{'status': 'success'},
        );

    expect(
      const MethodChannelWidgetRefreshGateway(channel: channel).refresh(),
      throwsFormatException,
    );
  });

  test(
    'preserves the closed platform failure for the caller to report',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'widget_refresh_failed');
          });

      expect(
        const MethodChannelWidgetRefreshGateway(channel: channel).refresh(),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'code',
            'widget_refresh_failed',
          ),
        ),
      );
    },
  );
}
