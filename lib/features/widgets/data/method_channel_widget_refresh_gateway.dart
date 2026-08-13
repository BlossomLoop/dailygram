import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:flutter/services.dart';

final class MethodChannelWidgetRefreshGateway implements WidgetRefreshGateway {
  const MethodChannelWidgetRefreshGateway({
    this.channel = const MethodChannel('com.dailygram.reminder/widgets'),
  });

  final MethodChannel channel;

  @override
  Future<void> refresh() async {
    final result = await channel.invokeMethod<Object?>('refreshWidgets');
    if (result != null) {
      throw const FormatException(
        'Widget plugin returned an invalid refresh response.',
      );
    }
  }
}
