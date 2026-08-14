import 'dart:async';

import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/presentation/habits_page.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/today/presentation/today_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('groups habits, hides empty groups, and sorts stably', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        habits: [
          _habit('active-b', '慢跑', status: HabitStatus.active, order: 1),
          _habit('paused', '冥想', status: HabitStatus.paused),
          _habit('active-a', '拉伸', status: HabitStatus.active, order: 1),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('已归档'), findsNothing);
    expect(find.text('拉伸'), findsOneWidget);
    expect(find.text('慢跑'), findsOneWidget);
    expect(find.text('冥想'), findsNothing);
    final activeA = tester.getTopLeft(find.text('拉伸')).dy;
    final activeB = tester.getTopLeft(find.text('慢跑')).dy;
    expect(activeA, lessThan(activeB));

    await tester.tap(find.text('已暂停'));
    await tester.pumpAndSettle();
    expect(find.text('冥想'), findsOneWidget);
  });

  testWidgets('active reorder submits the complete stable id list once', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _app(
        commands: commands,
        habits: [
          _habit('a', '习惯 A', status: HabitStatus.active, order: 0),
          _habit('b', '习惯 B', status: HabitStatus.active, order: 1),
          _habit('c', '习惯 C', status: HabitStatus.active, order: 2),
        ],
      ),
    );
    await tester.pumpAndSettle();

    _reorderActive(tester, 0, 1);
    await tester.pumpAndSettle();

    expect(commands.reorders, hasLength(1));
    expect(commands.reorders.single.status, HabitStatus.active);
    expect(commands.reorders.single.orderedHabitIds, ['b', 'a', 'c']);
  });

  testWidgets(
    'failed reorder restores source order and shows safe retry text',
    (tester) async {
      final commands = _CommandsFake(
        reorderFailure: const UnexpectedFailure(
          code: 'db_details_must_not_leak',
          userMessage: 'sensitive details',
        ),
      );
      await tester.pumpWidget(
        _app(
          commands: commands,
          habits: [
            _habit('a', '习惯 A', status: HabitStatus.active, order: 0),
            _habit('b', '习惯 B', status: HabitStatus.active, order: 1),
          ],
        ),
      );
      await tester.pumpAndSettle();

      _reorderActive(tester, 0, 1);
      await tester.pumpAndSettle();

      expect(find.text('操作未完成，请重试'), findsOneWidget);
      expect(find.textContaining('sensitive'), findsNothing);
      expect(
        tester.getTopLeft(find.text('习惯 A')).dy,
        lessThan(tester.getTopLeft(find.text('习惯 B')).dy),
      );
    },
  );

  testWidgets('pending reorder prevents a duplicate write without sleeps', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake(reorderCompleter: pending);
    await tester.pumpWidget(
      _app(
        commands: commands,
        habits: [
          _habit('a', '习惯 A', status: HabitStatus.active, order: 0),
          _habit('b', '习惯 B', status: HabitStatus.active, order: 1),
        ],
      ),
    );
    await tester.pumpAndSettle();

    _reorderActive(tester, 0, 1);
    await tester.pump(const Duration(seconds: 1));
    _reorderActive(tester, 1, 0);
    await tester.pump();
    expect(commands.reorders, hasLength(1));

    pending.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('global pending write makes reorder busy and restores the list', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake(pauseCompleter: pending);
    final controller = HabitManagementController(commands, (_) {});
    final outsideWrite = controller.pause('outside');
    await tester.pumpWidget(
      _app(
        commands: commands,
        controller: controller,
        habits: [
          _habit('a', '习惯 A', status: HabitStatus.active, order: 0),
          _habit('b', '习惯 B', status: HabitStatus.active, order: 1),
        ],
      ),
    );
    await tester.pumpAndSettle();

    _reorderActive(tester, 0, 1);
    await tester.pumpAndSettle();

    expect(commands.reorders, isEmpty);
    expect(find.text('已有操作正在处理中，请稍后再试'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('习惯 A')).dy,
      lessThan(tester.getTopLeft(find.text('习惯 B')).dy),
    );

    pending.complete();
    await outsideWrite;
  });

  testWidgets('renders at TextScaler 2 without exceptions', (tester) async {
    await tester.pumpWidget(
      _app(
        habits: [_habit('a', '阅读', status: HabitStatus.active)],
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('全部习惯'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('list does not expose the stale target stored on Habit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        habits: [
          _habit(
            'stale-target',
            '阅读',
            status: HabitStatus.active,
            targetValueMilli: 999000,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('阅读'), findsOneWidget);
    expect(find.text('999 次'), findsNothing);
  });

  testWidgets('today entries reach create, list, and detail routes', (
    tester,
  ) async {
    final habit = _habit('a', '阅读', status: HabitStatus.active);
    final router = createAppRouter(initialLocation: '/today');
    addTearDown(router.dispose);
    await tester.pumpWidget(_routerApp(router, habit));
    await tester.pumpAndSettle();

    expect(find.text('全部习惯'), findsOneWidget);
    expect(find.text('从第一个习惯开始'), findsOneWidget);
    expect(find.text('功能将在后续里程碑中实现'), findsNothing);
    expect(find.byTooltip('创建习惯'), findsOneWidget);
    tester
        .widget<IconButton>(find.byKey(TodayPage.createHabitButtonKey))
        .onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('创建习惯'), findsOneWidget);
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('从第一个习惯开始'), findsOneWidget);

    tester
        .widget<OutlinedButton>(find.byKey(TodayPage.habitsButtonKey))
        .onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('阅读'), findsOneWidget);
    expect(router.canPop(), isTrue);

    await tester.tap(find.text('阅读'));
    await tester.pumpAndSettle();
    expect(find.text('习惯详情'), findsOneWidget);
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('阅读'), findsOneWidget);

    await tester.tap(find.text('阅读'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('编辑习惯'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('编辑习惯'));
    await tester.pumpAndSettle();
    expect(find.text('编辑习惯'), findsOneWidget);
    expect(router.canPop(), isTrue);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('习惯详情'), findsOneWidget);
  });
}

