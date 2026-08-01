import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/core/time/method_channel_device_time_context_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.dailygram.app/device_time');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'maps the fixed current method response to an immutable value',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'current');
        expect(call.arguments, isNull);
        return <String, Object>{
          'timezoneId': 'Asia/Shanghai',
          'utcOffsetMinutes': 480,
        };
      });

      final context = await const MethodChannelDeviceTimeContextSource()
          .current();

      expect(
        context,
        const DeviceTimeContext(
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
        ),
      );
      expect(
        context.hashCode,
        const DeviceTimeContext(
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
        ).hashCode,
      );
    },
  );

  test(
    'strictly rejects malformed platform payloads as a safe failure',
    () async {
      final malformedPayloads = <Object?>[
        'not-a-map',
        <String, Object>{'utcOffsetMinutes': 480},
        <String, Object>{'timezoneId': 123, 'utcOffsetMinutes': 480},
        <String, Object>{'timezoneId': '   ', 'utcOffsetMinutes': 480},
        <String, Object>{'timezoneId': 'Asia/Shanghai'},
        <String, Object>{
          'timezoneId': 'Asia/Shanghai',
          'utcOffsetMinutes': true,
        },
        <String, Object>{
          'timezoneId': 'Asia/Shanghai',
          'utcOffsetMinutes': 480.0,
        },
        <String, Object>{
          'timezoneId': 'Asia/Shanghai',
          'utcOffsetMinutes': 841,
        },
        <String, Object>{
          'timezoneId': 'Asia/Shanghai',
          'utcOffsetMinutes': -841,
        },
      ];

      for (final payload in malformedPayloads) {
        messenger.setMockMethodCallHandler(channel, (_) async => payload);

        final captured = await _captureFailure(
          const MethodChannelDeviceTimeContextSource().current,
        );
        expect(
          captured.error,
          isA<PlatformFailure>()
              .having(
                (failure) => failure.code,
                'code',
                'device_time_unavailable',
              )
              .having(
                (failure) => failure.userMessage,
                'userMessage',
                isNot(contains(payload.toString())),
              )
              .having((failure) => failure.cause, 'cause', isNotNull),
          reason: '$payload',
        );
        expect(
          captured.stack.toString(),
          contains('method_channel_device_time_context_source.dart'),
          reason: '$payload',
        );
      }
    },
  );

  test('accepts both supported UTC offset boundaries', () async {
    for (final offset in [-840, 840]) {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => <String, Object>{
          'timezoneId': 'Etc/GMT',
          'utcOffsetMinutes': offset,
        },
      );

      expect(
        await const MethodChannelDeviceTimeContextSource().current(),
        DeviceTimeContext(timezoneId: 'Etc/GMT', utcOffsetMinutes: offset),
      );
    }
  });

  test(
    'maps platform and missing-plugin errors without leaking details',
    () async {
      const secret = 'native-secret-detail';
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(code: 'native_error', message: secret);
      });

      final platformFailure = await _captureFailure(
        const MethodChannelDeviceTimeContextSource().current,
      );
      expect(
        platformFailure.error,
        isA<PlatformFailure>()
            .having(
              (failure) => failure.code,
              'code',
              'device_time_unavailable',
            )
            .having(
              (failure) => failure.userMessage,
              'userMessage',
              isNot(contains(secret)),
            )
            .having(
              (failure) => failure.cause,
              'cause',
              isA<PlatformException>(),
            ),
      );
      expect(
        platformFailure.stack.toString(),
        contains('platform_channel.dart'),
      );

      messenger.setMockMethodCallHandler(channel, null);
      final missingPluginFailure = await _captureFailure(
        const MethodChannelDeviceTimeContextSource().current,
      );
      expect(
        missingPluginFailure.error,
        isA<PlatformFailure>()
            .having(
              (failure) => failure.code,
              'code',
              'device_time_unavailable',
            )
            .having(
              (failure) => failure.cause,
              'cause',
              isA<MissingPluginException>(),
            ),
      );
      expect(
        missingPluginFailure.stack.toString(),
        contains('platform_channel.dart'),
      );
    },
  );
}

Future<({Object error, StackTrace stack})> _captureFailure(
  Future<Object?> Function() action,
) async {
  try {
    await action();
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
  throw StateError('Expected action to fail.');
}
