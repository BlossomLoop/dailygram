import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/app/view/app_shell.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:dailygram/features/habits/domain/habit.dart' as domain;
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/habit_statistics_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

  testWidgets('restores the statistics detail route after process recreation', (
    tester,
  ) async {
    final requests = <HabitTrendKey>[];
    final firstRouter = createAppRouter(initialLocation: '/today');
    await tester.pumpWidget(_restorableApp(firstRouter, requests: requests));
    await tester.pumpAndSettle();
    firstRouter.go('/statistics/habit-1?period=month');
    await tester.pumpAndSettle();
    expect(
      firstRouter.state.uri.toString(),
      '/statistics/habit-1?period=month',
    );
    expect(
      tester
          .widget<HabitStatisticsPage>(find.byType(HabitStatisticsPage))
          .initialPeriod,
      StatisticsPeriod.month,
    );
    expect(
      tester
          .widget<SegmentedButton<StatisticsPeriod>>(
            find.byType(SegmentedButton<StatisticsPeriod>),
          )
          .selected,
      {StatisticsPeriod.month},
    );
    expect(requests.last.period, StatisticsPeriod.month);

    final restorationData = await tester.getRestorationData();
    await tester.pumpWidget(const SizedBox.shrink());
    firstRouter.dispose();

    final restoredRouter = createAppRouter(initialLocation: '/today');
    addTearDown(restoredRouter.dispose);
    await tester.pumpWidget(_restorableApp(restoredRouter, requests: requests));
    await tester.restoreFrom(restorationData);
    await tester.pumpAndSettle();

    expect(
      restoredRouter.state.uri.toString(),
      '/statistics/habit-1?period=month',
    );
    expect(
      tester
          .widget<HabitStatisticsPage>(find.byType(HabitStatisticsPage))
          .initialPeriod,
      StatisticsPeriod.month,
    );
    expect(find.byType(HabitStatisticsPage), findsOneWidget);
    expect(
      tester
          .widget<SegmentedButton<StatisticsPeriod>>(
            find.byType(SegmentedButton<StatisticsPeriod>),
          )
          .selected,
      {StatisticsPeriod.month},
    );
    expect(requests.last.period, StatisticsPeriod.month);
  });

  testWidgets('canonicalizes an unknown statistics period to week', (
    tester,
  ) async {
    final router = createAppRouter(
      initialLocation: '/statistics/habit-1?period=unknown',
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(_restorableApp(router));
    await tester.pumpAndSettle();

    expect(router.state.uri.toString(), '/statistics/habit-1?period=week');
    expect(
      tester
          .widget<HabitStatisticsPage>(find.byType(HabitStatisticsPage))
          .initialPeriod,
      StatisticsPeriod.week,
    );
  });

  testWidgets('route transitions own habit and period across reused pages', (
    tester,
  ) async {
    final requests = <HabitTrendKey>[];
    final router = createAppRouter(
      initialLocation: '/statistics/habit-a?period=month',
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_restorableApp(router, requests: requests));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/statistics/habit-a?period=month');
    expect(requests.last.habitId, 'habit-a');
    expect(requests.last.period, StatisticsPeriod.month);

    router.go('/statistics/habit-b?period=week');
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/statistics/habit-b?period=week');
    expect(
      tester
          .widget<SegmentedButton<StatisticsPeriod>>(
            find.byType(SegmentedButton<StatisticsPeriod>),
          )
          .selected,
      {StatisticsPeriod.week},
    );
    expect(requests.last.habitId, 'habit-b');
    expect(requests.last.period, StatisticsPeriod.week);

    router.go('/statistics/habit-a?period=month');
    await tester.pumpAndSettle();
    expect(requests.last.habitId, 'habit-a');
    expect(requests.last.period, StatisticsPeriod.month);
  });
}

Widget _restorableApp(GoRouter router, {List<HabitTrendKey>? requests}) =>
    ProviderScope(
      overrides: [
        appSettingsRepositoryProvider.overrideWithValue(
          const _AppSettingsRepositoryFake(),
        ),
        habitByIdProvider.overrideWith((ref, id) async => _restorableHabit(id)),
        habitLifetimeProvider.overrideWith(
          (ref, key) async => HabitLifetimeStatistics(
            habitId: key.habitId,
            cumulativeAchievedHabitDays: 0,
            currentContinuity: 0,
            longestContinuity: 0,
            continuityUnit: ContinuityUnit.day,
          ),
        ),
        habitTrendProvider.overrideWith((ref, key) async {
          requests?.add(key);
          return const [];
        }),
        currentBusinessDateProvider.overrideWith(
          (ref) async => BusinessDate.parse('2026-08-14'),
        ),
      ],
      child: DailyGramApp(router: router),
    );

domain.Habit _restorableHabit(String id) => domain.Habit(
  id: id,
  name: 'Fixture habit',
  recordType: domain.RecordType.count,
  unit: '次',
  targetValueMilli: 1000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: domain.HabitStatus.active,
  startsOn: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.utc(2026, 8, 1),
  updatedAtUtc: DateTime.utc(2026, 8, 1),
);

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
