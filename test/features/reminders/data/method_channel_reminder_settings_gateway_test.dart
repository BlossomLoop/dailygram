import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/features/reminders/data/method_channel_reminder_settings_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.dailygram.reminder/settings-test');
  const gateway = MethodChannelReminderSettingsGateway(channel: channel);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('decodes the closed settings snapshot and sends no arguments', () async {
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          captured = call;
          return <String, Object?>{
            'permissionStatus': 'permanentlyDenied',
            'appNotificationsEnabled': false,
            'channelEnabled': true,
            'exactSchedulingAvailable': false,
          };
        });

    final value = await gateway.readCapabilities();

    expect(captured?.method, 'settingsSnapshot');
    expect(captured?.arguments, isNull);
    expect(value.permissionStatus, ReminderPermissionStatus.permanentlyDenied);
    expect(value.appNotificationsEnabled, isFalse);
    expect(value.channelEnabled, isTrue);
    expect(value.exactSchedulingAvailable, isFalse);
  });

  test(
    'permission request is closed and returns the resulting status',
    () async {
      MethodCall? captured;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            captured = call;
            return <String, Object?>{'permissionStatus': 'allowed'};
          });

      expect(
        await gateway.requestNotificationPermission(),
        ReminderPermissionStatus.allowed,
      );
      expect(captured?.method, 'requestNotificationPermission');
      expect(captured?.arguments, isNull);
    },
  );

  test('opens each system settings destination with no arguments', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });

    await gateway.openAppNotificationSettings();
    await gateway.openChannelSettings();
    await gateway.openExactAlarmSettings();
    await gateway.openBatterySettings();

    expect(calls.map((call) => call.method), [
      'openAppNotificationSettings',
      'openChannelSettings',
      'openExactAlarmSettings',
      'openBatterySettings',
    ]);
    expect(calls.every((call) => call.arguments == null), isTrue);
  });

  for (final entry in <String, ReminderTestNotificationResultCode>{
    'scheduled': ReminderTestNotificationResultCode.scheduled,
    'permissionBlocked': ReminderTestNotificationResultCode.permissionBlocked,
    'appBlocked': ReminderTestNotificationResultCode.appBlocked,
    'channelBlocked': ReminderTestNotificationResultCode.channelBlocked,
    'platformFailure': ReminderTestNotificationResultCode.platformFailure,
  }.entries) {
    test('decodes test reminder result ${entry.key}', () async {
      MethodCall? captured;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            captured = call;
            return <String, Object?>{'code': entry.key};
          });

      expect(await gateway.scheduleTestReminder(), entry.value);
      expect(captured?.method, 'scheduleTestReminder');
      expect(captured?.arguments, isNull);
    });
  }

  test('capacity delegates to the existing closed native method', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => 128);

    expect(await gateway.readCapacity(), 128);
  });

  test('fails closed for malformed or extended platform values', () async {
    for (final malformed in <Object?>[
      <String, Object?>{
        'permissionStatus': 'allowed',
        'appNotificationsEnabled': true,
        'channelEnabled': true,
        'exactSchedulingAvailable': true,
        'raw': 'private',
      },
      <String, Object?>{
        'permissionStatus': 'future',
        'appNotificationsEnabled': true,
        'channelEnabled': true,
        'exactSchedulingAvailable': true,
      },
      <String, Object?>{
        'permissionStatus': 'denied',
        'appNotificationsEnabled': 1,
        'channelEnabled': true,
        'exactSchedulingAvailable': true,
      },
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(gateway.readCapabilities(), throwsFormatException);
    }

    for (final malformed in <Object?>[
      <String, Object?>{'permissionStatus': 'future'},
      <String, Object?>{'permissionStatus': 'allowed', 'extra': true},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(
        gateway.requestNotificationPermission(),
        throwsFormatException,
      );
    }

    for (final malformed in <Object?>[
      <String, Object?>{'code': 'future'},
      <String, Object?>{'code': 'scheduled', 'extra': true},
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => malformed);
      await expectLater(gateway.scheduleTestReminder(), throwsFormatException);
    }
  });
}
