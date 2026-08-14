import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/today/application/today_record_controller.dart';
import 'package:dailygram/features/today/domain/today_habit_item.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('renders an accessible loading state', (tester) async {
    final gate = Completer<List<TodayHabitItem>>();

    await _pumpPage(tester, loadItems: () => gate.future);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('正在读取今天的习惯'), findsOneWidget);
  });

  testWidgets('empty state offers create and all-habits destinations', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/today',
      routes: [
        GoRoute(path: '/today', builder: (_, _) => const TodayPage()),
        GoRoute(path: '/habits/new', builder: (_, _) => const Text('创建目的地')),
        GoRoute(path: '/habits', builder: (_, _) => const Text('习惯目的地')),
        GoRoute(
          path: '/anniversaries/new',
          builder: (_, _) => const Text('纪念日创建目的地'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayItemsProvider.overrideWith((ref) async => const []),
          todayAnniversaryProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
        ],
        child: _localizedApp(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('从第一个习惯开始'), findsOneWidget);
    expect(find.text('创建第一个习惯'), findsOneWidget);
    expect(find.text('全部习惯'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsNothing);

    await tester.tap(find.text('创建第一个习惯'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/habits/new');

    router.go('/today');
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部习惯'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/habits');

    router.go('/today');
    await tester.pumpAndSettle();
    expect(find.text('添加纪念日'), findsOneWidget);
    await tester.tap(find.text('添加纪念日'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/anniversaries/new');
  });

  testWidgets('renders partial progress, all record actions, and week text', (
    tester,
  ) async {
    final commands = _CommandsFake();
    final items = [
      _item(RecordType.boolean, id: 'boolean', complete: false),
      _item(RecordType.count, id: 'count', valueMilli: 2000),
      _item(RecordType.number, id: 'number', valueMilli: 2500),
      _item(RecordType.duration, id: 'duration', valueMilli: 60000),
      _item(RecordType.boolean, id: 'done', complete: true, valueMilli: 1000),
    ];

    await _pumpPage(
      tester,
      loadItems: () async => items,
      controller: _controller(commands),
    );
    await tester.pumpAndSettle();

    expect(find.text('1/5 已完成'), findsOneWidget);
    expect(find.text('本周 2/4 天'), findsWidgets);
    expect(find.text('完成'), findsWidgets);
    expect(find.text('待完成'), findsWidgets);

    final actionLabels = {
      'boolean': '完成',
      'count': '+1',
      'number': '+2.5 单位',
      'duration': '+1 分钟',
    };
    for (final MapEntry(:key, :value) in actionLabels.entries) {
      final id = key;
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('today-action-$id')),
        240,
      );
      expect(find.text(value), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('today-action-$id')));
      await tester.pump();
    }

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('today-action-done')),
      240,
    );
    expect(find.text('撤销'), findsOneWidget);
    expect(find.text('已完成'), findsWidgets);

    expect(commands.requests, hasLength(4));
    expect(commands.requests[0].action, isA<TodayToggleValue>());
    expect(
      commands.requests[1].action,
      isA<TodayIncrementValue>().having(
        (action) => action.incrementMilli,
        'incrementMilli',
        1000,
      ),
    );
    expect(
      commands.requests[2].action,
      isA<TodayIncrementValue>().having(
        (action) => action.incrementMilli,
        'incrementMilli',
        2500,
      ),
    );
    expect(
      commands.requests[3].action,
      isA<TodayIncrementValue>().having(
        (action) => action.incrementMilli,
        'incrementMilli',
        60000,
      ),
    );
  });

  testWidgets('opens habit details from a today card', (tester) async {
    final router = GoRouter(
      initialLocation: '/today',
      routes: [
        GoRoute(path: '/today', builder: (_, _) => const TodayPage()),
        GoRoute(
          path: '/habits/:habitId',
          builder: (_, state) => Text('详情 ${state.pathParameters['habitId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayItemsProvider.overrideWith(
            (ref) async => [_item(RecordType.count, id: 'water')],
          ),
          todayAnniversaryProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
          todayRecordControllerProvider.overrideWith(
            (ref) => _controller(_CommandsFake()),
          ),
        ],
        child: _localizedApp(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('today-details-water')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits/water');
    expect(find.text('详情 water'), findsOneWidget);
  });

  testWidgets('renders the all-complete summary', (tester) async {
    await _pumpPage(
      tester,
      loadItems: () async => [
        _item(RecordType.boolean, id: 'one', complete: true),
        _item(RecordType.boolean, id: 'two', complete: true),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('今天全部完成'), findsOneWidget);
    expect(find.text('2/2 已完成'), findsOneWidget);
  });

  testWidgets('renders up to three anniversaries without changing progress', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      loadItems: () async => [_item(RecordType.count, id: 'water')],
      loadAnniversaries: () async => [
        _anniversaryProjection('birthday', '生日', 1),
        _anniversaryProjection('wedding', '结婚纪念日', 2),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('最近纪念日'), findsOneWidget);
    expect(find.text('生日'), findsOneWidget);
    expect(find.text('结婚纪念日'), findsOneWidget);
    expect(find.text('0/1 已完成'), findsOneWidget);
  });

  testWidgets('anniversary failure stays isolated from habit records', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      loadItems: () async => [_item(RecordType.count, id: 'water')],
      loadAnniversaries: () async => throw const StorageFailure(
        code: 'anniversary_read_failed',
        userMessage: 'sensitive should not be shown',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('water'), findsOneWidget);
    expect(find.text('暂时无法读取纪念日，请重试'), findsOneWidget);
    expect(find.textContaining('sensitive'), findsNothing);
  });

  testWidgets('shows a semantic due-time hint without delivery claims', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      loadItems: () async => [
        _item(RecordType.count, id: 'due', reminderDue: true),
        _item(RecordType.count, id: 'later'),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text('已到提醒时间'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('已到提醒时间')), findsOneWidget);
    expect(find.textContaining('已送达'), findsNothing);
  });

  testWidgets('shows only the safe read failure and retries', (tester) async {
    var attempts = 0;
    const failure = AppFailure.storage(
      code: 'read_failed',
      userMessage: '暂时无法读取今天的数据',
      cause: '/private/database-path',
    );

    await _pumpPage(
      tester,
      loadItems: () async {
        attempts += 1;
        if (attempts == 1) throw failure;
        return const [];
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('暂时无法读取今天的数据'), findsOneWidget);
    expect(find.textContaining('database-path'), findsNothing);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('创建第一个习惯'), findsOneWidget);
  });

  testWidgets('rapid double tap writes the same habit only once', (
    tester,
  ) async {
    final gate = Completer<RecordWriteResult>();
    final commands = _CommandsFake(onRecord: (_) => gate.future);
    final controller = _controller(commands);

    await _pumpPage(
      tester,
      loadItems: () async => [_item(RecordType.count)],
      controller: controller,
    );
    await tester.pumpAndSettle();

    final action = find.byKey(const ValueKey('today-action-habit'));
    await tester.tap(action);
    await tester.tap(action);
    await tester.pump();

    expect(commands.requests, hasLength(1));
    expect(controller.isPending('habit'), isTrue);
    gate.complete(_writeResult('habit'));
    await tester.pumpAndSettle();
    expect(controller.isPending('habit'), isFalse);
  });

  testWidgets('write failure keeps the old value and shows a safe message', (
    tester,
  ) async {
    const failure = AppFailure.storage(
      code: 'write_failed',
      userMessage: '这次记录没有保存，请重试',
    );
    final controller = _controller(
      _CommandsFake(onRecord: (_) => Future.error(failure)),
    );

    await _pumpPage(
      tester,
      loadItems: () async => [_item(RecordType.count, valueMilli: 2000)],
      controller: controller,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('today-action-habit')));
    await tester.pumpAndSettle();

    expect(find.text('2 / 10 次'), findsOneWidget);
    expect(find.text('这次记录没有保存，请重试'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-action-habit')), findsOneWidget);
  });

  testWidgets('one habit success cannot clear another habit failure', (
    tester,
  ) async {
    final gates = <String, Completer<RecordWriteResult>>{};
    final commands = _CommandsFake(
      onRecord: (request) =>
          (gates[request.habitId] ??= Completer<RecordWriteResult>()).future,
    );

    await _pumpPage(
      tester,
      loadItems: () async => [
        _item(RecordType.count, id: 'habit-a'),
        _item(RecordType.count, id: 'habit-b'),
      ],
      controller: _controller(commands),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('today-action-habit-a')));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('today-action-habit-b')),
      300,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('today-action-habit-b')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('today-action-habit-b')));
    await tester.pump();

    gates['habit-b']!.completeError(
      const AppFailure.storage(
        code: 'habit_b_failed',
        userMessage: '习惯 B 没有保存',
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('习惯 B 没有保存'), findsOneWidget);

    gates['habit-a']!.complete(_writeResult('habit-a'));
    await tester.pumpAndSettle();
    expect(find.text('习惯 B 没有保存'), findsOneWidget);
  });

  testWidgets('supports narrow dark layout at 2x text scale', (tester) async {
    tester.view.physicalSize = const Size(480, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpPage(
      tester,
      loadItems: () async => [
        _item(RecordType.number, id: 'accessible', valueMilli: 2500),
      ],
      loadAnniversaries: () async => [
        _anniversaryProjection('birthday', '生日', 1),
      ],
      themeMode: ThemeMode.dark,
      textScaler: const TextScaler.linear(2),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final handle = tester.ensureSemantics();
    final labels = _todaySemanticsLabels(tester).toList(growable: false);
    expect(
      _todayIndexContaining(labels, '最近纪念日'),
      lessThan(_todayIndexContaining(labels, '生日')),
    );
    expect(
      tester.getSize(find.widgetWithText(TextButton, '全部纪念日')).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester
          .getSize(
            find.ancestor(of: find.text('生日'), matching: find.byType(ListTile)),
          )
          .height,
      greaterThanOrEqualTo(48),
    );
    handle.dispose();

    await tester.scrollUntilVisible(
      find.text('accessible'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('accessible'), findsOneWidget);
    expect(find.text('+2.5 单位'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('today-action-accessible')))
          .height,
      greaterThanOrEqualTo(48),
    );
  });
}

Iterable<String> _todaySemanticsLabels(WidgetTester tester) sync* {
  final root = tester
      .binding
      .renderViews
      .single
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  yield* _todayLabelsInTraversalOrder(root);
}

Iterable<String> _todayLabelsInTraversalOrder(SemanticsNode node) sync* {
  if (node.label.isNotEmpty) yield node.label;
  for (final child in node.debugListChildrenInOrder(
    DebugSemanticsDumpOrder.traversalOrder,
  )) {
    yield* _todayLabelsInTraversalOrder(child);
  }
}

int _todayIndexContaining(List<String> values, String needle) =>
    values.indexWhere((value) => value.contains(needle));

Future<void> _pumpPage(
  WidgetTester tester, {
  required Future<List<TodayHabitItem>> Function() loadItems,
  Future<List<AnniversaryProjection>> Function()? loadAnniversaries,
  TodayRecordController? controller,
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final currentController = controller ?? _controller(_CommandsFake());
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        todayItemsProvider.overrideWith((ref) => loadItems()),
        todayAnniversaryProjectionProvider.overrideWith(
          (ref) => loadAnniversaries?.call() ?? Future.value(const []),
        ),
        todayRecordControllerProvider.overrideWith((ref) => currentController),
      ],
      child: _localizedApp(
        home: const TodayPage(),
        themeMode: themeMode,
        textScaler: textScaler,
      ),
    ),
  );
}