void _reorderActive(WidgetTester tester, int oldIndex, int newIndex) {
  tester
      .widget<ReorderableListView>(find.byType(ReorderableListView))
      .onReorderItem!(oldIndex, newIndex);
}

Widget _routerApp(GoRouter router, Habit habit) {
  return ProviderScope(
    overrides: [
      todayItemsProvider.overrideWith((ref) async => const []),
      todayAnniversaryProjectionProvider.overrideWith((ref) async => const []),
      allHabitsProvider.overrideWith((ref) async => [habit]),
      habitByIdProvider(habit.id).overrideWith((ref) async => habit),
      habitScheduleForEditProvider(habit.id).overrideWith(
        (ref) async => HabitScheduleVersion(
          id: 'schedule-a',
          habitId: habit.id,
          kind: ScheduleKind.weekdays,
          weekdaysMask: 0x7f,
          weeklyTargetDays: 7,
          dailyTargetValueMilli: 1000,
          effectiveFrom: habit.startsOn,
          createdAtUtc: habit.createdAtUtc,
        ),
      ),
      currentBusinessDateProvider.overrideWith((ref) async => habit.startsOn),
      newHabitReminderDraftProvider.overrideWith(
        (ref) async => ReminderFormDraft.defaults(
          followUpDefault: FollowUpDefault.defaults,
        ),
      ),
      habitReminderConfigProvider(habit.id).overrideWith(
        (ref) async => ReminderFormDraft.defaults(
          followUpDefault: FollowUpDefault.defaults,
        ).toConfig(habitId: habit.id),
      ),
      habitManagementCommandsProvider.overrideWithValue(_CommandsFake()),
    ],
    child: MaterialApp.router(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

Widget _app({
  required List<Habit> habits,
  _CommandsFake? commands,
  HabitManagementController? controller,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    overrides: [
      allHabitsProvider.overrideWith((ref) async => habits),
      habitManagementCommandsProvider.overrideWithValue(
        commands ?? _CommandsFake(),
      ),
      if (controller != null)
        habitManagementControllerProvider.overrideWith((ref) => controller),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: const HabitsPage(),
    ),
  );
}

Habit _habit(
  String id,
  String name, {
  required HabitStatus status,
  int order = 0,
  RecordType recordType = RecordType.count,
  String unit = '次',
  int targetValueMilli = 1000,
}) {
  final timestamp = DateTime.utc(2026, 8, 1);
  return Habit(
    id: id,
    name: name,
    recordType: recordType,
    unit: unit,
    targetValueMilli: targetValueMilli,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: order,
    status: status,
    startsOn: BusinessDate.parse('2026-08-01'),
    createdAtUtc: timestamp,
    updatedAtUtc: timestamp,
  );
}

final class _CommandsFake implements HabitManagementCommands {
  @override
  Future<HabitReminderWriteMetadata> edit(EditHabitRequest request) async =>
      const HabitReminderWriteMetadata(
        shouldRequestNotificationPermission: false,
        generation: 0,
      );

  _CommandsFake({
    this.reorderFailure,
    this.reorderCompleter,
    this.pauseCompleter,
  });

  final AppFailure? reorderFailure;
  final Completer<void>? reorderCompleter;
  final Completer<void>? pauseCompleter;
  final List<ReorderHabitsRequest> reorders = [];

  @override
  Future<void> reorder(ReorderHabitsRequest request) async {
    reorders.add(request);
    if (reorderFailure case final failure?) throw failure;
    await (reorderCompleter?.future ?? Future<void>.value());
  }

  @override
  Future<LifecycleProjectionCommit> archive(
    ArchiveHabitRequest request,
  ) async => LifecycleProjectionCommit(
    habitId: request.habitId,
    from: BusinessDate(2026, 8, 1),
    didMutate: true,
  );
  @override
  Future<HabitReminderWriteMetadata> create(CreateHabitRequest request) async =>
      const HabitReminderWriteMetadata(
        shouldRequestNotificationPermission: false,
        generation: 0,
      );
  @override
  Future<void> delete(DeleteHabitRequest request) async {}
  @override
  Future<PauseProjectionCommit> pause(PauseHabitRequest request) async {
    await (pauseCompleter?.future ?? Future<void>.value());
    return PauseProjectionCommit(
      habitId: request.habitId,
      startsOn: BusinessDate(2026, 8, 1),
      previousEndsOn: null,
      currentEndsOn: null,
    );
  }

  @override
  Future<LifecycleProjectionCommit> restore(
    RestoreHabitRequest request,
  ) async => LifecycleProjectionCommit(
    habitId: request.habitId,
    from: BusinessDate(2026, 8, 1),
    didMutate: true,
  );
  @override
  Future<PauseProjectionCommit> resume(ResumeHabitRequest request) async =>
      PauseProjectionCommit(
        habitId: request.habitId,
        startsOn: BusinessDate(2026, 8, 1),
        previousEndsOn: null,
        currentEndsOn: BusinessDate(2026, 8, 2),
      );
}
