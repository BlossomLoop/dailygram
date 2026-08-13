import 'package:dailygram/features/widgets/data/method_channel_widget_gateway.dart';
import 'package:dailygram/features/widgets/domain/widget_launch_target.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.dailygram/widgets');
  late MethodChannelWidgetGateway gateway;

  setUp(() {
    gateway = MethodChannelWidgetGateway(channel: channel);
  });

  tearDown(() async {
    await gateway.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('parses only exact closed today and habit maps', () async {
    final replies = <Object?>[
      {'kind': 'today', 'payloadVersion': 1},
      {'kind': 'habit', 'habitId': 'habit', 'payloadVersion': 1},
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => replies.removeAt(0));

    expect(
      await gateway.takePendingTarget(),
      const WidgetLaunchTarget.today(payloadVersion: 1),
    );
    expect(
      await gateway.takePendingTarget(),
      const WidgetLaunchTarget.habit(habitId: 'habit', payloadVersion: 1),
    );
  });

  test('rejects route and malformed future payloads', () async {
    for (final payload in <Object?>[
      {'kind': 'today', 'payloadVersion': 1, 'route': '/private'},
      {'kind': 'habit', 'habitId': '', 'payloadVersion': 1},
      {'kind': 'future', 'payloadVersion': 2},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => payload);
      expect(gateway.takePendingTarget(), throwsFormatException);
    }
  });

  test('availability callback is exact and independent', () async {
    final available = gateway.pendingTargetAvailable.first;
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('widgetLaunchTargetAvailable'),
          ),
          (_) {},
        );
    await available;
  });
}
