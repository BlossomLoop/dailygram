import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/habit_statistics_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows lifetime cards and requests seven-day then month trend', (
    tester,
  ) async {
    final requests = <HabitTrendKey>[];
    final habit = _habit(RecordType.count);
    await tester.pumpWidget(
      _detailApp(
        habit: habit,
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit',
          cumulativeAchievedHabitDays: 12,
          currentContinuity: 3,
          longestContinuity: 8,
          continuityUnit: ContinuityUnit.day,
        ),
        loadTrend: (key) async {
          requests.add(key);
          return _points(key.periodKey);
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test habit'), findsOneWidget);
    expect(find.text('进行中 · 计次型'), findsOneWidget);
    expect(find.text('累计达标习惯日'), findsOneWidget);
    expect(find.text('12 天'), findsOneWidget);
    expect(find.text('当前连续'), findsOneWidget);
    expect(find.text('3 天'), findsOneWidget);
    expect(find.text('最长连续'), findsOneWidget);
    expect(find.text('8 天'), findsOneWidget);
    expect(requests.single.period, StatisticsPeriod.week);
    expect(
      requests.single.periodKey.naturalFromInclusive,
      BusinessDate.parse('2026-08-10'),
    );
    expect(
      find.byKey(const ValueKey('trend-point-2026-08-10')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('trend-point-2026-08-16')),
      findsOneWidget,
    );

    await tester.tap(find.text('月'));
    await tester.pumpAndSettle();
    expect(requests.last.period, StatisticsPeriod.month);
    expect(
      find.byKey(const ValueKey('trend-point-2026-08-01')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('trend-point-2026-08-31')),
      findsOneWidget,
    );
  });

  testWidgets('uses week as the quota continuity unit', (tester) async {
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(RecordType.count, status: HabitStatus.paused),
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit',
          cumulativeAchievedHabitDays: 5,
          currentContinuity: 2,
          longestContinuity: 4,
          continuityUnit: ContinuityUnit.week,
        ),
        loadTrend: (key) async => _points(key.periodKey),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已暂停 · 计次型'), findsOneWidget);
    expect(find.text('2 周'), findsOneWidget);
    expect(find.text('4 周'), findsOneWidget);
  });

  testWidgets('route period changes replace the reused page state', (
    tester,
  ) async {
    final requests = <HabitTrendKey>[];
    const scopeKey = ValueKey('reused-statistics-detail-scope');
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(RecordType.count, id: 'habit-a'),
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit',
          cumulativeAchievedHabitDays: 5,
          currentContinuity: 2,
          longestContinuity: 4,
          continuityUnit: ContinuityUnit.day,
        ),
        loadTrend: (key) async {
          requests.add(key);
          return _points(key.periodKey);
        },
        habitId: 'habit-a',
        initialPeriod: StatisticsPeriod.month,
        scopeKey: scopeKey,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<StatisticsPeriod>>(
            find.byType(SegmentedButton<StatisticsPeriod>),
          )
          .selected,
      {StatisticsPeriod.month},
    );
    expect(requests.last.period, StatisticsPeriod.month);

    await tester.pumpWidget(
      _detailApp(
        habit: _habit(RecordType.count, id: 'habit-b'),
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit-b',
          cumulativeAchievedHabitDays: 5,
          currentContinuity: 2,
          longestContinuity: 4,
          continuityUnit: ContinuityUnit.day,
        ),
        loadTrend: (key) async {
          requests.add(key);
          return _points(key.periodKey);
        },
        habitId: 'habit-b',
        initialPeriod: StatisticsPeriod.week,
        scopeKey: scopeKey,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SegmentedButton<StatisticsPeriod>>(
            find.byType(SegmentedButton<StatisticsPeriod>),
          )
          .selected,
      {StatisticsPeriod.week},
    );
    expect(requests.last.period, StatisticsPeriod.week);
    expect(requests.last.habitId, 'habit-b');
  });

  testWidgets('closes missing and data-insufficient states', (tester) async {
    await tester.pumpWidget(
      _detailApp(habit: null, lifetime: null, loadTrend: (_) async => null),
    );
    await tester.pumpAndSettle();
    expect(find.text('没有找到这个习惯'), findsOneWidget);

    await tester.pumpWidget(
      _detailApp(
        habit: _habit(RecordType.boolean),
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit',
          cumulativeAchievedHabitDays: 0,
          currentContinuity: 0,
          longestContinuity: 0,
          continuityUnit: ContinuityUnit.day,
        ),
        loadTrend: (_) async => const [],
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('趋势数据不足'), findsOneWidget);
  });

  testWidgets('reports a fixed trend error and retries safely', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(RecordType.count),
        lifetime: const HabitLifetimeStatistics(
          habitId: 'habit',
          cumulativeAchievedHabitDays: 0,
          currentContinuity: 0,
          longestContinuity: 0,
          continuityUnit: ContinuityUnit.day,
        ),
        loadTrend: (key) async {
          attempts += 1;
          if (attempts == 1) throw StateError('private trend path');
          return _points(key.periodKey);
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('无法读取统计，请重试'), findsOneWidget);
    expect(find.textContaining('private trend path'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(
      find.byKey(const ValueKey('statistics-trend-chart')),
      findsOneWidget,
    );
  });

  testWidgets(
    'keeps narrow dark 2x lifetime chart and point semantics ordered',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(240, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _detailApp(
          habit: _habit(RecordType.count),
          lifetime: const HabitLifetimeStatistics(
            habitId: 'habit',
            cumulativeAchievedHabitDays: 12,
            currentContinuity: 3,
            longestContinuity: 8,
            continuityUnit: ContinuityUnit.day,
          ),
          loadTrend: (key) async => _points(key.periodKey),
          themeMode: ThemeMode.dark,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(SegmentedButton<StatisticsPeriod>)).height,
        greaterThanOrEqualTo(48),
      );
      final handle = tester.ensureSemantics();
      final labels = _semanticsLabels(tester).toList(growable: false);
      printOnFailure('habit statistics semantics: $labels');
      _expectSemanticOrder(labels, [
        'Test habit',
        '累计达标习惯日',
        '周',
        '趋势图',
        '8月10日',
      ]);
      handle.dispose();
    },
  );
}

