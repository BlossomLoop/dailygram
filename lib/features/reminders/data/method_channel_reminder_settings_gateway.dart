import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:flutter/services.dart';

final class MethodChannelReminderSettingsGateway
    implements ReminderSettingsGateway {
  const MethodChannelReminderSettingsGateway({
    this.channel = const MethodChannel('com.dailygram.reminder/methods'),
  });

  final MethodChannel channel;

  @override
  Future<ReminderPlatformCapabilities> readCapabilities() async {
    final value = _exactMap(
      await channel.invokeMethod<Object?>('settingsSnapshot'),
      const {
        'permissionStatus',
        'appNotificationsEnabled',
        'channelEnabled',
        'exactSchedulingAvailable',
      },
    );
    return ReminderPlatformCapabilities(
      permissionStatus: _permissionStatus(value['permissionStatus']),
      appNotificationsEnabled: _requiredBool(value, 'appNotificationsEnabled'),
      channelEnabled: _requiredBool(value, 'channelEnabled'),
      exactSchedulingAvailable: _requiredBool(
        value,
        'exactSchedulingAvailable',
      ),
    );
  }

  @override
  Future<int> readCapacity() async {
    final value = await channel.invokeMethod<Object?>('capacity');
    if (value is! int || value < 0) {
      throw const FormatException('Invalid reminder capacity.');
    }
    return value;
  }

  @override
  Future<ReminderPermissionStatus> requestNotificationPermission() async {
    final value = _exactMap(
      await channel.invokeMethod<Object?>('requestNotificationPermission'),
      const {'permissionStatus'},
    );
    return _permissionStatus(value['permissionStatus']);
  }

  Future<void> openAppNotificationSettings() =>
      channel.invokeMethod<void>('openAppNotificationSettings');

  Future<void> openChannelSettings() =>
      channel.invokeMethod<void>('openChannelSettings');

  Future<void> openExactAlarmSettings() =>
      channel.invokeMethod<void>('openExactAlarmSettings');

  Future<void> openBatterySettings() =>
      channel.invokeMethod<void>('openBatterySettings');

  @override
  Future<void> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  ) => switch (destination) {
    ReminderSystemSettingsDestination.appNotifications =>
      openAppNotificationSettings(),
    ReminderSystemSettingsDestination.channel => openChannelSettings(),
    ReminderSystemSettingsDestination.exactAlarm => openExactAlarmSettings(),
    ReminderSystemSettingsDestination.battery => openBatterySettings(),
  };

  @override
  Future<ReminderTestNotificationResultCode> scheduleTestReminder() async {
    final value = _exactMap(
      await channel.invokeMethod<Object?>('scheduleTestReminder'),
      const {'code'},
    );
    return switch (value['code']) {
      'scheduled' => ReminderTestNotificationResultCode.scheduled,
      'permissionBlocked' =>
        ReminderTestNotificationResultCode.permissionBlocked,
      'appBlocked' => ReminderTestNotificationResultCode.appBlocked,
      'channelBlocked' => ReminderTestNotificationResultCode.channelBlocked,
      'platformFailure' => ReminderTestNotificationResultCode.platformFailure,
      _ => throw const FormatException('Unknown test reminder result.'),
    };
  }
}

Map<String, Object?> _exactMap(Object? value, Set<String> expectedKeys) {
  if (value is! Map) {
    throw const FormatException('Expected a platform result map.');
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is! String || result.containsKey(key)) {
      throw const FormatException('Invalid platform result fields.');
    }
    result[key] = entry.value;
  }
  if (result.length != expectedKeys.length ||
      !result.keys.every(expectedKeys.contains)) {
    throw const FormatException('Unexpected platform result fields.');
  }
  return result;
}

bool _requiredBool(Map<String, Object?> value, String key) {
  final field = value[key];
  if (field is! bool) {
    throw FormatException('Expected boolean platform field: $key.');
  }
  return field;
}

ReminderPermissionStatus _permissionStatus(Object? value) => switch (value) {
  'allowed' => ReminderPermissionStatus.allowed,
  'denied' => ReminderPermissionStatus.denied,
  'permanentlyDenied' => ReminderPermissionStatus.permanentlyDenied,
  _ => throw const FormatException('Unknown notification permission status.'),
};
