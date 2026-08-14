import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/calendar/application/calendar_projection_service.dart';
import 'package:dailygram/features/calendar/presentation/calendar_page.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/application/habit_projection_invalidator.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../fixtures/statistics/statistics_cases_loader.dart';

void main() {
  testWidgets('renders loading and fixed safe error with retry', (
    tester,
  ) async {
    final pending = Completer<CalendarMonthProjection>();
    var attempts = 0;
    await tester.pumpWidget(
      _app(
        projection: (key) {
          attempts += 1;
          if (attempts == 1) throw StateError('private path');
          return pending.future;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('无法读取月历，请重试'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('changes month key and keeps a fixed 42-cell grid', (
    tester,
  ) async {
    final requested = <CalendarMonthKey>[];
    await tester.pumpWidget(
      _app(
        projection: (key) async {
          requested.add(key);
          return _emptyProjection(key);
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('calendar-grid-cell')), findsNWidgets(42));
    expect(
      find.bySemanticsLabel('2026-08-10，无每日必做目标，0 条记录已达标'),
      findsOneWidget,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('当日没有习惯数据'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('calendar-next-month')));
    await tester.pumpAndSettle();
    expect(requested, [CalendarMonthKey(2026, 8), CalendarMonthKey(2026, 9)]);
    await tester.tap(find.byKey(const ValueKey('calendar-previous-month')));
    await tester.pumpAndSettle();
    expect(requested.last, CalendarMonthKey(2026, 8));
  });

  testWidgets('does not select today when it is an outside-month cell', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        today: BusinessDate.parse('2026-08-31'),
        projection: (key) async => _emptyProjection(key),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('calendar-next-month')));
    await tester.pumpAndSettle();

    final semantics = tester
        .widgetList<Semantics>(find.byKey(const ValueKey('calendar-grid-cell')))
        .singleWhere((widget) => widget.properties.label == '2026-08-31，非当月');
    expect(semantics.properties.selected, isFalse);
  });

  testWidgets('shows quota dual status and navigates only editable dates', (
    tester,
  ) async {
    final projection = _quotaProjection();
    final router = GoRouter(
      initialLocation: '/calendar',
      routes: [
        GoRoute(path: '/calendar', builder: (_, _) => const CalendarPage()),
        GoRoute(
          path: '/habits/:habitId/history/:date',
          builder: (_, state) =>
              Text('history:${state.pathParameters['date']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _app(projection: (_) async => projection, router: router),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel(RegExp('2026-08-11')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('未来日期'), findsOneWidget);
    expect(find.text('补录'), findsNothing);
    expect(find.textContaining('未完成'), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('2026-08-03')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('无每日必做目标'), findsOneWidget);
    expect(find.text('1 条记录已达标'), findsOneWidget);
    expect(find.textContaining('目标 1 次'), findsOneWidget);
    expect(find.textContaining('本周 4/3 天'), findsOneWidget);
    await tester.tap(find.text('补录'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/habits/quota/history/2026-08-03');
  });

  testWidgets('disables month navigation at BusinessDate bounds', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        today: BusinessDate.parse('0001-01-01'),
        projection: (key) async => _emptyProjection(key),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('calendar-previous-month')),
          )
          .onPressed,
      isNull,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        today: BusinessDate.parse('9999-11-01'),
        projection: (key) async => _emptyProjection(key),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('calendar-next-month')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('does not navigate from a date before habit startsOn', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/calendar',
      routes: [
        GoRoute(path: '/calendar', builder: (_, _) => const CalendarPage()),
        GoRoute(
          path: '/habits/:habitId/history/:date',
          builder: (_, state) =>
              Text('history:${state.pathParameters['date']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _app(projection: (_) async => _midweekProjection(), router: router),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel(RegExp('2026-08-03')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.textContaining('习惯开始前'), findsOneWidget);
    expect(find.text('补录'), findsNothing);
    expect(router.state.uri.path, '/calendar');
  });

  testWidgets('preserves a successful month while refresh is pending', (
    tester,
  ) async {
    final next = Completer<CalendarMonthProjection>();
    var attempts = 0;
    await tester.pumpWidget(
      _app(
        projection: (key) {
          attempts += 1;
          return attempts == 1
              ? Future.value(_emptyProjection(key))
              : next.future;
        },
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(CalendarPage));
    ProviderScope.containerOf(
      context,
    ).invalidate(calendarMonthProvider(CalendarMonthKey(2026, 8)));
    await tester.pump();

    expect(find.byKey(const ValueKey('calendar-grid-cell')), findsNWidgets(42));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    next.completeError(StateError('private refresh failure'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-grid-cell')), findsNWidgets(42));
    expect(find.text('无法读取月历，请重试'), findsOneWidget);
    expect(find.textContaining('private refresh failure'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('renders exact record precision and effective targets', (
    tester,
  ) async {
    final projection = _projectionWithRows([
      _row(
        id: 'number',
        name: 'Number',
        type: RecordType.number,
        unit: '升',
        valueMilli: 1234,
        targetMilli: 1235,
      ),
      _row(
        id: 'duration',
        name: 'Duration',
        type: RecordType.duration,
        unit: '分钟',
        valueMilli: 90000,
        targetMilli: 90000,
      ),
    ]);
    await tester.pumpWidget(_app(projection: (_) async => projection));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.textContaining('实际 1.234 升，目标 1.235 升'), findsOneWidget);
    expect(find.textContaining('实际 1.5 分钟，目标 1.5 分钟'), findsOneWidget);
  });

  testWidgets('keeps month cells at least 48dp at 240dp width', (tester) async {
    tester.view.physicalSize = const Size(240, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(projection: (key) async => _emptyProjection(key)),
    );
    await tester.pumpAndSettle();

    final cell = find.bySemanticsLabel('2026-08-10，无每日必做目标，0 条记录已达标');
    expect(tester.getSize(cell).width, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('lazily builds selected-day habit cards', (tester) async {
    final projection = _projectionWithRows(
      List.generate(
        500,
        (index) => _row(id: 'habit-$index', name: 'Habit $index'),
      ),
    );
    await tester.pumpWidget(_app(projection: (_) async => projection));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pump();

    expect(find.byType(Card).evaluate().length, lessThan(50));
  });

  testWidgets('uses distinct colors for all calendar statuses', (tester) async {
    await tester.pumpWidget(
      _app(projection: (_) async => _projectionWithAllStatuses()),
    );
    await tester.pumpAndSettle();

    final colors = {
      tester.widget<Icon>(find.byIcon(Icons.check_circle_outline).first).color,
      tester.widget<Icon>(find.byIcon(Icons.cancel_outlined).first).color,
      tester.widget<Icon>(find.byIcon(Icons.schedule_outlined).first).color,
      tester.widget<Icon>(find.byIcon(Icons.remove_circle_outline).first).color,
      tester.widget<Icon>(find.byIcon(Icons.timelapse_outlined).first).color,
    };
    expect(colors, hasLength(5));
  });

  testWidgets('keeps narrow dark 2x layout and semantic traversal closed', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(240, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        projection: (_) async => _quotaProjection(),
        themeMode: ThemeMode.dark,
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('calendar-previous-month')))
          .height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('calendar-next-month'))).height,
      greaterThanOrEqualTo(48),
    );
    final handle = tester.ensureSemantics();
    final labels = _semanticsLabels(tester).toList(growable: false);
    printOnFailure('calendar semantics: $labels');
    _expectSemanticOrder(labels, ['日历', '2026 年 8 月', '2026-08-10', 'Quota']);
    handle.dispose();
  });
}

final _today = BusinessDate.parse('2026-08-10');

Widget _app({
  required Future<CalendarMonthProjection> Function(CalendarMonthKey key)
  projection,
  GoRouter? router,
  BusinessDate? today,
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final child = ProviderScope(
    overrides: [
      currentBusinessDateProvider.overrideWith((ref) async => today ?? _today),
      calendarMonthProvider.overrideWith((ref, key) => projection(key)),
    ],
    child: router == null
        ? MaterialApp(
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
            home: const CalendarPage(),
          )
        : MaterialApp.router(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
  );
  return child;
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

CalendarMonthProjection _quotaProjection() {
  final fixture = loadStatisticsCases(
    'test/fixtures/statistics/statistics_cases_v1.json',
  ).singleWhere((value) => value.id == 'quota_achieved_week');
  return const CalendarProjectionService().project(
    snapshot: StatisticsSnapshot(
      coveredFromInclusive: BusinessDate.parse('2026-07-27'),
      coveredToInclusive: BusinessDate.parse('2026-09-06'),
      habits: fixture.snapshot.habits,
      schedules: fixture.snapshot.schedules,
      pauses: fixture.snapshot.pauses,
      records: fixture.snapshot.records,
    ),
    month: CalendarMonthKey(2026, 8),
    asOf: fixture.asOf,
  );
}

CalendarMonthProjection _emptyProjection(CalendarMonthKey key) {
  final periodKey = StatisticsPeriodKey(
    period: StatisticsPeriod.month,
    anchorBusinessDate: key.fromInclusive,
  );
  return const CalendarProjectionService().project(
    snapshot: StatisticsSnapshot(
      coveredFromInclusive: periodKey.projectionFromInclusive,
      coveredToInclusive: periodKey.projectionToInclusive,
      habits: [],
      schedules: [],
      pauses: [],
      records: [],
    ),
    month: key,
    asOf: _today,
  );
}

CalendarMonthProjection _midweekProjection() {
  final fixture = loadStatisticsCases(
    'test/fixtures/statistics/statistics_cases_v1.json',
  ).singleWhere((value) => value.id == 'start_midweek');
  return const CalendarProjectionService().project(
    snapshot: StatisticsSnapshot(
      coveredFromInclusive: BusinessDate.parse('2026-07-27'),
      coveredToInclusive: BusinessDate.parse('2026-09-06'),
      habits: fixture.snapshot.habits,
      schedules: fixture.snapshot.schedules,
      pauses: fixture.snapshot.pauses,
      records: fixture.snapshot.records,
    ),
    month: CalendarMonthKey(2026, 8),
    asOf: fixture.asOf,
  );
}

CalendarMonthProjection _projectionWithAllStatuses() {
  final base = _emptyProjection(CalendarMonthKey(2026, 8));
  final statuses = CalendarHardGoalStatus.values.iterator;
  var currentStatus = statuses.moveNext() ? statuses.current : null;
  final cells = base.cells
      .map((cell) {
        if (!cell.inMonth || currentStatus == null) return cell;
        final status = currentStatus!;
        currentStatus = statuses.moveNext() ? statuses.current : null;
        return CalendarGridCell(
          businessDate: cell.businessDate,
          inMonth: true,
          summary: CalendarDayProjection(
            businessDate: cell.businessDate,
            hardGoalStatus: status,
            completedEligibleRecordCount: 0,
            completedRequiredCount: 0,
            requiredCount: status == CalendarHardGoalStatus.noGoal ? 0 : 1,
          ),
        );
      })
      .toList(growable: false);
  return CalendarMonthProjection(
    key: base.key,
    asOf: base.asOf,
    cells: cells,
    days: const {},
  );
}

CalendarMonthProjection _projectionWithRows(
  List<CalendarHabitDayProjection> rows,
) {
  final base = _emptyProjection(CalendarMonthKey(2026, 8));
  return CalendarMonthProjection(
    key: base.key,
    asOf: _today,
    cells: base.cells,
    days: {
      _today: CalendarDateDetails(
        businessDate: _today,
        summary: base.day(_today)!.summary,
        habits: rows,
      ),
    },
  );
}

CalendarHabitDayProjection _row({
  required String id,
  required String name,
  RecordType type = RecordType.count,
  String unit = '次',
  int? valueMilli,
  int targetMilli = 1000,
}) {
  final record = valueMilli == null
      ? null
      : HabitRecord(
          habitId: id,
          businessDate: _today,
          valueMilli: valueMilli,
          isComplete: valueMilli >= targetMilli,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          createdAtUtc: DateTime.utc(2026, 8, 10),
          updatedAtUtc: DateTime.utc(2026, 8, 10),
          writeSource: WriteSource.app,
        );
  return CalendarHabitDayProjection(
    habitId: id,
    name: name,
    recordType: type,
    unit: unit,
    scheduleKind: ScheduleKind.weekdays,
    source: DailyRequirementSource.scheduled,
    record: record,
    effectiveTargetValueMilli: targetMilli,
    required: true,
    eligible: true,
    canEdit: true,
    quotaProgress: null,
  );
}
