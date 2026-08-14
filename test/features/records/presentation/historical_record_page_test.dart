import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/records/application/historical_record_controller.dart';
import 'package:dailygram/features/records/presentation/historical_record_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('no record starts at zero and saves zero without backfill copy', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_pageApp(record: null, commands: commands));
    await tester.pumpAndSettle();

    expect(find.text('编辑历史记录'), findsOneWidget);
    expect(find.text('2026-08-01'), findsWidgets);
    expect(find.text('计次型'), findsOneWidget);
    expect(find.text('页'), findsWidgets);
    expect(find.textContaining('补录'), findsNothing);
    expect(_valueField(tester).controller!.text, '0');
    expect(find.text('删除记录'), findsNothing);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final action = commands.requests.single.action as HistoricalSetValue;
    expect(action.valueMilli, 0);
  });

  testWidgets(
    'existing archived habit exposes original value and saves edits',
    (tester) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(
        _pageApp(
          habit: _habit(status: HabitStatus.archived),
          record: _record(2500),
          commands: commands,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('原值：2.5 页'), findsOneWidget);
      expect(find.text('已归档'), findsOneWidget);
      await tester.enterText(
        find.byKey(HistoricalRecordPage.valueFieldKey),
        '3.75',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      final action = commands.requests.single.action as HistoricalSetValue;
      expect(action.valueMilli, 3750);
    },
  );

  testWidgets('failed save keeps input and remains retryable', (tester) async {
    var attempts = 0;
    final commands = _CommandsFake(
      onRecord: (_) async {
        if (++attempts == 1) {
          throw const AppFailure.storage(
            code: 'history_write_failed',
            userMessage: '没有保存成功，请重试',
          );
        }
        return null;
      },
    );
    await tester.pumpWidget(
      _pageApp(record: _record(2000), commands: commands),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(HistoricalRecordPage.valueFieldKey),
      '9.25',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('没有保存成功，请重试'), findsOneWidget);
    expect(_valueField(tester).controller!.text, '9.25');

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(commands.requests, hasLength(2));
    expect(
      (commands.requests.last.action as HistoricalSetValue).valueMilli,
      9250,
    );
  });

  testWidgets('invalid or negative input never writes', (tester) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_pageApp(record: null, commands: commands));
    await tester.pumpAndSettle();

    for (final value in ['not-a-number', '-1']) {
      await tester.enterText(
        find.byKey(HistoricalRecordPage.valueFieldKey),
        value,
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('请输入大于或等于 0 的有效数值'), findsOneWidget);
    }
    expect(commands.requests, isEmpty);
  });

  testWidgets('delete requires confirmation and writes once', (tester) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _pageApp(record: _record(2000), commands: commands),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('删除记录'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(_dialogButton('取消'));
    await tester.pumpAndSettle();
    expect(commands.requests, isEmpty);

    await tester.tap(find.text('删除记录'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('删除'));
    await tester.pumpAndSettle();
    expect(commands.requests.single.action, isA<HistoricalDelete>());
  });

  testWidgets('loading is a safe state', (tester) async {
    await tester.pumpWidget(_pageApp(habitLoading: true));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('read failure is safe and retryable', (tester) async {
    await tester.pumpWidget(_pageApp(recordFailure: true));
    await tester.pumpAndSettle();
    expect(find.text('暂时无法读取这一天的记录，请重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('missing habit is a safe state', (tester) async {
    await tester.pumpWidget(_pageApp(habit: null));
    await tester.pumpAndSettle();
    expect(find.text('没有找到这个习惯'), findsOneWidget);
  });

  testWidgets('router accepts strict dates and rejects malformed dates', (
    tester,
  ) async {
    final validRouter = createAppRouter(
      initialLocation: '/habits/habit-1/history/2026-08-01',
    );
    addTearDown(validRouter.dispose);
    await tester.pumpWidget(
      _routerApp(router: validRouter, key: _key, record: null),
    );
    await tester.pumpAndSettle();
    expect(find.text('编辑历史记录'), findsOneWidget);

    final invalidRouter = createAppRouter(
      initialLocation: '/habits/habit-1/history/2026-8-1',
    );
    addTearDown(invalidRouter.dispose);
    await tester.pumpWidget(
      _routerApp(router: invalidRouter, key: _key, record: null),
    );
    await tester.pumpAndSettle();
    expect(find.text('日期无效'), findsOneWidget);
    expect(find.byType(HistoricalRecordPage), findsNothing);
  });

  testWidgets('editor remains usable on a narrow screen at text scale 2', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _pageApp(record: _record(2500), textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('保存'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('保存'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching the route key reloads the selected date value', (
    tester,
  ) async {
    final secondKey = HistoricalRecordKey(
      habitId: 'habit-1',
      businessDate: BusinessDate(2026, 8, 2),
    );
    var selectedKey = _key;
    late StateSetter updateHost;
    final controller = HistoricalRecordController(
      commands: _CommandsFake(),
      deviceTimeContextSource: const _TimeSource(),
      refresh: (_) {},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          habitByIdProvider('habit-1').overrideWith((ref) async => _habit()),
          historicalRecordProvider(
            _key,
          ).overrideWith((ref) async => _record(1000)),
          historicalRecordProvider(secondKey).overrideWith(
            (ref) async => HabitRecord(
              habitId: 'habit-1',
              businessDate: secondKey.businessDate,
              valueMilli: 4000,
              isComplete: false,
              timezoneId: 'Asia/Shanghai',
              utcOffsetMinutes: 480,
              createdAtUtc: DateTime.utc(2026, 8, 2),
              updatedAtUtc: DateTime.utc(2026, 8, 2),
              writeSource: WriteSource.app,
            ),
          ),
          historicalRecordControllerProvider.overrideWith((ref) => controller),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StatefulBuilder(
            builder: (context, setState) {
              updateHost = setState;
              return HistoricalRecordPage(keyValue: selectedKey);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_valueField(tester).controller!.text, '1');

    updateHost(() => selectedKey = secondKey);
    await tester.pumpAndSettle();

    expect(find.text('2026-08-02'), findsWidgets);
    expect(_valueField(tester).controller!.text, '4');
  });
}

TextField _valueField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(HistoricalRecordPage.valueFieldKey));

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

final _date = BusinessDate(2026, 8, 1);
final _key = HistoricalRecordKey(habitId: 'habit-1', businessDate: _date);

Widget _pageApp({
  Object? habit = const _DefaultHabitMarker(),
  HabitRecord? record,
  _CommandsFake? commands,
  bool habitLoading = false,
  bool recordFailure = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final controller = HistoricalRecordController(
    commands: commands ?? _CommandsFake(),
    deviceTimeContextSource: const _TimeSource(),
    refresh: (_) {},
  );
  return ProviderScope(
    overrides: [
      habitByIdProvider('habit-1').overrideWith(
        (ref) => habitLoading
            ? Completer<Habit?>().future
            : Future.value(
                habit is _DefaultHabitMarker ? _habit() : habit as Habit?,
              ),
      ),
      historicalRecordProvider(_key).overrideWith(
        (ref) => recordFailure
            ? Future<HabitRecord?>.error(StateError('private storage detail'))
            : Future.value(record),
      ),
      historicalRecordControllerProvider.overrideWith((ref) => controller),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: HistoricalRecordPage(keyValue: _key),
    ),
  );
}

Widget _routerApp({
  required GoRouter router,
  required HistoricalRecordKey key,
  required HabitRecord? record,
}) {
  final controller = HistoricalRecordController(
    commands: _CommandsFake(),
    deviceTimeContextSource: const _TimeSource(),
    refresh: (_) {},
  );
  return ProviderScope(
    overrides: [
      habitByIdProvider('habit-1').overrideWith((ref) async => _habit()),
      historicalRecordProvider(key).overrideWith((ref) async => record),
      historicalRecordControllerProvider.overrideWith((ref) => controller),
    ],
    child: MaterialApp.router(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

Habit _habit({HabitStatus status = HabitStatus.active}) {
  final now = DateTime.utc(2026, 8, 1);
  return Habit(
    id: 'habit-1',
    name: '阅读',
    recordType: RecordType.count,
    unit: '页',
    targetValueMilli: 10000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: status,
    startsOn: BusinessDate(2026, 1, 1),
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

HabitRecord _record(int valueMilli) {
  final now = DateTime.utc(2026, 8, 1);
  return HabitRecord(
    habitId: 'habit-1',
    businessDate: _date,
    valueMilli: valueMilli,
    isComplete: false,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: now,
    updatedAtUtc: now,
    writeSource: WriteSource.app,
  );
}

final class _CommandsFake implements HistoricalRecordCommands {
  _CommandsFake({this.onRecord});

  final Future<RecordWriteResult?> Function(HistoricalRecordRequest request)?
  onRecord;
  final List<HistoricalRecordRequest> requests = [];

  @override
  Future<RecordProjectionCommit> record(HistoricalRecordRequest request) async {
    requests.add(request);
    final result = await (onRecord?.call(request) ?? Future.value(null));
    return RecordProjectionCommit(
      habitId: request.habitId,
      businessDate: request.businessDate,
      scheduleKind: ScheduleKind.weekdays,
      writeResult: result,
    );
  }
}

final class _TimeSource implements DeviceTimeContextSource {
  const _TimeSource();

  @override
  Future<DeviceTimeContext> current() async => const DeviceTimeContext(
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
  );
}

final class _DefaultHabitMarker {
  const _DefaultHabitMarker();
}
