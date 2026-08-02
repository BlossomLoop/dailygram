import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/presentation/habit_detail_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('shows the complete habit and schedule summary', (tester) async {
    await tester.pumpWidget(_detailApp(habit: _habit(HabitStatus.active)));
    await tester.pumpAndSettle();

    for (final text in ['力量训练', '计次型', '2 次', '固定星期', '2026-08-01', '进行中']) {
      expect(find.textContaining(text), findsWidgets);
    }
    expect(find.text('目标'), findsOneWidget);
    expect(find.text('单位'), findsOneWidget);
  });

  testWidgets('history action opens a date picker bounded by the habit', (
    tester,
  ) async {
    await tester.pumpWidget(_detailApp(habit: _habit(HabitStatus.archived)));
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '编辑历史记录');
    await tester.pumpAndSettle();

    expect(find.byType(CalendarDatePicker), findsOneWidget);
    expect(find.text('2026年8月'), findsOneWidget);
  });

  testWidgets('missing habit exposes a safe return action', (tester) async {
    await tester.pumpWidget(_detailApp(habit: null));
    await tester.pumpAndSettle();

    expect(find.text('没有找到这个习惯'), findsOneWidget);
    expect(find.text('返回全部习惯'), findsOneWidget);
  });

  for (final operation in [
    (status: HabitStatus.active, label: '暂停习惯', field: 'pause'),
    (status: HabitStatus.paused, label: '恢复习惯', field: 'resume'),
    (status: HabitStatus.active, label: '归档习惯', field: 'archive'),
    (status: HabitStatus.archived, label: '恢复习惯', field: 'restore'),
  ]) {
    testWidgets('${operation.label} asks once and writes once', (tester) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(
        _detailApp(habit: _habit(operation.status), commands: commands),
      );
      await tester.pumpAndSettle();

      await _scrollAndTap(tester, operation.label);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(_dialogButton('确定'));
      await tester.pumpAndSettle();

      expect(
        commands.calls.where((call) => call == operation.field),
        hasLength(1),
      );
    });
  }

  testWidgets('permanent delete cancellation performs zero writes', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _detailApp(habit: _habit(HabitStatus.archived), commands: commands),
    );
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '永久删除');
    await tester.pumpAndSettle();
    expect(find.textContaining('历史记录也会被删除'), findsOneWidget);
    await tester.tap(_dialogButton('取消'));
    await tester.pumpAndSettle();

    expect(commands.calls, isNot(contains('delete')));
  });

  testWidgets(
    'permanent delete confirms once, prevents duplicates, and returns',
    (tester) async {
      final pending = Completer<void>();
      final commands = _CommandsFake(deleteCompleter: pending);
      final router = createAppRouter(initialLocation: '/habits/habit-1');
      addTearDown(router.dispose);
      await tester.pumpWidget(
        _routerApp(
          router: router,
          habit: _habit(HabitStatus.archived),
          commands: commands,
        ),
      );
      await tester.pumpAndSettle();

      await _scrollAndTap(tester, '永久删除');
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('永久删除'));
      await tester.pump();
      expect(commands.calls.where((call) => call == 'delete'), hasLength(1));

      pending.complete();
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/habits');
    },
  );

  testWidgets('delete pops to pushed list and preserves the today stack', (
    tester,
  ) async {
    final commands = _CommandsFake();
    final habit = _habit(HabitStatus.archived);
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _routerApp(router: router, habit: habit, commands: commands),
    );
    await tester.pumpAndSettle();
    router.push('/habits');
    await tester.pumpAndSettle();
    router.push('/habits/habit-1');
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '永久删除');
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('永久删除'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/habits');
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/today');
  });

  testWidgets('detail renders safely at TextScaler 2', (tester) async {
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(HabitStatus.active),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('习惯详情'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed operation shows safe text and can be retried', (
    tester,
  ) async {
    final commands = _CommandsFake(
      actionFailure: const UnexpectedFailure(
        code: 'private_database_error',
        userMessage: 'sensitive database details',
      ),
    );
    await tester.pumpWidget(
      _detailApp(habit: _habit(HabitStatus.active), commands: commands),
    );
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '暂停习惯');
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('确定'));
    await tester.pumpAndSettle();
    expect(find.text('操作未完成，请重试'), findsOneWidget);
    expect(find.textContaining('sensitive'), findsNothing);

    commands.actionFailure = null;
    await _scrollAndTap(tester, '暂停习惯');
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('确定'));
    await tester.pumpAndSettle();
    expect(commands.calls.where((call) => call == 'pause'), hasLength(2));
  });

  testWidgets(
    'failed permanent delete remains retryable and returns on success',
    (tester) async {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final commands = _CommandsFake(
        actionFailure: const UnexpectedFailure(
          code: 'private_delete_error',
          userMessage: 'sensitive delete details',
        ),
      );
      final habit = _habit(HabitStatus.archived);
      final router = createAppRouter(initialLocation: '/habits/habit-1');
      addTearDown(router.dispose);
      await tester.pumpWidget(
        _routerApp(router: router, habit: habit, commands: commands),
      );
      await tester.pumpAndSettle();

      await _scrollAndTap(tester, '永久删除');
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('永久删除'));
      await tester.pumpAndSettle();
      expect(find.text('操作未完成，请重试'), findsOneWidget);
      expect(find.textContaining('sensitive'), findsNothing);
      expect(router.routeInformationProvider.value.uri.path, '/habits/habit-1');

      commands.actionFailure = null;
      await _scrollAndTap(tester, '永久删除');
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('永久删除'));
      await tester.pumpAndSettle();
      expect(commands.calls.where((call) => call == 'delete'), hasLength(2));
      expect(router.routeInformationProvider.value.uri.path, '/habits');
    },
  );

  testWidgets('global pending write makes delete busy and keeps detail route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pending = Completer<void>();
    final commands = _CommandsFake(pauseCompleter: pending);
    final controller = HabitManagementController(commands, (_) {});
    final outsideWrite = controller.pause('outside');
    final habit = _habit(HabitStatus.archived);
    final router = createAppRouter(initialLocation: '/habits/habit-1');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _routerApp(
        router: router,
        habit: habit,
        commands: commands,
        controller: controller,
      ),
    );
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '永久删除');
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('永久删除'));
    await tester.pumpAndSettle();

    expect(commands.calls.where((call) => call == 'delete'), isEmpty);
    expect(router.routeInformationProvider.value.uri.path, '/habits/habit-1');
    expect(find.text('已有操作正在处理中，请稍后再试'), findsOneWidget);

    pending.complete();
    await outsideWrite;
  });

  testWidgets('successful pause refreshes the detail to paused status', (
    tester,
  ) async {
    var currentHabit = _habit(HabitStatus.active);
    final commands = _CommandsFake(
      onPause: () {
        currentHabit = currentHabit.copyWith(status: HabitStatus.paused);
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          habitByIdProvider(
            'habit-1',
          ).overrideWith((ref) async => currentHabit),
          habitScheduleForEditProvider(
            'habit-1',
          ).overrideWith((ref) async => _schedule()),
          habitManagementCommandsProvider.overrideWithValue(commands),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HabitDetailPage(habitId: 'habit-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _scrollAndTap(tester, '暂停习惯');
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('确定'));
    await tester.pumpAndSettle();

    expect(find.text('已暂停'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('恢复习惯'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('恢复习惯'), findsOneWidget);
  });

  testWidgets('duration target is displayed in minutes', (tester) async {
    final habit = _habit(
      HabitStatus.active,
      recordType: RecordType.duration,
      unit: '分钟',
      targetValueMilli: 1800000,
    );
    await tester.pumpWidget(
      _detailApp(habit: habit, schedule: _schedule(targetValueMilli: 1800000)),
    );
    await tester.pumpAndSettle();

    expect(find.text('30 分钟'), findsOneWidget);
    expect(find.text('1800 分钟'), findsNothing);
  });

  testWidgets('weekly quota summary uses the complete localized message', (
    tester,
  ) async {
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(HabitStatus.active),
        schedule: _schedule(
          kind: ScheduleKind.weeklyQuota,
          weekdaysMask: 0,
          weeklyTargetDays: 3,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('每周完成 3 天'), findsOneWidget);
    expect(find.text('每周目标 · 3 天'), findsNothing);
  });

  testWidgets('fixed weekdays summary localizes the selected weekdays', (
    tester,
  ) async {
    await tester.pumpWidget(
      _detailApp(
        habit: _habit(HabitStatus.active),
        schedule: _schedule(weekdaysMask: 0x05, weeklyTargetDays: 2),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('固定星期：周一、周三'), findsOneWidget);
  });
}

Future<void> _scrollAndTap(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text(label));
}

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Widget _detailApp({
  required Habit? habit,
  _CommandsFake? commands,
  HabitScheduleVersion? schedule,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    overrides: _overrides(habit: habit, commands: commands, schedule: schedule),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: const HabitDetailPage(habitId: 'habit-1'),
    ),
  );
}

Widget _routerApp({
  required GoRouter router,
  required Habit habit,
  required _CommandsFake commands,
  HabitManagementController? controller,
}) {
  return ProviderScope(
    overrides: [
      todayItemsProvider.overrideWith((ref) async => const []),
      ..._overrides(habit: habit, commands: commands, controller: controller),
      appPreferencesProvider.overrideWith(
        (ref) => Stream.value(AppPreferences.defaults()),
      ),
      allHabitsProvider.overrideWith((ref) async => [habit]),
    ],
    child: MaterialApp.router(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

List<Override> _overrides({
  required Habit? habit,
  _CommandsFake? commands,
  HabitScheduleVersion? schedule,
  HabitManagementController? controller,
}) {
  return [
    currentBusinessDateProvider.overrideWith(
      (ref) async => BusinessDate.parse('2026-08-01'),
    ),
    habitByIdProvider('habit-1').overrideWith((ref) async => habit),
    habitScheduleForEditProvider('habit-1').overrideWith(
      (ref) async => habit == null ? null : schedule ?? _schedule(),
    ),
    habitManagementCommandsProvider.overrideWithValue(
      commands ?? _CommandsFake(),
    ),
    if (controller != null)
      habitManagementControllerProvider.overrideWith((ref) => controller),
  ];
}

Habit _habit(
  HabitStatus status, {
  RecordType recordType = RecordType.count,
  String unit = '次',
  int targetValueMilli = 2000,
}) {
  final timestamp = DateTime.utc(2026, 8, 1);
  return Habit(
    id: 'habit-1',
    name: '力量训练',
    recordType: recordType,
    unit: unit,
    targetValueMilli: targetValueMilli,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: status,
    startsOn: BusinessDate.parse('2026-08-01'),
    createdAtUtc: timestamp,
    updatedAtUtc: timestamp,
  );
}

HabitScheduleVersion _schedule({
  int targetValueMilli = 2000,
  ScheduleKind kind = ScheduleKind.weekdays,
  int weekdaysMask = 0x1f,
  int weeklyTargetDays = 5,
}) => HabitScheduleVersion(
  id: 'schedule-1',
  habitId: 'habit-1',
  kind: kind,
  weekdaysMask: weekdaysMask,
  weeklyTargetDays: weeklyTargetDays,
  dailyTargetValueMilli: targetValueMilli,
  effectiveFrom: BusinessDate.parse(
    kind == ScheduleKind.weeklyQuota ? '2026-08-03' : '2026-08-01',
  ),
  createdAtUtc: DateTime.utc(2026, 8, 1),
);

final class _CommandsFake implements HabitManagementCommands {
  @override
  Future<void> edit(EditHabitRequest request) async {}

  _CommandsFake({
    this.deleteCompleter,
    this.pauseCompleter,
    this.onPause,
    this.actionFailure,
  });

  final Completer<void>? deleteCompleter;
  final Completer<void>? pauseCompleter;
  final VoidCallback? onPause;
  AppFailure? actionFailure;
  final List<String> calls = [];

  @override
  Future<void> pause(PauseHabitRequest request) async {
    await _record('pause');
    onPause?.call();
    await (pauseCompleter?.future ?? Future<void>.value());
  }

  @override
  Future<void> resume(ResumeHabitRequest request) => _record('resume');
  @override
  Future<void> archive(ArchiveHabitRequest request) => _record('archive');
  @override
  Future<void> restore(RestoreHabitRequest request) => _record('restore');
  @override
  Future<void> delete(DeleteHabitRequest request) async {
    calls.add('delete');
    if (actionFailure case final failure?) throw failure;
    await (deleteCompleter?.future ?? Future<void>.value());
  }

  Future<void> _record(String operation) async {
    calls.add(operation);
    if (actionFailure case final failure?) throw failure;
  }

  @override
  Future<void> create(CreateHabitRequest request) async {}
  @override
  Future<void> reorder(ReorderHabitsRequest request) async {}
}
