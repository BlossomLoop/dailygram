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
          'ownerType',
          'ownerId',
          'payloadVersion',
        }).isNotEmpty ||
        payload.length != 3) {
      throw const FormatException(
        'Reminder plugin returned an invalid notification launch target.',
      );
    }
    final ownerType = switch (payload['ownerType']) {
      'habit' => NotificationLaunchOwnerType.habit,
      'anniversary' => NotificationLaunchOwnerType.anniversary,
      _ => null,
    };
    final ownerId = payload['ownerId'];
    final payloadVersion = payload['payloadVersion'];
    if (ownerType == null ||
        ownerId is! String ||
        ownerId.trim().isEmpty ||
        payloadVersion is! int) {
      throw const FormatException(
        'Reminder plugin returned an invalid notification launch target.',
      );
    }
    return NotificationLaunchTarget(
      ownerType: ownerType,
      ownerId: ownerId,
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
