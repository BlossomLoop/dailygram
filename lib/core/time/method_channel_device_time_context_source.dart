import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:flutter/services.dart';

final class MethodChannelDeviceTimeContextSource
    implements DeviceTimeContextSource {
  const MethodChannelDeviceTimeContextSource();

  static const _channel = MethodChannel('com.dailygram.app/device_time');

  @override
  Future<DeviceTimeContext> current() async {
    try {
      final payload = await _channel.invokeMethod<Object?>('current');
      return _decode(payload);
    } on PlatformException catch (error, stack) {
      Error.throwWithStackTrace(_failure(error), stack);
    } on MissingPluginException catch (error, stack) {
      Error.throwWithStackTrace(_failure(error), stack);
    } on _InvalidDeviceTimePayload catch (error, stack) {
      Error.throwWithStackTrace(_failure(error), stack);
    }
  }

  DeviceTimeContext _decode(Object? payload) {
    if (payload is! Map) {
      throw const _InvalidDeviceTimePayload('Response must be a map.');
    }

    final timezoneId = payload['timezoneId'];
    final utcOffsetMinutes = payload['utcOffsetMinutes'];
    if (timezoneId is! String || timezoneId.trim().isEmpty) {
      throw const _InvalidDeviceTimePayload(
        'timezoneId must be a non-blank string.',
      );
    }
    if (utcOffsetMinutes is! int ||
        utcOffsetMinutes < -840 ||
        utcOffsetMinutes > 840) {
      throw const _InvalidDeviceTimePayload(
        'utcOffsetMinutes must be an integer from -840 through 840.',
      );
    }

    return DeviceTimeContext(
      timezoneId: timezoneId.trim(),
      utcOffsetMinutes: utcOffsetMinutes,
    );
  }

  AppFailure _failure(Object cause) {
    return AppFailure.platform(
      code: 'device_time_unavailable',
      userMessage: '暂时无法读取设备时间信息，请稍后重试',
      cause: cause,
    );
  }
}

final class _InvalidDeviceTimePayload implements Exception {
  const _InvalidDeviceTimePayload(this.reason);

  final String reason;

  @override
  String toString() => '_InvalidDeviceTimePayload($reason)';
}
