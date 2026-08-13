import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/widgets/application/pending_widget_launch_target.dart';
import 'package:dailygram/features/widgets/data/method_channel_widget_gateway.dart';
import 'package:dailygram/features/widgets/data/method_channel_widget_diagnostics_reader.dart';
import 'package:dailygram/features/widgets/domain/widget_diagnostics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final widgetLaunchSourceProvider = Provider<WidgetLaunchSource>((ref) {
  final source = MethodChannelWidgetGateway();
  ref.onDispose(() => unawaited(source.dispose()));
  return source;
});

final pendingWidgetLaunchTargetProvider = Provider<PendingWidgetLaunchTarget>((
  ref,
) {
  final coordinator = PendingWidgetLaunchTarget(
    source: ref.watch(widgetLaunchSourceProvider),
    habitLookup: (habitId) =>
        ref.read(habitRepositoryProvider).getById(habitId),
  );
  ref.onDispose(() => unawaited(coordinator.dispose()));
  return coordinator;
});

final widgetDiagnosticsReaderProvider = Provider<WidgetDiagnosticsReader>((
  ref,
) {
  return const MethodChannelWidgetDiagnosticsReader();
});

final widgetDiagnosticsProvider = FutureProvider.autoDispose<WidgetDiagnostics>(
  (ref) {
    return ref.watch(widgetDiagnosticsReaderProvider).read();
  },
);
