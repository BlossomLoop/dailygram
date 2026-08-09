import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:flutter/services.dart';

final class MethodChannelNotificationScheduler
    implements LocalNotificationScheduler {
  const MethodChannelNotificationScheduler({
    this.channel = const MethodChannel('com.dailygram.reminder/methods'),
  });

  final MethodChannel channel;

  @override
  Future<int> capacity() async {
    final value = await channel.invokeMethod<Object?>('capacity');
    if (value is! int || value < 0) {
      throw const FormatException('Invalid reminder capacity.');
    }
    return value;
  }

  @override
  Future<NotificationSchedulerCapabilities> capabilities() async {
    final map =
        _exactMap(await channel.invokeMethod<Object?>('capabilities'), const {
          'runtimePermissionGranted',
          'appNotificationsEnabled',
          'channelEnabled',
          'exactSchedulingAvailable',
        });
    return NotificationSchedulerCapabilities(
      runtimePermissionGranted: _requiredBool(map, 'runtimePermissionGranted'),
      appNotificationsEnabled: _requiredBool(map, 'appNotificationsEnabled'),
      channelEnabled: _requiredBool(map, 'channelEnabled'),
      exactSchedulingAvailable: _requiredBool(map, 'exactSchedulingAvailable'),
    );
  }

  @override
  Future<NotificationScheduleResult> schedule(
    NotificationScheduleRequest request,
  ) async {
    if (request.id.isEmpty ||
        request.revision <= 0 ||
        !request.fireAtUtc.isUtc ||
        !request.expiresAtUtc.isUtc ||
        !request.expiresAtUtc.isAfter(request.fireAtUtc) ||
        request.payloadVersion <= 0) {
      throw ArgumentError('Invalid notification schedule request.');
    }
    final value = await channel.invokeMethod<Object?>('schedule', {
      'id': request.id,
      'revision': request.revision,
      'fireAtUtcMillis': request.fireAtUtc.millisecondsSinceEpoch,
      'expiresAtUtcMillis': request.expiresAtUtc.millisecondsSinceEpoch,
      'payloadVersion': request.payloadVersion,
      'payloadJson': request.payloadJson,
      'preferredMode': request.preferredMode.name,
    });
    final raw = _stringKeyedMap(value);
    final code = _decodeScheduleCode(raw['code']);
    final successful =
        code == ScheduleResultCode.scheduled ||
        code == ScheduleResultCode.alreadyExists;
    final expectedKeys = successful
        ? const {'code', 'actualMode'}
        : const {'code'};
    _requireExactKeys(raw, expectedKeys);
    final actualMode = successful ? _decodeMode(raw['actualMode']) : null;
    return NotificationScheduleResult(code: code, actualMode: actualMode);
  }

  @override
  Future<NotificationCancelResult> cancel(
    NotificationCancelRequest request,
  ) async {
    if (request.id.isEmpty || request.revision <= 0) {
      throw ArgumentError('Invalid notification cancel request.');
    }
    final map = _exactMap(
      await channel.invokeMethod<Object?>('cancel', {
        'id': request.id,
        'revision': request.revision,
      }),
      const {'code'},
    );
    return NotificationCancelResult(code: _decodeCancelCode(map['code']));
  }
}

Map<String, Object?> _exactMap(Object? value, Set<String> expectedKeys) {
  final map = _stringKeyedMap(value);
  _requireExactKeys(map, expectedKeys);
  return map;
}

Map<String, Object?> _stringKeyedMap(Object? value) {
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
  return result;
}

void _requireExactKeys(Map<String, Object?> map, Set<String> expectedKeys) {
  if (map.length != expectedKeys.length ||
      !map.keys.every(expectedKeys.contains)) {
    throw const FormatException('Unexpected platform result fields.');
  }
}

bool _requiredBool(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! bool) {
    throw FormatException('Expected boolean platform field: $key.');
  }
  return value;
}

NotificationScheduleMode _decodeMode(Object? value) => switch (value) {
  'ordinary' => NotificationScheduleMode.ordinary,
  'exact' => NotificationScheduleMode.exact,
  _ => throw const FormatException('Unknown notification schedule mode.'),
};

ScheduleResultCode _decodeScheduleCode(Object? value) => switch (value) {
  'scheduled' => ScheduleResultCode.scheduled,
  'alreadyExists' => ScheduleResultCode.alreadyExists,
  'permissionBlocked' => ScheduleResultCode.permissionBlocked,
  'channelBlocked' => ScheduleResultCode.channelBlocked,
  'capacityExceeded' => ScheduleResultCode.capacityExceeded,
  'payloadRejected' => ScheduleResultCode.payloadRejected,
  'platformFailure' => ScheduleResultCode.platformFailure,
  _ => throw const FormatException('Unknown notification schedule result.'),
};

CancelResultCode _decodeCancelCode(Object? value) => switch (value) {
  'cancelled' => CancelResultCode.cancelled,
  'notFound' => CancelResultCode.notFound,
  'platformFailure' => CancelResultCode.platformFailure,
  _ => throw const FormatException('Unknown notification cancel result.'),
};