AnniversaryProjection _anniversaryProjection(
  String id,
  String name,
  int days,
) => AnniversaryProjection(
  anniversary: Anniversary(
    id: id,
    name: name,
    dateSpec: AnniversaryDateSpec.gregorian(
      month: 8,
      day: 15,
      recurrence: AnniversaryRecurrence.yearly,
    ),
    colorToken: 'rose',
    sortOrder: 0,
    status: AnniversaryStatus.active,
    reminders: const [],
  ),
  previousDate: LocalDate(2025, 8, 15),
  nextDate: LocalDate(2026, 8, 15),
  daysLabel: AnniversaryDaysLabel.upcoming,
  daysValue: days,
);

MaterialApp _localizedApp({
  Widget? home,
  GoRouter? routerConfig,
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  Widget mediaQueryBuilder(BuildContext context, Widget? child) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child!,
    );
  }

  if (routerConfig != null) {
    return MaterialApp.router(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: routerConfig,
      theme: ThemeData.light(useMaterial3: true),
      darkTheme: ThemeData.dark(useMaterial3: true),
      themeMode: themeMode,
      builder: mediaQueryBuilder,
    );
  }
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData.light(useMaterial3: true),
    darkTheme: ThemeData.dark(useMaterial3: true),
    themeMode: themeMode,
    builder: mediaQueryBuilder,
    home: home,
  );
}

