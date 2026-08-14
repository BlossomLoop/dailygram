import 'dart:async';

import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/reminder_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_schedule_preview.dart';
import 'package:dailygram/features/habits/application/habit_management_controller.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:dailygram/features/habits/presentation/habit_form_page.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('schedule transition preview keeps weekly boundaries closed', () {
    final friday = BusinessDate.parse('2026-08-07');
    final monday = BusinessDate.parse('2026-08-03');
    final saturday = BusinessDate.parse('2026-08-08');
    final nextMonday = BusinessDate.parse('2026-08-10');

    for (final transition in [
      (
        from: ScheduleKind.weekdays,
        to: ScheduleKind.weekdays,
        expected: saturday,
      ),
      (
        from: ScheduleKind.weekdays,
        to: ScheduleKind.weeklyQuota,
        expected: nextMonday,
      ),
      (
        from: ScheduleKind.weeklyQuota,
        to: ScheduleKind.weekdays,
        expected: nextMonday,
      ),
      (
        from: ScheduleKind.weeklyQuota,
        to: ScheduleKind.weeklyQuota,
        expected: nextMonday,
      ),
    ]) {
      expect(
        previewScheduleEffectiveDate(
          today: friday,
          habitStartsOn: monday,
          from: transition.from,
          to: transition.to,
          hasCurrentWeekRecord: false,
          currentScheduleEffectiveFrom:
              transition.from == ScheduleKind.weeklyQuota ? monday : null,
        ),
        transition.expected,
        reason:
            '${transition.from.databaseCode} -> '
            '${transition.to.databaseCode}',
      );
    }
  });

  test('weekly quota preview matches Monday record boundary rules', () {
    final monday = BusinessDate.parse('2026-08-03');
    final tuesday = monday.addDays(1);
    final currentSchedule = _schedule('habit-1').copyWith(
      kind: ScheduleKind.weeklyQuota,
      weekdaysMask: 0,
      weeklyTargetDays: 3,
    );

    expect(
      previewWeeklyQuotaEffectiveDate(
        today: monday,
        habitStartsOn: monday.addDays(-7),
        currentSchedule: currentSchedule,
        hasCurrentWeekRecord: false,
      ),
      monday,
    );
    expect(
      previewWeeklyQuotaEffectiveDate(
        today: monday,
        habitStartsOn: monday.addDays(-7),
        currentSchedule: currentSchedule,
        hasCurrentWeekRecord: true,
      ),
      monday.addDays(7),
    );
    expect(
      previewWeeklyQuotaEffectiveDate(
        today: tuesday,
        habitStartsOn: monday.addDays(-7),
        currentSchedule: currentSchedule,
        hasCurrentWeekRecord: false,
      ),
      monday.addDays(7),
    );
  });

  test('future habit previews never precede their replaceable boundary', () {
    final today = BusinessDate.parse('2026-08-03');
    final startsOn = BusinessDate.parse('2026-09-16');
    final quotaBoundary = BusinessDate.parse('2026-09-14');
    final quota = HabitScheduleVersion(
      id: 'quota-1',
      habitId: 'habit-1',
      kind: ScheduleKind.weeklyQuota,
      weekdaysMask: 0,
      weeklyTargetDays: 3,
      dailyTargetValueMilli: 1000,
      effectiveFrom: quotaBoundary,
      createdAtUtc: DateTime.parse('2026-08-01T00:00:00Z'),
    );

    expect(
      previewWeekdaysEffectiveDate(today: today, habitStartsOn: startsOn),
      startsOn,
    );
    expect(
      previewWeeklyQuotaEffectiveDate(
        today: today,
        habitStartsOn: startsOn,
        currentSchedule: quota,
        hasCurrentWeekRecord: false,
      ),
      quotaBoundary,
    );
    expect(
      previewWeeklyQuotaEffectiveDate(
        today: today,
        habitStartsOn: startsOn,
        currentSchedule: _schedule('habit-1'),
        hasCurrentWeekRecord: false,
      ),
      BusinessDate.parse('2026-09-21'),
    );
  });

  test(
    'edit schedule loader resolves a future habit at its start date',
    () async {
      final habit = _habit().copyWith(
        startsOn: BusinessDate.parse('2026-08-10'),
      );
      final repository = _ScheduleRepositoryFake(_schedule(habit.id));
      final container = ProviderContainer.test(
        overrides: [
          currentBusinessDateProvider.overrideWith(
            (ref) async => BusinessDate.parse('2026-08-02'),
          ),
          habitByIdProvider(habit.id).overrideWith((ref) async => habit),
          scheduleRepositoryProvider.overrideWithValue(repository),
        ],
      );

      expect(
        await container.read(habitScheduleForEditProvider(habit.id).future),
        repository.schedule,
      );
      expect(repository.resolvedOn, habit.startsOn);
    },
  );

  testWidgets('router exposes create and edit habit locations', (tester) async {
    final router = createAppRouter(initialLocation: '/habits/new');
    addTearDown(router.dispose);

    await tester.pumpWidget(_app(router: router, habit: _habit()));
    await tester.pumpAndSettle();

    expect(find.text('创建习惯'), findsOneWidget);
    router.go('/habits/habit-1/edit');
    await tester.pump();
    await tester.pump();
    expect(find.text('编辑习惯'), findsOneWidget);
  });

  testWidgets('create form switches all record types and schedule kinds', (
    tester,
  ) async {
    await tester.pumpWidget(_form());
    await tester.pumpAndSettle();

    for (final label in ['完成型', '计次型', '数值型', '时长型']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('时长型'));
    await tester.pump();
    expect(find.widgetWithText(TextFormField, '分钟'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('每周目标'));
    await tester.pump();
    expect(find.text('每周完成天数'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('提醒'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('提醒'), findsOneWidget);
  });

  testWidgets('create only submits a reminder after first time confirmation', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '晚间阅读');
    await tester.scrollUntilVisible(
      find.text('提醒'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('提醒'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await _tapSave(tester);
    await tester.pumpAndSettle();

    final reminder = commands.created.single.reminder;
    expect(reminder, isNotNull);
    expect(reminder!.enabled, isTrue);
    expect(reminder.minuteOfDays, [20 * 60]);
  });

  testWidgets(
    'create requests notification permission after commit without blocking navigation',
    (tester) async {
      final commands = _CommandsFake();
      final settingsGateway = _ReminderSettingsGatewayFake(
        requestError: StateError('permission request unavailable'),
      );
      await tester.pumpWidget(
        _formHost(commands, settingsGateway: settingsGateway),
      );
      await tester.tap(find.byKey(const ValueKey('open-create-form')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '权限请求测试');
      await tester.scrollUntilVisible(
        find.text('提醒'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('提醒'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      await _tapSave(tester);
      await tester.pumpAndSettle();

      expect(commands.created, hasLength(1));
      expect(settingsGateway.permissionRequestCalls, 1);
      expect(find.byKey(const ValueKey('form-host')), findsOneWidget);
    },
  );

  testWidgets('create draft uses the current global follow-up default', (
    tester,
  ) async {
    final commands = _CommandsFake();
    final reminder = ReminderFormDraft.defaults(
      followUpDefault: const FollowUpDefault(
        enabled: true,
        intervalMinutes: 120,
        count: 3,
      ),
    );
    await tester.pumpWidget(_form(commands: commands, newReminder: reminder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '全局默认');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.created.single.reminder?.enabled, isFalse);
    expect(commands.created.single.reminder?.followUpCount, 3);
    expect(commands.created.single.reminder?.followUpIntervalMinutes, 120);
  });

  for (final recordTypeCase in [
    (label: '完成型', type: RecordType.boolean),
    (label: '计次型', type: RecordType.count),
    (label: '数值型', type: RecordType.number),
    (label: '时长型', type: RecordType.duration),
  ]) {
    testWidgets('create submits ${recordTypeCase.label} record type', (
      tester,
    ) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(_form(commands: commands));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '新习惯');
      await tester.tap(find.text(recordTypeCase.label));
      await tester.pump();

      await _tapSave(tester);
      await tester.pumpAndSettle();

      expect(commands.created.single.recordType, recordTypeCase.type);
    });
  }

  testWidgets('invalid input shows safe summary and focuses first field', (
    tester,
  ) async {
    await tester.pumpWidget(_form());
    await tester.pumpAndSettle();

    await _tapSave(tester);
    await tester.pump();

    expect(find.text('请检查输入内容'), findsOneWidget);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(HabitFormPage.nameFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(find.textContaining('habit.validation'), findsNothing);
  });

  for (final valueCase in [
    (label: '数值型', value: '1e307'),
    (label: '时长型', value: '1e307'),
    (label: '数值型', value: '1e309'),
    (label: '数值型', value: '1e999999999'),
    (label: '数值型', value: '0e19'),
    (label: '数值型', value: '0e999999999'),
    (label: '数值型', value: '9223372036854776'),
    (label: '时长型', value: '153722867280913'),
  ]) {
    testWidgets(
      '${valueCase.label} rejects unstoreable ${valueCase.value} safely',
      (tester) async {
        final commands = _CommandsFake();
        await tester.pumpWidget(_form(commands: commands));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '边界测试');
        await tester.tap(find.text(valueCase.label));
        await tester.pump();
        await tester.enterText(
          find.widgetWithText(TextFormField, '每日目标'),
          valueCase.value,
        );

        await _tapSave(tester);
        await tester.pumpAndSettle();

        expect(commands.createCalls, 0);
        await tester.drag(find.byType(ListView), const Offset(0, 1200));
        await tester.pump();
        expect(find.text('请检查输入内容'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('rejects an overlong numeric significand before conversion', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '边界测试');
    await tester.tap(find.text('数值型'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, '每日目标'),
      '${'0' * 10000}1',
    );

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.createCalls, 0);
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pump();
    expect(find.text('请检查输入内容'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final valueCase in <({String input, int? expectedMilli})>[
    (input: '-0.0005', expectedMilli: null),
    (input: '1.25e1', expectedMilli: 12500),
    (input: '1e-3', expectedMilli: 1),
    (input: '.001', expectedMilli: 1),
    (input: '0.0004', expectedMilli: null),
    (input: '0.0005', expectedMilli: 1),
    (input: '1.2344', expectedMilli: 1234),
    (input: '1.2345', expectedMilli: 1235),
  ]) {
    testWidgets('number parser handles ${valueCase.input} as specified', (
      tester,
    ) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(_form(commands: commands));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '解析验收');
      await tester.tap(find.text('数值型'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextFormField, '每日目标'),
        valueCase.input,
      );

      await _tapSave(tester);
      await tester.pumpAndSettle();

      if (valueCase.expectedMilli case final expected?) {
        expect(commands.createCalls, 1);
        expect(commands.created.single.targetValueMilli, expected);
      } else {
        expect(commands.createCalls, 0);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final valueCase in [
    (label: '数值型', value: '9223372036854775'),
    (label: '时长型', value: '153722867280912'),
  ]) {
    testWidgets('${valueCase.label} accepts the signed int64 boundary floor', (
      tester,
    ) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(_form(commands: commands));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '边界测试');
      await tester.tap(find.text(valueCase.label));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextFormField, '每日目标'),
        valueCase.value,
      );

      await _tapSave(tester);
      await tester.pumpAndSettle();

      expect(commands.createCalls, 1);
      expect(
        commands.created.single.targetValueMilli,
        lessThanOrEqualTo(9223372036854775807),
      );
    });
  }

  testWidgets('invalid weekdays scrolls to and focuses the schedule editor', (
    tester,
  ) async {
    await tester.pumpWidget(_form());
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '阅读');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    for (final chip in find.byType(FilterChip).evaluate().toList()) {
      await tester.tap(find.byWidget(chip.widget));
      await tester.pump();
    }

    await _tapSave(tester);
    await tester.pumpAndSettle();

    final scheduleFocus = tester.widget<Focus>(
      find.byKey(HabitFormPage.scheduleEditorKey),
    );
    expect(scheduleFocus.focusNode!.hasFocus, isTrue);
  });

  testWidgets('pending save disables button and ignores duplicate taps', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake()..createResult = pending.future;
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '喝水');

    await _tapSave(tester);
    await tester.pump();
    expect(commands.createCalls, 1);
    final button = tester.widget<FilledButton>(
      find.byKey(HabitFormPage.saveButtonKey),
    );
    expect(button.onPressed, isNull);

    pending.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('global pending write makes save busy and keeps form retryable', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake()..pauseResult = pending.future;
    final controller = HabitManagementController(commands, (_) {});
    final outsideWrite = controller.pause('outside');
    await tester.pumpWidget(_form(commands: commands, controller: controller));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '喝水');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.createCalls, 0);
    expect(find.text('已有操作正在处理中，请稍后再试'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(HabitFormPage.saveButtonKey))
          .onPressed,
      isNotNull,
    );

    pending.complete();
    await outsideWrite;
  });

  testWidgets('failed save keeps input and displays safe AppFailure message', (
    tester,
  ) async {
    final commands = _CommandsFake()
      ..createError = const StorageFailure(
        code: 'write_failed',
        userMessage: '本地保存失败，请重试',
      );
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '跑步');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(find.text('跑步'), findsOneWidget);
    expect(find.text('本地保存失败，请重试'), findsOneWidget);
  });

  testWidgets('maps validation failure code to localized page copy', (
    tester,
  ) async {
    final commands = _CommandsFake()
      ..createError = const ValidationFailure(
        code: 'habit_form_invalid',
        userMessage: 'internal validation fallback',
      );
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '跑步');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(find.text('表单内容有误，请检查后重试'), findsOneWidget);
    expect(find.text('internal validation fallback'), findsNothing);
  });

  testWidgets('maps unexpected failure code without leaking its fallback', (
    tester,
  ) async {
    final commands = _CommandsFake()
      ..createError = const UnexpectedFailure(
        code: 'habit_management_unexpected',
        userMessage: 'internal unexpected fallback',
      );
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '跑步');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(find.text('操作未完成，请重试'), findsOneWidget);
    expect(find.text('internal unexpected fallback'), findsNothing);
  });

  testWidgets('create appends after the largest active sort order', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _form(
        commands: commands,
        habits: [
          _habit().copyWith(id: 'active-1', sortOrder: 4),
          _habit().copyWith(
            id: 'paused-1',
            status: HabitStatus.paused,
            sortOrder: 20,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '阅读');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.created.single.sortOrder, 5);
    expect(
      commands.created.single.initialSchedule,
      isA<WeekdaysScheduleDraft>(),
    );
  });

  testWidgets('successful create returns to the previous page', (tester) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_formHost(commands));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-create-form')));
    await tester.pumpAndSettle();
    expect(find.byKey(HabitFormPage.skipCreateButtonKey), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '散步');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('form-host')), findsOneWidget);
    expect(find.byType(HabitFormPage), findsNothing);
  });

  testWidgets('direct create route falls back to today after success', (
    tester,
  ) async {
    final commands = _CommandsFake();
    final router = createAppRouter(initialLocation: '/habits/new');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _scope(
        child: DailyGramApp(router: router),
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '散步');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.createCalls, 1);
    expect(router.routeInformationProvider.value.uri.path, '/today');
    expect(find.text('今天'), findsWidgets);
  });

  testWidgets('direct create disables skip while save is pending', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake()..createResult = pending.future;
    final router = createAppRouter(initialLocation: '/habits/new');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _scope(
        child: DailyGramApp(router: router),
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '散步');

    await _tapSave(tester);
    await tester.pump();

    expect(commands.createCalls, 1);
    expect(router.state.uri.path, '/habits/new');
    expect(
      tester
          .widget<TextButton>(find.byKey(HabitFormPage.skipCreateButtonKey))
          .onPressed,
      isNull,
    );

    pending.complete();
    await tester.pumpAndSettle();

    expect(commands.createCalls, 1);
    expect(router.state.uri.path, '/today');
  });

  testWidgets('weekly quota create submits the selected schedule', (
    tester,
  ) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(_form(commands: commands));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '运动');
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('每周目标'));
    await tester.pump();

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(
      commands.created.single.initialSchedule,
      isA<WeeklyQuotaScheduleDraft>(),
    );
  });

  testWidgets('create date can return to its fixed earliest business date', (
    tester,
  ) async {
    await tester.pumpWidget(_form());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('生效日期'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('生效日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10').last);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('2026-08-10'), findsOneWidget);

    await tester.tap(find.text('生效日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('2026-08-02'), findsOneWidget);
  });

  testWidgets('edit locks record type and shows exact effective date', (
    tester,
  ) async {
    await tester.pumpWidget(
      _form(
        habitId: 'habit-1',
        habit: _habit(),
        effectiveDate: BusinessDate.parse('2026-08-03'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('创建后不可修改'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '计次型'))
          .onSelected,
      isNull,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pump();
    expect(find.textContaining('2026-08-03'), findsOneWidget);
  });

  for (final roundTripCase in [
    (
      name: 'large number',
      recordType: RecordType.number,
      unit: '公斤',
      targetValueMilli: 9223372036854775000,
    ),
    (
      name: 'fractional number',
      recordType: RecordType.number,
      unit: '公斤',
      targetValueMilli: 1234567,
    ),
    (
      name: 'whole-second duration',
      recordType: RecordType.duration,
      unit: '分钟',
      targetValueMilli: 123457000,
    ),
  ]) {
    testWidgets('edit round-trips ${roundTripCase.name} target exactly', (
      tester,
    ) async {
      final habit = _habit().copyWith(
        recordType: roundTripCase.recordType,
        unit: roundTripCase.unit,
        targetValueMilli: roundTripCase.targetValueMilli,
      );
      final schedule = _schedule(
        habit.id,
      ).copyWith(dailyTargetValueMilli: roundTripCase.targetValueMilli);
      final commands = _CommandsFake();
      await tester.pumpWidget(
        _form(
          habitId: habit.id,
          habit: habit,
          schedule: schedule,
          commands: commands,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('周日'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(FilterChip, '周日'));
      await tester.pump();

      await _tapSave(tester);
      await tester.pumpAndSettle();

      final replacement =
          commands.edits.single.scheduleReplacement
              as ReplaceWeekdaysScheduleRequest;
      expect(replacement.dailyTargetValueMilli, roundTripCase.targetValueMilli);
    });
  }

  testWidgets('future habit fixed schedule previews and saves at startsOn', (
    tester,
  ) async {
    final startsOn = BusinessDate.parse('2026-08-10');
    final habit = _habit().copyWith(startsOn: startsOn);
    final schedule = _schedule(habit.id).copyWith(effectiveFrom: startsOn);
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _form(
        habitId: habit.id,
        habit: habit,
        schedule: schedule,
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, '每日目标'), '3');
    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pump();
    expect(find.textContaining('2026-08-10'), findsOneWidget);

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(
      (commands.edits.single.scheduleReplacement
              as ReplaceWeekdaysScheduleRequest)
          .effectiveFrom,
      startsOn,
    );
  });

  testWidgets('missing edit target shows a safe state and keeps back action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _form(habitId: 'missing', missingHabitId: 'missing'),
    );
    await tester.pumpAndSettle();

    expect(find.text('没有找到这个习惯'), findsOneWidget);
    expect(find.textContaining('exception'), findsNothing);
  });

  testWidgets('weekly edit labels the exact next Monday effective date', (
    tester,
  ) async {
    await tester.pumpWidget(
      _form(
        habitId: 'habit-1',
        habit: _habit(),
        effectiveDate: BusinessDate.parse('2026-08-03'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('每周目标'));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();

    expect(find.text('下周一（2026-08-03）生效'), findsOneWidget);
  });

  testWidgets('quota to weekdays shows and submits the next Monday', (
    tester,
  ) async {
    final habit = _habit();
    final quotaSchedule = _schedule(habit.id).copyWith(
      kind: ScheduleKind.weeklyQuota,
      weekdaysMask: 0,
      weeklyTargetDays: 3,
    );
    final commands = _CommandsFake();
    final nextMonday = BusinessDate.parse('2026-08-03');
    await tester.pumpWidget(
      _form(
        habitId: habit.id,
        habit: habit,
        schedule: quotaSchedule,
        effectiveDate: nextMonday,
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('固定星期'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.textContaining(nextMonday.toString()),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('本次周期修改将于 2026-08-03 生效'), findsOneWidget);
    await _tapSave(tester);
    await tester.pumpAndSettle();

    final replacement =
        commands.edits.single.scheduleReplacement
            as ReplaceWeekdaysScheduleRequest;
    expect(replacement.effectiveFrom, nextMonday);
  });

  testWidgets('future quota beyond next week uses the generic date hint', (
    tester,
  ) async {
    await tester.pumpWidget(
      _form(
        habitId: 'habit-1',
        habit: _habit().copyWith(startsOn: BusinessDate.parse('2026-08-12')),
        effectiveDate: BusinessDate.parse('2026-08-17'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('每周目标'));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();

    expect(find.text('本次周期修改将于 2026-08-17 生效'), findsOneWidget);
    expect(find.text('下周一（2026-08-17）生效'), findsNothing);
  });

  testWidgets('future quota to weekdays submits its initial quota boundary', (
    tester,
  ) async {
    final startsOn = BusinessDate.parse('2026-09-16');
    final boundary = BusinessDate.parse('2026-09-14');
    final habit = _habit().copyWith(startsOn: startsOn);
    final schedule = _schedule(habit.id).copyWith(
      kind: ScheduleKind.weeklyQuota,
      weekdaysMask: 0,
      weeklyTargetDays: 3,
      effectiveFrom: boundary,
    );
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _form(
        habitId: habit.id,
        habit: habit,
        schedule: schedule,
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('固定星期'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.textContaining(boundary.toString()),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('本次周期修改将于 2026-09-14 生效'), findsOneWidget);
    await _tapSave(tester);
    await tester.pumpAndSettle();

    final replacement =
        commands.edits.single.scheduleReplacement
            as ReplaceWeekdaysScheduleRequest;
    expect(replacement.effectiveFrom, boundary);
  });

  testWidgets('edit skips an unchanged schedule version', (tester) async {
    final commands = _CommandsFake();
    await tester.pumpWidget(
      _form(habitId: 'habit-1', habit: _habit(), commands: commands),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '喝温水');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.combinedEditCalls, 1);
    expect(commands.edits.single.scheduleReplacement, isNull);
  });

  testWidgets('edit loads and resubmits the habit reminder unchanged', (
    tester,
  ) async {
    final commands = _CommandsFake();
    final reminder = _reminderConfig(
      'habit-1',
      enabled: true,
      minuteOfDays: const [8 * 60, 18 * 60],
      followUpCount: 1,
      followUpIntervalMinutes: 120,
    );
    await tester.pumpWidget(
      _form(
        habitId: 'habit-1',
        habit: _habit(),
        commands: commands,
        reminder: reminder,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('08:00'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(
      commands.edits.single.reminder!.toConfig(habitId: 'habit-1'),
      reminder,
    );
  });

  testWidgets('combined edit failure is reported without false success', (
    tester,
  ) async {
    final commands = _CommandsFake()
      ..replaceError = const StorageFailure(
        code: 'schedule_write_failed',
        userMessage: '周期保存失败，请重试',
      );
    await tester.pumpWidget(
      _form(
        habitId: 'habit-1',
        habit: _habit(),
        effectiveDate: BusinessDate.parse('2026-08-03'),
        commands: commands,
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.text('每周目标'));
    await tester.pump();

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(commands.combinedEditCalls, 1);
    expect(
      commands.edits.single.scheduleReplacement,
      isA<ReplaceWeeklyQuotaScheduleRequest>(),
    );
    expect(find.text('周期保存失败，请重试'), findsOneWidget);
  });

  testWidgets(
    'AppFailure resolving weekly date prevents partial edit and restores form',
    (tester) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(
        _form(
          habitId: 'habit-1',
          habit: _habit(),
          commands: commands,
          effectiveDateError: const StorageFailure(
            code: 'schedule_read_failed',
            userMessage: '周期日期读取失败，请重试',
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '保留输入');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump();
      await tester.tap(find.text('每周目标'));
      await tester.pumpAndSettle();

      await _tapSave(tester);
      await tester.pumpAndSettle();

      expect(commands.combinedEditCalls, 0);
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(HabitFormPage.nameFieldKey),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '保留输入',
      );
      expect(find.text('周期日期读取失败，请重试'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(HabitFormPage.saveButtonKey))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unknown weekly date failure prevents partial edit and stays retryable',
    (tester) async {
      final commands = _CommandsFake();
      await tester.pumpWidget(
        _form(
          habitId: 'habit-1',
          habit: _habit(),
          commands: commands,
          effectiveDateError: StateError('/private/effective-date'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '保留输入');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump();
      await tester.tap(find.text('每周目标'));
      await tester.pumpAndSettle();

      await _tapSave(tester);
      await tester.pumpAndSettle();

      expect(commands.combinedEditCalls, 0);
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: find.byKey(HabitFormPage.nameFieldKey),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '保留输入',
      );
      expect(find.text('暂时无法读取习惯，请稍后重试'), findsOneWidget);
      expect(find.textContaining('effective-date'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(HabitFormPage.saveButtonKey))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pending edit can finish after the form is disposed', (
    tester,
  ) async {
    final pending = Completer<void>();
    final commands = _CommandsFake()..editResult = pending.future;
    await tester.pumpWidget(
      _formHost(commands, habitId: 'habit-1', habit: _habit()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-create-form')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '新名称');

    await _tapSave(tester);
    await tester.pump();
    expect(commands.combinedEditCalls, 1);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    pending.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('form-host')), findsOneWidget);
    expect(find.byType(HabitFormPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid widget step is focused and visible above the keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_form());
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '跑步');
    await tester.scrollUntilVisible(
      find.text('小组件快捷步长'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const ValueKey('habit-widget-step-anchor')),
      findsOneWidget,
    );
    final stepField = find.widgetWithText(TextFormField, '小组件快捷步长');
    await tester.enterText(stepField, '0');

    await _tapSave(tester);
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(of: stepField, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    final visibleBottom =
        tester.view.physicalSize.height / tester.view.devicePixelRatio -
        tester.view.viewInsets.bottom;
    expect(tester.getRect(stepField).bottom, lessThanOrEqualTo(visibleBottom));
  });

  testWidgets('save remains reachable with text scale 2 and keyboard inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 420);
    addTearDown(tester.view.reset);

    final commands = _CommandsFake();
    await tester.pumpWidget(
      _form(commands: commands, textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(HabitFormPage.nameFieldKey), '跑步');
    expect(find.byKey(HabitFormPage.saveButtonKey), findsOneWidget);
    final visibleBottom =
        tester.view.physicalSize.height / tester.view.devicePixelRatio -
        tester.view.viewInsets.bottom;
    expect(
      tester.getRect(find.byKey(HabitFormPage.saveButtonKey)).bottom,
      lessThanOrEqualTo(visibleBottom),
    );
    await _tapSave(tester);
    await tester.pumpAndSettle();
    expect(commands.createCalls, 1);
  });
}

Future<void> _tapSave(WidgetTester tester) async {
  await tester.tap(find.byKey(HabitFormPage.saveButtonKey));
}

Widget _app({required dynamic router, Habit? habit}) => _scope(
  child: DailyGramApp(router: router),
  habit: habit,
);

Widget _form({
  String? habitId,
  Habit? habit,
  HabitScheduleVersion? schedule,
  BusinessDate? effectiveDate,
  Object? effectiveDateError,
  _CommandsFake? commands,
  HabitManagementController? controller,
  List<Habit> habits = const [],
  String? missingHabitId,
  ReminderConfig? reminder,
  ReminderFormDraft? newReminder,
  ReminderSettingsGateway? settingsGateway,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return _scope(
    habit: habit,
    schedule: schedule,
    effectiveDate: effectiveDate,
    effectiveDateError: effectiveDateError,
    commands: commands,
    controller: controller,
    habits: habits,
    missingHabitId: missingHabitId,
    reminder: reminder,
    newReminder: newReminder,
    settingsGateway: settingsGateway,
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: HabitFormPage(habitId: habitId),
        ),
      ),
    ),
  );
}

Widget _formHost(
  _CommandsFake commands, {
  String? habitId,
  Habit? habit,
  ReminderSettingsGateway? settingsGateway,
}) {
  return _scope(
    commands: commands,
    habit: habit,
    settingsGateway: settingsGateway,
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          key: const ValueKey('form-host'),
          body: TextButton(
            key: const ValueKey('open-create-form'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HabitFormPage(habitId: habitId),
              ),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    ),
  );
}

Widget _scope({
  required Widget child,
  Habit? habit,
  HabitScheduleVersion? schedule,
  BusinessDate? effectiveDate,
  Object? effectiveDateError,
  _CommandsFake? commands,
  HabitManagementController? controller,
  List<Habit> habits = const [],
  String? missingHabitId,
  ReminderConfig? reminder,
  ReminderFormDraft? newReminder,
  ReminderSettingsGateway? settingsGateway,
}) {
  final overrides = [
    todayItemsProvider.overrideWith((ref) async => const []),
    todayAnniversaryProjectionProvider.overrideWith((ref) async => const []),
    appSettingsRepositoryProvider.overrideWithValue(
      const _SettingsRepositoryFake(),
    ),
    currentBusinessDateProvider.overrideWith(
      (ref) async => BusinessDate.parse('2026-08-02'),
    ),
    if (newReminder != null)
      newHabitReminderDraftProvider.overrideWith((ref) async => newReminder),
    allHabitsProvider.overrideWith((ref) async => habits),
    if (habit != null)
      habitByIdProvider(habit.id).overrideWith((ref) async => habit),
    if (habit != null)
      habitScheduleForEditProvider(
        habit.id,
      ).overrideWith((ref) async => schedule ?? _schedule(habit.id)),
    if (habit != null)
      habitReminderConfigProvider(
        habit.id,
      ).overrideWith((ref) async => reminder ?? _reminderConfig(habit.id)),
    if (missingHabitId != null)
      habitByIdProvider(missingHabitId).overrideWith((ref) async => null),
    if (missingHabitId != null)
      habitScheduleForEditProvider(
        missingHabitId,
      ).overrideWith((ref) async => null),
    if (missingHabitId != null)
      habitReminderConfigProvider(
        missingHabitId,
      ).overrideWith((ref) async => _reminderConfig(missingHabitId)),
    habitManagementCommandsProvider.overrideWithValue(
      commands ?? _CommandsFake(),
    ),
    if (controller != null)
      habitManagementControllerProvider.overrideWith((ref) => controller),
    reminderGenerationEnqueueProvider.overrideWithValue((_) async {}),
    if (settingsGateway != null)
      reminderSettingsGatewayProvider.overrideWithValue(settingsGateway),
    if (effectiveDate != null)
      habitScheduleEffectiveDateProvider(
        habit!.id,
      ).overrideWith((ref) async => effectiveDate),
    if (effectiveDateError != null)
      habitScheduleEffectiveDateProvider(
        habit!.id,
      ).overrideWith((ref) async => throw effectiveDateError),
  ];
  return ProviderScope(overrides: overrides, child: child);
}

Habit _habit() => Habit(
  id: 'habit-1',
  name: '喝水',
  recordType: RecordType.count,
  unit: '次',
  targetValueMilli: 2000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: HabitStatus.active,
  startsOn: BusinessDate.parse('2026-08-01'),
  createdAtUtc: DateTime.parse('2026-08-01T00:00:00Z'),
  updatedAtUtc: DateTime.parse('2026-08-01T00:00:00Z'),
);

HabitScheduleVersion _schedule(String habitId) => HabitScheduleVersion(
  id: 'schedule-1',
  habitId: habitId,
  kind: ScheduleKind.weekdays,
  weekdaysMask: 0x7f,
  weeklyTargetDays: 7,
  dailyTargetValueMilli: 2000,
  effectiveFrom: BusinessDate.parse('2026-07-27'),
  createdAtUtc: DateTime.parse('2026-07-27T00:00:00Z'),
);

ReminderConfig _reminderConfig(
  String habitId, {
  bool enabled = false,
  List<int> minuteOfDays = const [],
  int followUpCount = 2,
  int followUpIntervalMinutes = 30,
}) {
  final result = ReminderConfig.create(
    habitId: habitId,
    enabled: enabled,
    minuteOfDays: minuteOfDays,
    followUpCount: followUpCount,
    followUpIntervalMinutes: followUpIntervalMinutes,
  );
  return (result as ReminderConfigSuccess).value;
}

final class _CommandsFake implements HabitManagementCommands {
  Future<void>? createResult;
  Future<void>? editResult;
  Future<void>? pauseResult;
  Object? createError;
  Object? replaceError;
  var createCalls = 0;
  var combinedEditCalls = 0;
  final created = <CreateHabitRequest>[];
  final edits = <EditHabitRequest>[];

  @override
  Future<HabitReminderWriteMetadata> create(CreateHabitRequest request) async {
    createCalls += 1;
    created.add(request);
    if (createError case final error?) throw error;
    await (createResult ?? Future<void>.value());
    return HabitReminderWriteMetadata(
      shouldRequestNotificationPermission: request.reminder?.enabled ?? false,
      generation: 0,
    );
  }

  @override
  Future<HabitReminderWriteMetadata> edit(EditHabitRequest request) async {
    combinedEditCalls += 1;
    edits.add(request);
    if (replaceError case final error?) throw error;
    await (editResult ?? Future<void>.value());
    return HabitReminderWriteMetadata(
      shouldRequestNotificationPermission: request.reminder?.enabled ?? false,
      generation: 0,
    );
  }

  @override
  Future<PauseProjectionCommit> pause(PauseHabitRequest request) async {
    await (pauseResult ?? Future<void>.value());
    return PauseProjectionCommit(
      habitId: request.habitId,
      startsOn: BusinessDate(2026, 8, 1),
      previousEndsOn: null,
      currentEndsOn: null,
    );
  }

  @override
  Future<PauseProjectionCommit> resume(ResumeHabitRequest request) async =>
      PauseProjectionCommit(
        habitId: request.habitId,
        startsOn: BusinessDate(2026, 8, 1),
        previousEndsOn: null,
        currentEndsOn: BusinessDate(2026, 8, 2),
      );
  @override
  Future<LifecycleProjectionCommit> archive(
    ArchiveHabitRequest request,
  ) async => LifecycleProjectionCommit(
    habitId: request.habitId,
    from: BusinessDate(2026, 8, 1),
    didMutate: true,
  );
  @override
  Future<LifecycleProjectionCommit> restore(
    RestoreHabitRequest request,
  ) async => LifecycleProjectionCommit(
    habitId: request.habitId,
    from: BusinessDate(2026, 8, 1),
    didMutate: true,
  );
  @override
  Future<void> reorder(ReorderHabitsRequest request) async {}
  @override
  Future<void> delete(DeleteHabitRequest request) async {}
}

final class _ScheduleRepositoryFake implements ScheduleRepository {
  _ScheduleRepositoryFake(this.schedule);

  final HabitScheduleVersion schedule;
  BusinessDate? resolvedOn;

  @override
  Future<HabitScheduleVersion> resolveEffective({
    required String habitId,
    required BusinessDate onDate,
  }) async {
    resolvedOn = onDate;
    return schedule;
  }

  @override
  Future<void> create(CreateScheduleCommand command) async {}

  @override
  Future<List<HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async => [schedule];

  @override
  Future<void> replace(ReplaceScheduleCommand command) async {}
}

final class _ReminderSettingsGatewayFake implements ReminderSettingsGateway {
  _ReminderSettingsGatewayFake({this.requestError});

  final Object? requestError;
  var permissionRequestCalls = 0;

  @override
  Future<ReminderPermissionStatus> requestNotificationPermission() async {
    permissionRequestCalls += 1;
    if (requestError case final error?) throw error;
    return ReminderPermissionStatus.allowed;
  }

  @override
  Future<int> readCapacity() async => 128;

  @override
  Future<ReminderPlatformCapabilities> readCapabilities() async =>
      const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.denied,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: false,
      );

  @override
  Future<void> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  ) async {}

  @override
  Future<ReminderTestNotificationResultCode> scheduleTestReminder() async =>
      ReminderTestNotificationResultCode.scheduled;
}

final class _SettingsRepositoryFake implements AppSettingsRepository {
  const _SettingsRepositoryFake();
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
