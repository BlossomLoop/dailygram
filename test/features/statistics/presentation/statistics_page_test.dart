import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/statistics_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('shows bounded active summary and all habit statuses', (
    tester,
  ) async {
    final requests = <StatisticsPeriodKey>[];
    await tester.pumpWidget(
      _overviewApp(
        habits: [
          _habit('active', 'Active', HabitStatus.active, 0),
          _habit('paused', 'Paused', HabitStatus.paused, 1),
          _habit('archived', 'Archived', HabitStatus.archived, 2),
        ],
        load: (key) async {
          requests.add(key);
          return StatisticsOverview(
            aggregate: const PeriodStatistics(
              completedUnits: 5,
              targetUnits: 10,
              eligibleHabitCount: 2,
              provisional: true,
            ),
            byHabit: const {
              'active': PeriodStatistics(
                completedUnits: 1,
                targetUnits: 2,
                eligibleHabitCount: 1,
                provisional: true,
              ),
              'paused': PeriodStatistics(
                completedUnits: 0,
                targetUnits: 0,
                eligibleHabitCount: 0,
                provisional: false,
              ),
              'archived': PeriodStatistics(
                completedUnits: 2,
                targetUnits: 3,
                eligibleHabitCount: 1,
                provisional: false,
              ),
            },
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('50%'), findsOneWidget);
    expect(find.text('5/10 个目标单位'), findsOneWidget);
    expect(find.text('2 个有效习惯'), findsOneWidget);
    expect(find.text('当前周期仍在进行'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('已归档'), findsOneWidget);
    expect(find.text('1/2 个目标单位 · 暂定'), findsOneWidget);
    expect(find.text('2/3 个目标单位'), findsOneWidget);
    expect(find.text('不适用'), findsOneWidget);
    expect(requests.single.period, StatisticsPeriod.week);

    await tester.tap(find.text('月'));
    await tester.pumpAndSettle();
    expect(requests.last.period, StatisticsPeriod.month);
    expect(requests, hasLength(2));
  });

  testWidgets('closes not-applicable, insufficient and safe retry states', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      _overviewApp(
        habits: const [],
        load: (key) async {
          attempts += 1;
          if (attempts == 1) throw StateError('private sql path');
          return StatisticsOverview(
            aggregate: const PeriodStatistics(
              completedUnits: 0,
              targetUnits: 0,
              eligibleHabitCount: 0,
              provisional: false,
            ),
            byHabit: const {},
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('无法读取统计，请重试'), findsOneWidget);
    expect(find.textContaining('private sql path'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('数据不足'), findsOneWidget);
    expect(find.text('不适用'), findsOneWidget);
    expect(find.text('还没有可查看的习惯'), findsOneWidget);
  });

  testWidgets('opens archived habit statistics outside the indexed shell', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/statistics',
      routes: [
        GoRoute(path: '/statistics', builder: (_, _) => const StatisticsPage()),
        GoRoute(
          path: '/statistics/:habitId',
          builder: (_, state) =>
              Scaffold(body: Text('detail:${state.pathParameters['habitId']}')),
        ),
      ],
    );
    await tester.pumpWidget(
      _overviewApp(
        router: router,
        habits: [_habit('archived', 'Archived', HabitStatus.archived, 0)],
        load: (_) async => StatisticsOverview(
          aggregate: const PeriodStatistics(
            completedUnits: 0,
            targetUnits: 0,
            eligibleHabitCount: 0,
            provisional: false,
          ),
          byHabit: const {
            'archived': PeriodStatistics(
              completedUnits: 0,
              targetUnits: 0,
              eligibleHabitCount: 0,
              provisional: false,
            ),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Archived'));
    await tester.pumpAndSettle();
    expect(find.text('detail:archived'), findsOneWidget);
  });

  testWidgets('lazily builds a large habit chooser without lifetime reads', (
    tester,
  ) async {
    await tester.pumpWidget(
      _overviewApp(
        habits: List.generate(
          500,
          (index) =>
              _habit('habit-$index', 'Habit $index', HabitStatus.active, index),
        ),
        load: (_) async => StatisticsOverview(
          aggregate: const PeriodStatistics(
            completedUnits: 0,
            targetUnits: 0,
            eligibleHabitCount: 500,
            provisional: false,
          ),
          byHabit: {
            for (var index = 0; index < 500; index += 1)
              'habit-$index': const PeriodStatistics(
                completedUnits: 0,
                targetUnits: 0,
                eligibleHabitCount: 0,
                provisional: false,
              ),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ListTile).evaluate().length, lessThan(30));
  });
}

Widget _overviewApp({
  required List<Habit> habits,
  required Future<StatisticsOverview> Function(StatisticsPeriodKey key) load,
  GoRouter? router,
}) {
  return ProviderScope(
    overrides: [
      currentBusinessDateProvider.overrideWith(
        (ref) async => BusinessDate.parse('2026-08-13'),
      ),
      allHabitsProvider.overrideWith((ref) async => habits),
      statisticsOverviewProvider.overrideWith((ref, key) => load(key)),
    ],
    child: router == null
        ? const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatisticsPage(),
          )
        : MaterialApp.router(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
  );
}

Habit _habit(String id, String name, HabitStatus status, int sortOrder) =>
    Habit(
      id: id,
      name: name,
      recordType: RecordType.count,
      unit: '次',
      targetValueMilli: 1000,
      widgetStepMilli: 1000,
      colorToken: 'blue',
      sortOrder: sortOrder,
      status: status,
      startsOn: BusinessDate.parse('2026-08-01'),
      createdAtUtc: DateTime.utc(2026, 8, 1),
      updatedAtUtc: DateTime.utc(2026, 8, 1),
    );