TodayRecordController _controller(TodayRecordCommands commands) {
  var id = 0;
  return TodayRecordController(
    commands: commands,
    deviceTimeContextSource: const _TimeSource(),
    nextOperationId: () => 'operation-${++id}',
    refresh: (_) {},
  );
}

TodayHabitItem _item(
  RecordType type, {
  String id = 'habit',
  int valueMilli = 0,
  bool complete = false,
  bool reminderDue = false,
}) {
  final now = DateTime.utc(2026);
  final duration = type == RecordType.duration;
  return TodayHabitItem(
    habit: Habit(
      id: id,
      name: id,
      recordType: type,
      unit: duration
          ? '分钟'
          : type == RecordType.number
          ? '单位'
          : '次',
      targetValueMilli: type == RecordType.boolean
          ? 1000
          : duration
          ? 600000
          : 10000,
      widgetStepMilli: duration
          ? 60000
          : type == RecordType.number
          ? 2500
          : 1000,
      colorToken: 'blue',
      sortOrder: 0,
      status: HabitStatus.active,
      startsOn: BusinessDate(2026, 1, 1),
      createdAtUtc: now,
      updatedAtUtc: now,
    ),
    valueMilli: valueMilli,
    targetValueMilli: type == RecordType.boolean
        ? 1000
        : duration
        ? 600000
        : 10000,
    isComplete: complete,
    weeklyCompletedDays: 2,
    weeklyTargetDays: 4,
    isReminderDue: reminderDue,
  );
}

