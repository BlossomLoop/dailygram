import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/presentation/habit_form_page.dart';
import 'package:dailygram/features/onboarding/presentation/onboarding_page.dart';
import 'package:dailygram/features/onboarding/presentation/startup_gate_page.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first launch shows the three local-first onboarding promises', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/onboarding');
    expect(find.text('数据只保存在这台设备'), findsOneWidget);
    expect(find.text('让提醒帮你记住重要的事'), findsOneWidget);
    expect(find.text('定期备份，换机也更安心'), findsOneWidget);
    expect(find.text('为习惯设置本地提醒，在合适的时间收到通知；权限与精确模式由你决定。'), findsOneWidget);
    expect(find.text('当前版本尚不支持导出备份。数据仅保存在本机，请勿卸载应用或清除应用数据。'), findsOneWidget);
    expect(find.byKey(OnboardingPage.startButtonKey), findsOneWidget);
  });

  testWidgets('startup loading exposes semantic progress', (tester) async {
    final controller = StreamController<AppPreferences>();
    addTearDown(controller.close);
    final repository = _AppSettingsRepositoryFake(
      watchResults: [() => controller.stream],
    );
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pump();

    expect(router.state.uri.path, '/startup');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('正在读取本地设置'), findsOneWidget);
  });

  testWidgets('startup read failure is safe and retry reaches onboarding', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      watchResults: [
        () => Stream.error(
          const StorageFailure(
            code: 'settings_read_failed',
            userMessage: '本地设置读取失败，请重试',
            cause: '/private/settings.db',
          ),
        ),
        () => Stream.value(const AppPreferences.defaults()),
      ],
    );
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('本地设置读取失败，请重试'), findsOneWidget);
    expect(find.textContaining('/private/settings.db'), findsNothing);
    expect(router.state.uri.path, '/startup');

    await tester.tap(find.byKey(StartupGatePage.retryButtonKey));
    await tester.pumpAndSettle();

    expect(repository.watchCalls, 2);
    expect(router.state.uri.path, '/onboarding');
  });

  testWidgets('unknown startup read failure uses localized safe text', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      watchResults: [() => Stream.error(StateError('/private/raw-error'))],
    );
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法读取启动设置，请重试'), findsOneWidget);
    expect(find.textContaining('/private/raw-error'), findsNothing);
  });

  testWidgets('pending start disables duplicate submissions', (tester) async {
    final pending = Completer<void>();
    final repository = _AppSettingsRepositoryFake(
      setBehaviors: [() => pending.future],
    );
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pump();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pump();

    expect(repository.setOnboardingCalls, 1);
    expect(
      tester
          .widget<FilledButton>(find.byKey(OnboardingPage.startButtonKey))
          .onPressed,
      isNull,
    );

    pending.complete();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/habits/new');
  });

  testWidgets('start persists completion before opening habit creation', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(repository.writtenValues, [true]);
    expect(repository.preferences.onboardingComplete, isTrue);
    expect(router.state.uri.path, '/habits/new');
    expect(find.text('创建习惯'), findsOneWidget);
  });

  testWidgets('direct first habit creation can be skipped back to today', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(repository.preferences.onboardingComplete, isTrue);
    expect(router.state.uri.path, '/habits/new');
    expect(find.byKey(HabitFormPage.skipCreateButtonKey), findsOneWidget);

    await tester.tap(find.byKey(HabitFormPage.skipCreateButtonKey));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
    expect(router.canPop(), isFalse);
    expect(find.text('欢迎使用 DailyGram'), findsNothing);
  });

  testWidgets('failed completion write stays safe and can be retried', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      setBehaviors: [
        () async => throw const StorageFailure(
          code: 'settings_write_failed',
          userMessage: '无法保存引导状态，请重试',
          cause: '/private/settings.db',
        ),
        () async {},
      ],
    );
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/onboarding');
    expect(find.text('无法保存引导状态，请重试'), findsOneWidget);
    expect(find.textContaining('/private/settings.db'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(OnboardingPage.startButtonKey))
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(repository.setOnboardingCalls, 2);
    expect(router.state.uri.path, '/habits/new');
  });

  testWidgets('unknown completion write failure stays safe and retryable', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      setBehaviors: [() async => throw StateError('/private/raw-write')],
    );
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法保存引导状态，请重试'), findsOneWidget);
    expect(find.textContaining('/private/raw-write'), findsNothing);
    expect(router.state.uri.path, '/onboarding');
  });

  testWidgets('completed restart goes to today even with no habits', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      preferences: _preferences(onboardingComplete: true),
    );
    final router = createAppRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
    expect(find.text('今天'), findsWidgets);
    expect(find.text('开始使用'), findsNothing);
  });

  testWidgets('completion survives app reconstruction and does not loop', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final firstRouter = createAppRouter(initialLocation: '/onboarding');
    addTearDown(firstRouter.dispose);
    await tester.pumpWidget(_app(router: firstRouter, repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();
    expect(firstRouter.state.uri.path, '/habits/new');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final restartedRouter = createAppRouter();
    addTearDown(restartedRouter.dispose);
    await tester.pumpWidget(
      _app(router: restartedRouter, repository: repository),
    );
    await tester.pumpAndSettle();

    expect(restartedRouter.state.uri.path, '/today');
  });

  testWidgets(
    'completion finishing after disposal does not navigate or throw',
    (tester) async {
      final pending = Completer<void>();
      final repository = _AppSettingsRepositoryFake(
        setBehaviors: [() => pending.future],
      );
      final router = createAppRouter(initialLocation: '/onboarding');
      addTearDown(router.dispose);

      await tester.pumpWidget(_app(router: router, repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OnboardingPage.startButtonKey));
      await tester.pump();
      router.go('/today');
      await tester.pumpAndSettle();

      pending.complete();
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/today');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('onboarding remains scrollable with text scaler two', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter(initialLocation: '/onboarding');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, repository: repository));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(OnboardingPage.startButtonKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.byKey(OnboardingPage.startButtonKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _app({
  required dynamic router,
  required _AppSettingsRepositoryFake repository,
}) {
  return ProviderScope(
    overrides: [
      todayItemsProvider.overrideWith((ref) async => const []),
      todayAnniversaryProjectionProvider.overrideWith((ref) async => const []),
      notificationLaunchSourceProvider.overrideWithValue(
        const _NoPendingNotificationLaunchSource(),
      ),
      appSettingsRepositoryProvider.overrideWithValue(repository),
      currentBusinessDateProvider.overrideWith(
        (ref) async => BusinessDate.parse('2026-08-02'),
      ),
    ],
    child: DailyGramApp(router: router),
  );
}

final class _NoPendingNotificationLaunchSource
    implements NotificationLaunchSource {
  const _NoPendingNotificationLaunchSource();

  @override
  Stream<void> get pendingTargetAvailable => const Stream.empty();

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async => null;
}

AppPreferences _preferences({required bool onboardingComplete}) {
  return AppPreferences(
    themeMode: AppThemePreference.system,
    rolloverMinute: 0,
    onboardingComplete: onboardingComplete,
  );
}

typedef _WatchResult = Stream<AppPreferences> Function();
typedef _SetBehavior = Future<void> Function();

final class _AppSettingsRepositoryFake implements AppSettingsRepository {
  _AppSettingsRepositoryFake({
    this.preferences = const AppPreferences.defaults(),
    List<_WatchResult> watchResults = const [],
    List<_SetBehavior> setBehaviors = const [],
  }) : _watchResults = [...watchResults],
       _setBehaviors = [...setBehaviors];

  AppPreferences preferences;
  final List<_WatchResult> _watchResults;
  final List<_SetBehavior> _setBehaviors;
  final List<bool> writtenValues = [];
  int watchCalls = 0;
  int setOnboardingCalls = 0;

  @override
  Future<AppPreferences> load() async => preferences;

  @override
  Stream<AppPreferences> watch() {
    watchCalls += 1;
    if (_watchResults.isNotEmpty) return _watchResults.removeAt(0)();
    return Stream.value(preferences);
  }

  @override
  Future<void> setOnboardingComplete(bool value) async {
    setOnboardingCalls += 1;
    writtenValues.add(value);
    if (_setBehaviors.isNotEmpty) await _setBehaviors.removeAt(0)();
    preferences = AppPreferences(
      themeMode: preferences.themeMode,
      rolloverMinute: preferences.rolloverMinute,
      onboardingComplete: value,
      notificationPrivacy: preferences.notificationPrivacy,
      followUpDefault: preferences.followUpDefault,
      reminderPrecisionMode: preferences.reminderPrecisionMode,
    );
  }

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
