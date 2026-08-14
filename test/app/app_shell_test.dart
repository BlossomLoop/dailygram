import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/app/view/app_shell.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:dailygram/features/statistics/presentation/habit_statistics_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

void main() {
  testWidgets('starts in Chinese with four primary destinations', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/today');
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(router.dispose);
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          appSettingsRepositoryProvider.overrideWithValue(
            const _AppSettingsRepositoryFake(),
          ),
          todayItemsProvider.overrideWith((ref) async => const []),
          todayAnniversaryProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
          anniversaryListProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
        ],
        child: DailyGramApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('今天'), findsWidgets);
    expect(find.text('日历'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsNothing);

    await tester.tap(find.byKey(TodayPage.anniversariesButtonKey));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/anniversaries');
    expect(find.text('还没有纪念日'), findsOneWidget);
  });

  testWidgets('switches primary destination without stacking routes', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(
            const _AppSettingsRepositoryFake(),
          ),
          todayItemsProvider.overrideWith((ref) async => const []),
          todayAnniversaryProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
        ],
        child: DailyGramApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');

    await tester.tap(find.byKey(const ValueKey('primary-navigation-settings')));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsNWidgets(2));
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsNothing);
    expect(find.text('外观与语言'), findsOneWidget);
    expect(find.text('换日时间'), findsOneWidget);
    expect(find.text('提醒与权限'), findsNothing);
    expect(find.text('隐私设置'), findsNothing);
    expect(find.text('备份与恢复'), findsNothing);
    expect(router.state.uri.path, '/settings');
    expect(router.canPop(), isFalse);
  });

  testWidgets('opens the bounded habit statistics detail route', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/statistics/habit-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(
            const _AppSettingsRepositoryFake(),
          ),
        ],
        child: DailyGramApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/statistics/habit-1');
    expect(find.byType(HabitStatisticsPage), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(
      tester
          .widget<HabitStatisticsPage>(find.byType(HabitStatisticsPage))
          .habitId,
      'habit-1',
    );
  });
}

final class _AppSettingsRepositoryFake implements AppSettingsRepository {
  const _AppSettingsRepositoryFake();

  @override
  Future<AppPreferences> load() async => const AppPreferences.defaults();

  @override
  Stream<AppPreferences> watch() =>
      Stream.value(const AppPreferences.defaults());

  @override
  Future<void> setOnboardingComplete(bool value) async {}

  @override
  Future<void> setNotificationPrivacy(bool value) async {}

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) async {}

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value) async {}

  @override
  Future<void> setRolloverMinute(int minuteOfDay) async {}

  @override
  Future<void> setThemeMode(AppThemePreference value) async {}
}