Widget _detailApp({
  required Habit? habit,
  required HabitLifetimeStatistics? lifetime,
  required Future<List<TrendPoint>?> Function(HabitTrendKey key) loadTrend,
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  String? restorationScopeId,
  String habitId = 'habit',
  StatisticsPeriod initialPeriod = StatisticsPeriod.week,
  Key? scopeKey,
}) {
  return ProviderScope(
    key: scopeKey ?? UniqueKey(),
    overrides: [
      currentBusinessDateProvider.overrideWith(
        (ref) async => BusinessDate.parse('2026-08-13'),
      ),
      habitByIdProvider.overrideWith((ref, id) async => habit),
      habitLifetimeProvider.overrideWith((ref, key) async => lifetime),
      habitTrendProvider.overrideWith((ref, key) => loadTrend(key)),
    ],
    child: MaterialApp(
      restorationScopeId: restorationScopeId,
      locale: const Locale('zh'),
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: HabitStatisticsPage(habitId: habitId, initialPeriod: initialPeriod),
    ),
  );
}

Iterable<String> _semanticsLabels(WidgetTester tester) sync* {
  final root = tester
      .binding
      .renderViews
      .single
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  yield* _labelsInTraversalOrder(root);
}

Iterable<String> _labelsInTraversalOrder(SemanticsNode node) sync* {
  if (node.label.isNotEmpty) yield node.label;
  for (final child in node.debugListChildrenInOrder(
    DebugSemanticsDumpOrder.traversalOrder,
  )) {
    yield* _labelsInTraversalOrder(child);
  }
}

void _expectSemanticOrder(List<String> values, List<String> needles) {
  final indexes = [
    for (final needle in needles)
      values.indexWhere((value) => value.contains(needle)),
  ];
  for (var index = 0; index < needles.length; index++) {
    expect(indexes[index], greaterThanOrEqualTo(0), reason: needles[index]);
  }
  for (var index = 1; index < indexes.length; index++) {
    expect(indexes[index - 1], lessThan(indexes[index]));
  }
}

Habit _habit(
  RecordType type, {
  HabitStatus status = HabitStatus.active,
  String id = 'habit',
}) => Habit(
  id: id,
  name: 'Test habit',
  recordType: type,
  unit: type == RecordType.duration ? '分钟' : '次',
  targetValueMilli: type == RecordType.boolean ? 1000 : 10000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: status,
  startsOn: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.utc(2026, 8, 1),
  updatedAtUtc: DateTime.utc(2026, 8, 1),
);

List<TrendPoint> _points(StatisticsPeriodKey key) {
  final result = <TrendPoint>[];
  var date = key.naturalFromInclusive;
  while (true) {
    result.add(
      TrendPoint(
        businessDate: date,
        rawValueMilli: date.day == 13 ? 12000 : null,
        effectiveTargetValueMilli: 10000,
        eligible: true,
        complete: date.day == 13,
      ),
    );
    if (date == key.naturalToInclusive) return result;
    date = date.addDays(1);
  }
}
