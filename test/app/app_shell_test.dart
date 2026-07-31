import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts in Chinese with four primary destinations', (
    tester,
  ) async {
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(ProviderScope(child: DailyGramApp(router: router)));
    await tester.pumpAndSettle();

    expect(find.text('今天'), findsWidgets);
    expect(find.text('日历'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsOneWidget);
  });

  testWidgets('switches primary destination without stacking routes', (
    tester,
  ) async {
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(ProviderScope(child: DailyGramApp(router: router)));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');

    await tester.tap(find.byKey(const ValueKey('primary-navigation-settings')));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsNWidgets(2));
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsOneWidget);
    expect(router.state.uri.path, '/settings');
    expect(router.canPop(), isFalse);
  });
}
