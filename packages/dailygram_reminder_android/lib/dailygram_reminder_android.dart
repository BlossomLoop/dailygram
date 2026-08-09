import 'package:flutter/services.dart';

const _maxSignedInt64 = 0x7FFFFFFFFFFFFFFF;

final class DailygramReminderAndroidProbe {
  const DailygramReminderAndroidProbe({required this.timezoneId});

  final String timezoneId;
}

final class DailygramReminderAndroid {
  const DailygramReminderAndroid();

  static const MethodChannel _channel = MethodChannel(
    'com.dailygram.reminder/methods',
  );

  Future<DailygramReminderAndroidProbe> probe() async {
    final payload = await _channel.invokeMapMethod<String, Object?>('probe');
    if (payload == null ||
        payload.keys.toSet().difference(const {'timezoneId'}).isNotEmpty) {
      throw const FormatException('Reminder plugin returned an invalid probe.');
    }
    final timezoneId = payload['timezoneId'];
    if (timezoneId is! String || timezoneId.trim().isEmpty) {
      throw const FormatException('Reminder plugin returned an invalid probe.');
    }
    return DailygramReminderAndroidProbe(timezoneId: timezoneId.trim());
  }

  Future<int> capacity() async {
    final value = await _channel.invokeMethod<int>('capacity');
    if (value == null || value < 0) {
      throw const FormatException(
        'Reminder plugin returned an invalid capacity.',
      );
    }
    return value;
  }

  Future<void> runCanary({required int generation}) async {
    if (generation < 0 || generation > _maxSignedInt64) {
      throw ArgumentError.value(generation, 'generation');
    }
    final arguments = <String, Object?>{'generation': generation};
    await _channel.invokeMethod<void>('scheduleCanary', arguments);
    await _channel.invokeMethod<void>('cancelCanary', arguments);
  }
}
