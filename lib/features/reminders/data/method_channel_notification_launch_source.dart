import 'dart:async';

import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:flutter/services.dart';

final class MethodChannelNotificationLaunchSource
    implements NotificationLaunchSource {
  MethodChannelNotificationLaunchSource({
    this.channel = const MethodChannel('com.dailygram.reminder/methods'),
  }) {
    channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel channel;
  final StreamController<void> _availability = StreamController.broadcast();
  bool _disposed = false;

  @override
  Stream<void> get pendingTargetAvailable => _availability.stream;

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async {
    final payload = await channel.invokeMethod<Object?>(
      'takeNotificationLaunchTarget',
    );
    if (payload == null) return null;
    if (payload is! Map ||
        payload.keys.toSet().difference(const {
          'habitId',
          'payloadVersion',
        }).isNotEmpty ||
        payload.length != 2) {
      throw const FormatException(
        'Reminder plugin returned an invalid notification launch target.',
      );
    }
    final habitId = payload['habitId'];
    final payloadVersion = payload['payloadVersion'];
    if (habitId is! String ||
        habitId.trim().isEmpty ||
        payloadVersion is! int) {
      throw const FormatException(
        'Reminder plugin returned an invalid notification launch target.',
      );
    }
    return NotificationLaunchTarget(
      habitId: habitId,
      payloadVersion: payloadVersion,
    );
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method == 'notificationLaunchTargetAvailable') {
      if (call.arguments != null) {
        throw const FormatException(
          'Reminder plugin returned an invalid availability callback.',
        );
      }
      if (_disposed) return null;
      _availability.add(null);
      return null;
    }
    throw MissingPluginException('Unsupported reminder callback.');
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    channel.setMethodCallHandler(null);
    await _availability.close();
  }
}
