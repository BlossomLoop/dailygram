import 'dart:async';

import 'package:dailygram/features/widgets/application/pending_widget_launch_target.dart';
import 'package:dailygram/features/widgets/domain/widget_launch_target.dart';
import 'package:flutter/services.dart';

final class MethodChannelWidgetGateway implements WidgetLaunchSource {
  MethodChannelWidgetGateway({
    this.channel = const MethodChannel('com.dailygram.reminder/widgets'),
  }) {
    channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel channel;
  final StreamController<void> _availability = StreamController.broadcast();
  bool _disposed = false;

  @override
  Stream<void> get pendingTargetAvailable => _availability.stream;

  @override
  Future<WidgetLaunchTarget?> takePendingTarget() async {
    final payload = await channel.invokeMethod<Object?>(
      'takeWidgetLaunchTarget',
    );
    if (payload == null) return null;
    if (payload is! Map) throw _invalidTarget;
    final keys = payload.keys.toSet();
    final kind = payload['kind'];
    final payloadVersion = payload['payloadVersion'];
    if (payloadVersion is! int) throw _invalidTarget;
    if (kind == 'today' &&
        keys.length == 2 &&
        keys.containsAll(const {'kind', 'payloadVersion'})) {
      return WidgetLaunchTarget.today(payloadVersion: payloadVersion);
    }
    final habitId = payload['habitId'];
    if (kind == 'habit' &&
        keys.length == 3 &&
        keys.containsAll(const {'kind', 'habitId', 'payloadVersion'}) &&
        habitId is String &&
        habitId.trim().isNotEmpty) {
      return WidgetLaunchTarget.habit(
        habitId: habitId,
        payloadVersion: payloadVersion,
      );
    }
    throw _invalidTarget;
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    if (call.method != 'widgetLaunchTargetAvailable') {
      throw MissingPluginException('Unsupported widget callback.');
    }
    if (call.arguments != null) {
      throw const FormatException('Invalid widget availability callback.');
    }
    if (!_disposed) _availability.add(null);
    return null;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    channel.setMethodCallHandler(null);
    await _availability.close();
  }

  static const _invalidTarget = FormatException(
    'Widget plugin returned an invalid launch target.',
  );
}
