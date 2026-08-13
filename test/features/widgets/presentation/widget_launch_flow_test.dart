import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/widget_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_repository.dart';
import 'package:dailygram/features/onboarding/presentation/onboarding_page.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/widgets/application/pending_widget_launch_target.dart';
import 'package:dailygram/features/widgets/domain/widget_launch_target.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('widget today target safely replaces a current app route', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/settings');
    addTearDown(router.dispose);
    final widgetSource = _WidgetSource([
      const WidgetLaunchTarget.today(payloadVersion: 1),
    ]);

    await tester.pumpWidget(
      _app(router: router, widgetSource: widgetSource, habits: _Habits({})),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
  });

  testWidgets(
    'cold target stays pending at startup until preferences resolve',
    (tester) async {
      final router = createAppRouter();
      addTearDown(router.dispose);
      final settings = _Settings(
        preferences: _Settings.complete,
        deferInitial: true,
      );
      final widgetSource = _WidgetSource([
        const WidgetLaunchTarget.habit(
          habitId: 'cold-private-id',
          payloadVersion: 1,
        ),
      ]);

      await tester.pumpWidget(
        _app(
          router: router,
          widgetSource: widgetSource,
          habits: _Habits({}),
          settings: settings,
        ),
      );
      await tester.pump();
      expect(router.state.uri.path, '/startup');
      expect(find.text('无法打开这条提醒，已返回今天。'), findsNothing);

      settings.emit(_Settings.complete);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/today');
      expect(find.text('无法打开这条提醒，已返回今天。'), findsOneWidget);
      expect(widgetSource.deliveredTargets, 1);
    },
  );

  testWidgets('first onboarding defers widget validation until completion', (
    tester,
  ) async {
    final router = createAppRouter();
    addTearDown(router.dispose);
    final settings = _Settings();
    final widgetSource = _WidgetSource([
      const WidgetLaunchTarget.habit(
        habitId: 'onboarding-private-id',
        payloadVersion: 1,
      ),
    ]);

    await tester.pumpWidget(
      _app(
        router: router,
        widgetSource: widgetSource,
        habits: _Habits({}),
        settings: settings,
      ),
    );
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/onboarding');
    expect(find.text('无法打开这条提醒，已返回今天。'), findsNothing);

    await tester.tap(find.byKey(OnboardingPage.startButtonKey));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/today');
    expect(find.text('无法打开这条提醒，已返回今天。'), findsOneWidget);
  });

  testWidgets('hot and repeated availability consume one widget target once', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/settings');
    addTearDown(router.dispose);
    final widgetSource = _WidgetSource([]);
    await tester.pumpWidget(
      _app(router: router, widgetSource: widgetSource, habits: _Habits({})),
    );
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/settings');

    widgetSource.queue(const WidgetLaunchTarget.today(payloadVersion: 1));
    widgetSource.notifyAvailable();
    widgetSource.notifyAvailable();
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
    expect(widgetSource.deliveredTargets, 1);
  });

  testWidgets('missing widget habit returns today without leaking identity', (
    tester,
  ) async {
    final router = createAppRouter(initialLocation: '/settings');
    addTearDown(router.dispose);
    final widgetSource = _WidgetSource([
      const WidgetLaunchTarget.habit(
        habitId: 'private-missing-id',
        payloadVersion: 1,
      ),
    ]);

    await tester.pumpWidget(
      _app(router: router, widgetSource: widgetSource, habits: _Habits({})),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/today');
    expect(find.text('无法打开这条提醒，已返回今天。'), findsOneWidget);
    expect(find.textContaining('private-missing-id'), findsNothing);
  });
}

ProviderScope _app({
  required dynamic router,
  required WidgetLaunchSource widgetSource,
  required HabitRepository habits,
  _Settings? settings,
}) => ProviderScope(
  overrides: [
    appSettingsRepositoryProvider.overrideWithValue(
      settings ?? _Settings(preferences: _Settings.complete),
    ),
    notificationLaunchSourceProvider.overrideWithValue(_NoNotificationSource()),
    widgetLaunchSourceProvider.overrideWithValue(widgetSource),
    habitRepositoryProvider.overrideWithValue(habits),
    todayItemsProvider.overrideWith((ref) async => const []),
    todayAnniversaryProjectionProvider.overrideWith((ref) async => const []),
    currentBusinessDateProvider.overrideWith(
      (ref) async => BusinessDate.parse('2026-08-11'),
    ),
  ],
  child: DailyGramApp(router: router),
);

final class _WidgetSource implements WidgetLaunchSource {
  _WidgetSource(this._pending);
  final List<WidgetLaunchTarget> _pending;
  final StreamController<void> _available = StreamController.broadcast();
  int deliveredTargets = 0;
  @override
  Stream<void> get pendingTargetAvailable => _available.stream;
  @override
  Future<WidgetLaunchTarget?> takePendingTarget() async {
    if (_pending.isEmpty) return null;
    deliveredTargets += 1;
    return _pending.removeAt(0);
  }

  void queue(WidgetLaunchTarget target) => _pending.add(target);
  void notifyAvailable() => _available.add(null);
}

final class _NoNotificationSource implements NotificationLaunchSource {
  @override
  Stream<void> get pendingTargetAvailable => const Stream.empty();
  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async => null;
}

final class _Settings implements AppSettingsRepository {
  _Settings({
    this.preferences = const AppPreferences.defaults(),
    this.deferInitial = false,
  });

  static const complete = AppPreferences(
    themeMode: AppThemePreference.system,
    rolloverMinute: 0,
    onboardingComplete: true,
  );
  AppPreferences preferences;
  final bool deferInitial;
  final StreamController<AppPreferences> _changes =
      StreamController.broadcast();
  @override
  Future<AppPreferences> load() async => preferences;
  @override
  Stream<AppPreferences> watch() async* {
    if (!deferInitial) yield preferences;
    yield* _changes.stream;
  }

  void emit(AppPreferences value) {
    preferences = value;
    _changes.add(value);
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) =>
      throw UnimplementedError();
  @override
  Future<void> setNotificationPrivacy(bool value) => throw UnimplementedError();
  @override
  Future<void> setOnboardingComplete(bool value) async {
    emit(
      AppPreferences(
        themeMode: preferences.themeMode,
        rolloverMinute: preferences.rolloverMinute,
        onboardingComplete: value,
      ),
    );
  }

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode value) =>
      throw UnimplementedError();
  @override
  Future<void> setRolloverMinute(int value) => throw UnimplementedError();
  @override
  Future<void> setThemeMode(AppThemePreference value) =>
      throw UnimplementedError();
}

final class _Habits implements HabitRepository {
  _Habits(this.values);
  final Map<String, Habit> values;
  @override
  Future<Habit?> getById(String habitId) async => values[habitId];
  @override
  Future<void> archive(ArchiveHabitCommand command) =>
      throw UnimplementedError();
  @override
  Future<void> create(CreateHabitCommand command) => throw UnimplementedError();
  @override
  Future<void> delete(DeleteHabitCommand command) => throw UnimplementedError();
  @override
  Future<List<Habit>> list() async => values.values.toList();
  @override
  Future<void> update(UpdateHabitCommand command) => throw UnimplementedError();
}
