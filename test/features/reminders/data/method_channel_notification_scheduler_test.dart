import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/data/method_channel_notification_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.dailygram.reminder/methods');
  const scheduler = MethodChannelNotificationScheduler(channel: channel);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('decodes capacity and all four capability facts', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          return switch (call.method) {
            'capacity' => 128,
            'capabilities' => <String, Object?>{
              'runtimePermissionGranted': true,
              'appNotificationsEnabled': false,
              'channelEnabled': true,
              'exactSchedulingAvailable': false,
            },
            _ => throw MissingPluginException(),
          };
        });

    expect(await scheduler.capacity(), 128);
    final capabilities = await scheduler.capabilities();
    expect(capabilities.runtimePermissionGranted, isTrue);
    expect(capabilities.appNotificationsEnabled, isFalse);
    expect(capabilities.channelEnabled, isTrue);
    expect(capabilities.exactSchedulingAvailable, isFalse);
    expect(capabilities.notificationsAllowed, isFalse);
    expect(capabilities.canDisplay, isFalse);
  });

  test('sends the closed schedule request and decodes actual mode', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return <String, Object?>{
            'code': 'scheduled',
            'actualMode': 'ordinary',
          };
        });

    final result = await scheduler.schedule(
      NotificationScheduleRequest(
        id: r'dg1|habit/a b|2026-08-09|primary|0',
        revision: 7,
        fireAtUtc: DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
        expiresAtUtc: DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
        payloadVersion: 1,
        payloadJson:
            r'{"id":"dg1|habit/a b|2026-08-09|primary|0","habit_id":"habit/a b","habit_name":"Move","kind":"primary","business_date":"2026-08-09","payload_version":1,"schedule_revision":7}',
        preferredMode: NotificationScheduleMode.exact,
      ),
    );

    expect(result.code, ScheduleResultCode.scheduled);
    expect(result.actualMode, NotificationScheduleMode.ordinary);
    expect(calls.single.method, 'schedule');
    expect(calls.single.arguments, <String, Object?>{
      'id': r'dg1|habit/a b|2026-08-09|primary|0',
      'revision': 7,
      'fireAtUtcMillis': 1000,
      'expiresAtUtcMillis': 2000,
      'payloadVersion': 1,
      'payloadJson':
          r'{"id":"dg1|habit/a b|2026-08-09|primary|0","habit_id":"habit/a b","habit_name":"Move","kind":"primary","business_date":"2026-08-09","payload_version":1,"schedule_revision":7}',
      'preferredMode': 'exact',
    });
  });

  test('sends only stable identity when cancelling', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          captured = call;
          return <String, Object?>{'code': 'notFound'};
        });

    final result = await scheduler.cancel(
      const NotificationCancelRequest(id: 'stable', revision: 9),
    );

    expect(result.code, CancelResultCode.notFound);
    expect(captured?.method, 'cancel');
    expect(captured?.arguments, <String, Object?>{
      'id': 'stable',
      'revision': 9,
    });
  });

  test('fails closed for malformed platform results', () async {
    for (final malformed in <Object?>[
      <String, Object?>{
        'runtimePermissionGranted': true,
        'appNotificationsEnabled': true,
        'channelEnabled': true,
        'exactSchedulingAvailable': true,
        'unexpected': true,
      },
      <String, Object?>{
        'runtimePermissionGranted': 1,
        'appNotificationsEnabled': true,
        'channelEnabled': true,
        'exactSchedulingAvailable': true,
      },
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(scheduler.capabilities(), throwsFormatException);
    }

    for (final malformed in <Object?>[
      <String, Object?>{'code': 'futureCode'},
      <String, Object?>{'code': 'scheduled', 'actualMode': 'futureMode'},
      <String, Object?>{'code': 'platformFailure', 'actualMode': 'ordinary'},
      <String, Object?>{'code': 'scheduled', 'actualMode': 'ordinary', 'x': 1},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(scheduler.schedule(_request()), throwsFormatException);
    }

    for (final malformed in <Object?>[
      <String, Object?>{'code': 'futureCode'},
      <String, Object?>{'code': 'cancelled', 'unexpected': true},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(
        scheduler.cancel(const NotificationCancelRequest(id: 'a', revision: 1)),
        throwsFormatException,
      );
    }
  });
}

NotificationScheduleRequest _request() => NotificationScheduleRequest(
  id: 'a',
  revision: 1,
  fireAtUtc: DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
  expiresAtUtc: DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true),
  payloadVersion: 1,
  payloadJson:
      r'{"id":"a","habit_id":"h","habit_name":null,"kind":"primary","business_date":"2026-08-09","payload_version":1,"schedule_revision":1}',
  preferredMode: NotificationScheduleMode.ordinary,
);
