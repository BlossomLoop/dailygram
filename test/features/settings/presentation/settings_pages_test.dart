import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/features/widgets/application/widget_refresh_gateway.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('settings entries route to appearance and rollover pages', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(repository.close);
    addTearDown(router.dispose);

    await _pumpApp(tester, repository: repository, router: router);
    await _openSettings(tester);

    expect(find.text('提醒与通知'), findsOneWidget);
    expect(find.text('提醒诊断'), findsOneWidget);

    await tester.tap(find.text('外观与语言'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/settings/appearance');
    expect(find.text('跟随系统'), findsOneWidget);
    expect(find.text('浅色'), findsOneWidget);
    expect(find.text('深色'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('换日时间'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/settings/rollover');
    expect(find.text('保存'), findsOneWidget);
  });

  testWidgets('three theme choices update MaterialApp immediately', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake();
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(repository.close);
    addTearDown(router.dispose);

    await _pumpApp(tester, repository: repository, router: router);
    expect(_materialApp(tester).themeMode, ThemeMode.system);

    await _openSettings(tester);
    await tester.tap(find.text('外观与语言'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(repository.value.themeMode, AppThemePreference.light);
    expect(_materialApp(tester).themeMode, ThemeMode.light);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(repository.value.themeMode, AppThemePreference.dark);
    expect(_materialApp(tester).themeMode, ThemeMode.dark);

    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(repository.value.themeMode, AppThemePreference.system);
    expect(_materialApp(tester).themeMode, ThemeMode.system);
  });

  testWidgets(
    'dark theme persists across scope rebuild with new repository instances',
    (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      final firstRepository = DriftAppSettingsRepository(database);
      final firstRouter = createAppRouter(initialLocation: '/today');
      final secondRouter = createAppRouter(initialLocation: '/today');
      addTearDown(database.close);
      addTearDown(firstRouter.dispose);
      addTearDown(secondRouter.dispose);

      await _pumpAppWithRepository(
        tester,
        repository: firstRepository,
        router: firstRouter,
      );
      await _openSettings(tester);
      await tester.tap(find.text('外观与语言'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('深色'));
      await tester.pumpAndSettle();
      expect((await firstRepository.load()).themeMode, AppThemePreference.dark);

      await _disposeAppAndFlushQueryStreams(tester);
      final secondRepository = DriftAppSettingsRepository(database);
      await _pumpAppWithRepository(
        tester,
        repository: secondRepository,
        router: secondRouter,
      );

      expect(
        (await secondRepository.load()).themeMode,
        AppThemePreference.dark,
      );
      expect(_materialApp(tester).themeMode, ThemeMode.dark);

      await _disposeAppAndFlushQueryStreams(tester);
    },
  );

  for (final testCase in <({int initial, int hour, int minute})>[
    (initial: 1439, hour: 0, minute: 0),
    (initial: 0, hour: 23, minute: 59),
  ]) {
    final expectedMinute = testCase.hour * 60 + testCase.minute;
    final expectedTime = _formatTime(testCase.hour, testCase.minute);

    testWidgets('rollover saves $expectedTime as minute $expectedMinute', (
      tester,
    ) async {
      final widgetGateway = _WidgetRefreshGatewayFake();
      final repository = _AppSettingsRepositoryFake(
        value: AppPreferences(
          themeMode: AppThemePreference.system,
          rolloverMinute: testCase.initial,
          onboardingComplete: false,
        ),
      );
      final router = createAppRouter(initialLocation: '/today');
      addTearDown(repository.close);
      addTearDown(router.dispose);

      await _pumpApp(
        tester,
        repository: repository,
        router: router,
        widgetGateway: widgetGateway,
      );
      final lifecycleRefreshes = widgetGateway.calls;
      await _openRolloverSettings(tester);
      await _chooseTime(
        tester,
        currentMinute: testCase.initial,
        hour: testCase.hour,
        minute: testCase.minute,
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(repository.value.rolloverMinute, expectedMinute);
      expect(repository.rolloverWrites, [expectedMinute]);
      expect(find.text(expectedTime), findsOneWidget);
      expect(widgetGateway.calls, lifecycleRefreshes + 1);
    });
  }

  testWidgets('failed theme write keeps the old value and can recover', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      value: const AppPreferences(
        themeMode: AppThemePreference.light,
        rolloverMinute: 0,
        onboardingComplete: false,
      ),
    );
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(repository.close);
    addTearDown(router.dispose);
    repository.failNextWrite = AppFailure.storage(
      code: 'settings_write_failed',
      userMessage: '仓储层内部错误消息',
      cause: StateError('private database detail'),
    );

    await _pumpApp(tester, repository: repository, router: router);
    await _openSettings(tester);
    await tester.tap(find.text('外观与语言'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法保存应用设置，请稍后重试'), findsOneWidget);
    expect(find.text('仓储层内部错误消息'), findsNothing);
    expect(find.textContaining('private database detail'), findsNothing);
    expect(repository.value.themeMode, AppThemePreference.light);
    expect(_materialApp(tester).themeMode, ThemeMode.light);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();

    expect(repository.value.themeMode, AppThemePreference.dark);
    expect(_materialApp(tester).themeMode, ThemeMode.dark);
  });

  testWidgets('failed rollover write restores the old value and can recover', (
    tester,
  ) async {
    final repository = _AppSettingsRepositoryFake(
      value: const AppPreferences(
        themeMode: AppThemePreference.system,
        rolloverMinute: 480,
        onboardingComplete: false,
      ),
    );
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(repository.close);
    addTearDown(router.dispose);

    await _pumpApp(tester, repository: repository, router: router);
    await _openRolloverSettings(tester);
    await _chooseTime(tester, currentMinute: 480, hour: 23, minute: 59);
    repository.failNextWrite = AppFailure.storage(
      code: 'settings_write_failed',
      userMessage: '仓储层内部错误消息',
      cause: StateError('private database detail'),
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法保存应用设置，请稍后重试'), findsOneWidget);
    expect(find.text('仓储层内部错误消息'), findsNothing);
    expect(find.textContaining('private database detail'), findsNothing);
    expect(repository.value.rolloverMinute, 480);
    expect(find.text('08:00'), findsOneWidget);

    await _chooseTime(tester, currentMinute: 480, hour: 23, minute: 59);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.value.rolloverMinute, 1439);
    expect(find.text('23:59'), findsOneWidget);
  });

  testWidgets(
    'rollover save remains reachable at text scale 2 without overflow',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _AppSettingsRepositoryFake();
      final router = createAppRouter(initialLocation: '/today');
      addTearDown(repository.close);
      addTearDown(router.dispose);

      await _pumpApp(tester, repository: repository, router: router);
      await _openRolloverSettings(tester);
      await _chooseTime(tester, currentMinute: 0, hour: 23, minute: 59);
      final saveButton = find.text('保存');
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();

      expect(saveButton, findsOneWidget);
      expect(saveButton.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(repository.value.rolloverMinute, 1439);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required _AppSettingsRepositoryFake repository,
  required GoRouter router,
  WidgetRefreshGateway? widgetGateway,
}) async {
  await _pumpAppWithRepository(
    tester,
    repository: repository,
    router: router,
    widgetGateway: widgetGateway,
  );
}

Future<void> _pumpAppWithRepository(
  WidgetTester tester, {
  required AppSettingsRepository repository,
  required GoRouter router,
  WidgetRefreshGateway? widgetGateway,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        todayItemsProvider.overrideWith((ref) async => const []),
        todayAnniversaryProjectionProvider.overrideWith(
          (ref) async => const [],
        ),
        appSettingsRepositoryProvider.overrideWithValue(repository),
        widgetRefreshGatewayProvider.overrideWithValue(
          widgetGateway ?? _WidgetRefreshGatewayFake(),
        ),
      ],
      child: DailyGramApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
}

final class _WidgetRefreshGatewayFake implements WidgetRefreshGateway {
  int calls = 0;

  @override
  Future<void> refresh() async {
    calls += 1;
  }
}

Future<void> _disposeAppAndFlushQueryStreams(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('primary-navigation-settings')));
  await tester.pumpAndSettle();
}

Future<void> _openRolloverSettings(WidgetTester tester) async {
  await _openSettings(tester);
  await tester.tap(find.text('换日时间'));
  await tester.pumpAndSettle();
}

Future<void> _chooseTime(
  WidgetTester tester, {
  required int currentMinute,
  required int hour,
  required int minute,
}) async {
  final currentTime = _formatTime(currentMinute ~/ 60, currentMinute % 60);
  await tester.tap(find.text(currentTime).last);
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, '$hour');
  await tester.enterText(find.byType(TextField).last, '$minute');
  await tester.tap(find.text('确定'));
  await tester.pumpAndSettle();
}

MaterialApp _materialApp(WidgetTester tester) {
  return tester.widget<MaterialApp>(find.byType(MaterialApp));
}

String _formatTime(int hour, int minute) {
  return '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

final class _AppSettingsRepositoryFake implements AppSettingsRepository {
  _AppSettingsRepositoryFake({AppPreferences? value})
    : value = value ?? const AppPreferences.defaults();

  AppPreferences value;
  Object? failNextWrite;
  final List<AppThemePreference> themeWrites = [];
  final List<int> rolloverWrites = [];
  final StreamController<AppPreferences> _changes =
      StreamController<AppPreferences>.broadcast();

  Future<void> close() => _changes.close();

  @override
  Future<AppPreferences> load() async => value;

  @override
  Stream<AppPreferences> watch() async* {
    yield value;
    yield* _changes.stream;
  }

  @override
  Future<void> setOnboardingComplete(bool onboardingComplete) async {
    _throwPendingFailure();
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setNotificationPrivacy(bool notificationPrivacy) async {
    _throwPendingFailure();
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault followUpDefault) async {
    _throwPendingFailure();
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setReminderPrecisionMode(
    ReminderPrecisionMode reminderPrecisionMode,
  ) async {
    _throwPendingFailure();
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setRolloverMinute(int minuteOfDay) async {
    if (minuteOfDay < 0 || minuteOfDay > 1439) {
      throw ArgumentError.value(minuteOfDay, 'minuteOfDay');
    }
    _throwPendingFailure();
    rolloverWrites.add(minuteOfDay);
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: minuteOfDay,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setThemeMode(AppThemePreference themeMode) async {
    _throwPendingFailure();
    themeWrites.add(themeMode);
    value = AppPreferences(
      themeMode: themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: value.reminderPrecisionMode,
    );
    _changes.add(value);
  }

  void _throwPendingFailure() {
    final failure = failNextWrite;
    if (failure == null) {
      return;
    }
    failNextWrite = null;
    throw failure;
  }
}
