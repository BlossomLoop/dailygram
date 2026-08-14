import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('app coordinates once initially and on each resumed transition', (
    tester,
  ) async {
    var resumeCalls = 0;
    var statisticsResumeCalls = 0;
    final widgetGateway = _WidgetRefreshGatewayFake();
    final router = GoRouter(
      initialLocation: '/',
      routes: [GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink())],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWith(
            (ref) => Stream.value(const AppPreferences.defaults()),
          ),
          reminderLifecycleResumeProvider.overrideWithValue(() async {
            resumeCalls += 1;
          }),
          statisticsExternalResumeProvider.overrideWithValue(() async {
            statisticsResumeCalls += 1;
          }),
          widgetRefreshGatewayProvider.overrideWithValue(widgetGateway),
        ],
        child: DailyGramApp(router: router),
      ),
    );
    await tester.pump();

    expect(resumeCalls, 1);
    expect(widgetGateway.calls, 1);
    expect(statisticsResumeCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(resumeCalls, 1);
    expect(widgetGateway.calls, 1);
    expect(statisticsResumeCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(resumeCalls, 2);
    expect(widgetGateway.calls, 2);
    expect(statisticsResumeCalls, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(resumeCalls, 2);
    expect(widgetGateway.calls, 2);
    expect(statisticsResumeCalls, 2);
  });
}

final class _WidgetRefreshGatewayFake implements WidgetRefreshGateway {
  int calls = 0;

  @override
  Future<void> refresh() async {
    calls += 1;
  }
}