RecordWriteResult _writeResult(String habitId) {
  final now = DateTime.utc(2026, 8, 2);
  return RecordWriteResult(
    record: HabitRecord(
      habitId: habitId,
      businessDate: BusinessDate(2026, 8, 2),
      valueMilli: 1000,
      isComplete: false,
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
      createdAtUtc: now,
      updatedAtUtc: now,
      writeSource: WriteSource.app,
    ),
    didApply: true,
  );
}

final class _CommandsFake implements TodayRecordCommands {
  _CommandsFake({this.onRecord});

  final Future<RecordWriteResult> Function(TodayRecordRequest request)?
  onRecord;
  final List<TodayRecordRequest> requests = [];

  @override
  Future<RecordProjectionCommit> record(TodayRecordRequest request) async {
    requests.add(request);
    final result =
        await (onRecord?.call(request) ??
            Future.value(_writeResult(request.habitId)));
    return RecordProjectionCommit(
      habitId: request.habitId,
      businessDate: result.record?.businessDate ?? BusinessDate(2026, 8, 2),
      scheduleKind: ScheduleKind.weekdays,
      writeResult: result,
    );
  }
}

final class _TimeSource implements DeviceTimeContextSource {
  const _TimeSource();

  @override
  Future<DeviceTimeContext> current() async {
    return const DeviceTimeContext(
      timezoneId: 'Asia/Shanghai',
      utcOffsetMinutes: 480,
    );
  }
}
