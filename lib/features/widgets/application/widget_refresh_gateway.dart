import 'dart:async';

import 'package:flutter/foundation.dart';

abstract interface class WidgetRefreshGateway {
  Future<void> refresh();
}

void refreshWidgetsBestEffort(WidgetRefreshGateway gateway) {
  unawaited(
    gateway.refresh().onError((_, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError('Widget refresh failed.'),
          stack: stackTrace,
          library: 'DailyGram widgets',
          context: ErrorDescription('while refreshing committed widget data'),
        ),
      );
    }),
  );
}
