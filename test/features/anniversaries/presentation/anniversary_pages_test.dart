import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversaries_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_detail_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_form_page.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_date_editor.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  final active = _anniversary('active', '结婚纪念日');
  final archived = _anniversary(
    'archived',
    '旧纪念日',
    status: AnniversaryStatus.archived,
  );

  testWidgets('list renders groups and opens active detail', (tester) async {
    final commands = _Commands();
    final router = GoRouter(
      initialLocation: '/anniversaries',
      routes: [
        GoRoute(
          path: '/anniversaries',
          builder: (_, _) => const AnniversariesPage(),
        ),
        GoRoute(
          path: '/anniversaries/:id',
          builder: (_, state) => Text('详情 ${state.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/anniversaries/new',
          builder: (_, _) => const Text('创建纪念日目的地'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await _pump(
      tester,
      router: router,
      overrides: [
        anniversaryListProjectionProvider.overrideWith(
          (ref) async => [_projection(active, 2), _projection(archived, 10)],
        ),
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(commands, (_) {}),
        ),
      ],
    );

    expect(find.text('纪念日'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('已归档'), findsOneWidget);
    expect(find.textContaining('还有 2 天'), findsOneWidget);
    await tester.tap(find.text('结婚纪念日'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/anniversaries/active');
  });

  testWidgets('detail renders rule, occurrence and reminder summary', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      const AnniversaryDetailPage(anniversaryId: 'active'),
      overrides: [
        anniversaryDetailProjectionProvider('active').overrideWith(
          (ref) async => _projection(
            Anniversary(
              id: active.id,
              name: active.name,
              dateSpec: active.dateSpec,
              colorToken: active.colorToken,
              sortOrder: active.sortOrder,
              status: active.status,
              reminders: [
                AnniversaryReminderSpec(daysBefore: 7, minuteOfDay: 480),
              ],
            ),
            2,
          ),
        ),
      ],
    );

    expect(find.text('结婚纪念日'), findsOneWidget);
    expect(find.text('公历 · 每年'), findsOneWidget);
    expect(find.text('下次：2026-08-15'), findsOneWidget);
    expect(find.text('提前 7 天 · 08:00'), findsOneWidget);
  });

  testWidgets('archived permanent delete requires confirmation', (
    tester,
  ) async {
    final commands = _Commands();
    await _pumpPage(
      tester,
      const AnniversariesPage(),
      overrides: [
        anniversaryListProjectionProvider.overrideWith(
          (ref) async => [_projection(archived, 10)],
        ),
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(commands, (_) {}),
        ),
      ],
    );

    await tester.tap(
      find.byWidgetPredicate((widget) => widget is PopupMenuButton),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('永久删除'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(commands.deleted, isNull);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(commands.deleted, 'archived');
  });

  testWidgets('create validates name and saves a closed request', (
    tester,
  ) async {
    final commands = _Commands();
    final controller = AnniversaryManagementController(commands, (_) {});
    await _pumpPage(
      tester,
      const AnniversaryFormPage(),
      overrides: [
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => controller,
        ),
      ],
    );

    await tester.tap(find.byKey(AnniversaryFormPage.saveButtonKey));
    await tester.pump();
    expect(find.text('请输入名称'), findsOneWidget);

    await tester.enterText(find.byKey(AnniversaryFormPage.nameFieldKey), '生日');
    await tester.tap(find.byKey(AnniversaryFormPage.saveButtonKey));
    await tester.pumpAndSettle();

    expect(commands.created?.name, '生日');
    expect(
      commands.created?.dateSpec.calendarType,
      AnniversaryCalendarType.gregorian,
    );
    expect(commands.created?.reminders, isEmpty);
    expect(commands.created?.colorToken, 'rose');
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
  });

  testWidgets('archived and disabled reminders are not presented as active', (
    tester,
  ) async {
    final archivedWithReminder = Anniversary(
      id: archived.id,
      name: archived.name,
      dateSpec: archived.dateSpec,
      colorToken: archived.colorToken,
      sortOrder: archived.sortOrder,
      status: AnniversaryStatus.archived,
      reminders: [
        AnniversaryReminderSpec(daysBefore: 7, minuteOfDay: 480, enabled: true),
      ],
    );
    await _pumpPage(
      tester,
      const AnniversaryDetailPage(anniversaryId: 'archived'),
      overrides: [
        anniversaryDetailProjectionProvider(
          'archived',
        ).overrideWith((ref) async => _projection(archivedWithReminder, 10)),
      ],
    );

    expect(find.text('已归档，提醒不再生效'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    final disabled = Anniversary(
      id: active.id,
      name: active.name,
      dateSpec: active.dateSpec,
      colorToken: active.colorToken,
      sortOrder: active.sortOrder,
      status: active.status,
      reminders: [
        AnniversaryReminderSpec(
          daysBefore: 7,
          minuteOfDay: 480,
          enabled: false,
        ),
      ],
    );
    await _pumpPage(
      tester,
      const AnniversaryDetailPage(anniversaryId: 'active'),
      overrides: [
        anniversaryDetailProjectionProvider(
          'active',
        ).overrideWith((ref) async => _projection(disabled, 2)),
      ],
    );
    expect(find.textContaining('未启用'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsNothing);
  });

  testWidgets('lunar leap month is enabled only for an existing year-month', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      const AnniversaryFormPage(),
      overrides: [
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(_Commands(), (_) {}),
        ),
      ],
    );

    await tester.tap(
      find.byType(DropdownButtonFormField<AnniversaryCalendarType>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('农历').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );

    final yearField = find.byKey(AnniversaryDateEditor.yearFieldKey);
    tester.widget<DropdownButtonFormField<int>>(yearField).onChanged!(2020);
    await tester.pumpAndSettle();
    final monthField = find.byKey(AnniversaryDateEditor.monthFieldKey);
    tester.widget<DropdownButtonFormField<int>>(monthField).onChanged!(4);
    await tester.pumpAndSettle();

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNotNull,
    );
    await tester.tap(find.byKey(AnniversaryDateEditor.dayFieldKey));
    await tester.pumpAndSettle();
    expect(find.text('31'), findsNothing);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
  });

  testWidgets('Gregorian dates are selected through the platform date picker', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      const AnniversaryFormPage(),
      overrides: [
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(_Commands(), (_) {}),
        ),
      ],
    );

    await tester.tap(find.byKey(AnniversaryDateEditor.gregorianDateButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('switching a January 31 anniversary to lunar clamps the day', (
    tester,
  ) async {
    final january31 = Anniversary(
      id: 'january-31',
      name: '月末纪念日',
      dateSpec: AnniversaryDateSpec.gregorian(
        year: 2026,
        month: 1,
        day: 31,
        recurrence: AnniversaryRecurrence.yearly,
      ),
      colorToken: 'rose',
      sortOrder: 0,
      status: AnniversaryStatus.active,
      reminders: const [],
    );
    await _pumpPage(
      tester,
      const AnniversaryFormPage(anniversaryId: 'january-31'),
      overrides: [
        anniversaryByIdProvider(
          'january-31',
        ).overrideWith((ref) async => january31),
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(_Commands(), (_) {}),
        ),
      ],
    );

    tester
        .widget<DropdownButtonFormField<AnniversaryCalendarType>>(
          find.byType(DropdownButtonFormField<AnniversaryCalendarType>),
        )
        .onChanged!(AnniversaryCalendarType.lunar);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<DropdownButtonFormField<int>>(
            find.byKey(AnniversaryDateEditor.dayFieldKey),
          )
          .initialValue,
      lessThanOrEqualTo(30),
    );
  });

  testWidgets(
    'switching a yearless February 29 anniversary to once clamps it',
    (tester) async {
      final february29 = Anniversary(
        id: 'february-29',
        name: '闰日纪念日',
        dateSpec: AnniversaryDateSpec.gregorian(
          month: 2,
          day: 29,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        colorToken: 'rose',
        sortOrder: 0,
        status: AnniversaryStatus.active,
        reminders: const [],
      );
      await _pumpPage(
        tester,
        const AnniversaryFormPage(anniversaryId: 'february-29'),
        overrides: [
          anniversaryByIdProvider(
            'february-29',
          ).overrideWith((ref) async => february29),
          anniversaryManagementControllerProvider.overrideWith(
            (ref) => AnniversaryManagementController(_Commands(), (_) {}),
          ),
        ],
      );

      tester
          .widget<DropdownButtonFormField<AnniversaryRecurrence>>(
            find.byType(DropdownButtonFormField<AnniversaryRecurrence>),
          )
          .onChanged!(AnniversaryRecurrence.once);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final currentYear = DateTime.now().year;
      final lastFebruaryDay = DateTime.utc(currentYear, 3, 0).day;
      expect(
        find.text(
          '$currentYear-02-${lastFebruaryDay.toString().padLeft(2, '0')}',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('new reminders stay disabled until explicitly enabled', (
    tester,
  ) async {
    final commands = _Commands();
    await _pumpPage(
      tester,
      const AnniversaryFormPage(),
      overrides: [
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(commands, (_) {}),
        ),
      ],
    );

    await tester.enterText(find.byKey(AnniversaryFormPage.nameFieldKey), '生日');
    final addReminder = find.text('添加提醒');
    await tester.ensureVisible(addReminder);
    await tester.tap(addReminder);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.ensureVisible(find.byKey(AnniversaryFormPage.saveButtonKey));
    await tester.tap(find.byKey(AnniversaryFormPage.saveButtonKey));
    await tester.pumpAndSettle();
    expect(commands.created!.reminders.single.enabled, isFalse);
  });

  testWidgets('pages remain readable at 2x text, narrow width and dark theme', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(240, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpPage(
      tester,
      const AnniversaryFormPage(),
      themeMode: ThemeMode.dark,
      textScaler: const TextScaler.linear(2),
      overrides: [
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(_Commands(), (_) {}),
        ),
      ],
    );

    expect(tester.takeException(), isNull);
    final save = tester.getSize(find.byKey(AnniversaryFormPage.saveButtonKey));
    expect(save.height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('纪念日名称'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(AnniversaryDateEditor.gregorianDateButtonKey))
          .height,
      greaterThanOrEqualTo(48),
    );
    final handle = tester.ensureSemantics();
    final labels = _semanticsLabels(tester).toList(growable: false);
    expect(
      _indexContaining(labels, '纪念日名称'),
      lessThan(_indexContaining(labels, '选择日期')),
    );
    handle.dispose();
  });

  testWidgets('list and detail keep semantic order and 48dp actions at 2x', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(240, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpPage(
      tester,
      const AnniversariesPage(),
      themeMode: ThemeMode.dark,
      textScaler: const TextScaler.linear(2),
      overrides: [
        anniversaryListProjectionProvider.overrideWith(
          (ref) async => [_projection(active, 2)],
        ),
        anniversaryManagementControllerProvider.overrideWith(
          (ref) => AnniversaryManagementController(_Commands(), (_) {}),
        ),
      ],
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byTooltip('归档')).height,
      greaterThanOrEqualTo(48),
    );
    var handle = tester.ensureSemantics();
    var labels = _semanticsLabels(tester).toList(growable: false);
    expect(
      _indexContaining(labels, '进行中'),
      lessThan(_indexContaining(labels, '结婚纪念日')),
    );
    handle.dispose();

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpPage(
      tester,
      const AnniversaryDetailPage(anniversaryId: 'active'),
      themeMode: ThemeMode.dark,
      textScaler: const TextScaler.linear(2),
      overrides: [
        anniversaryDetailProjectionProvider(
          'active',
        ).overrideWith((ref) async => _projection(active, 2)),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byTooltip('编辑')).height,
      greaterThanOrEqualTo(48),
    );
    handle = tester.ensureSemantics();
    labels = _semanticsLabels(tester).toList(growable: false);
    expect(
      _indexContaining(labels, '结婚纪念日'),
      lessThan(_indexContaining(labels, '提醒')),
    );
    handle.dispose();
  });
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

int _indexContaining(List<String> values, String needle) =>
    values.indexWhere((value) => value.contains(needle));

Future<void> _pump(
  WidgetTester tester, {
  required GoRouter router,
  required List<Override> overrides,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpPage(
  WidgetTester tester,
  Widget page, {
  required List<Override> overrides,
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MediaQuery(
        data: MediaQueryData(textScaler: textScaler),
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: themeMode,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Anniversary _anniversary(
  String id,
  String name, {
  AnniversaryStatus status = AnniversaryStatus.active,
}) => Anniversary(
  id: id,
  name: name,
  dateSpec: AnniversaryDateSpec.gregorian(
    month: 8,
    day: 15,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  colorToken: 'rose',
  sortOrder: 0,
  status: status,
  reminders: const [],
);

AnniversaryProjection _projection(Anniversary value, int days) =>
    AnniversaryProjection(
      anniversary: value,
      previousDate: LocalDate(2025, 8, 15),
      nextDate: LocalDate(2026, 8, 15),
      daysLabel: AnniversaryDaysLabel.upcoming,
      daysValue: days,
    );

final class _Commands implements AnniversaryManagementCommands {
  AnniversarySaveRequest? created;
  String? deleted;

  @override
  Future<AnniversaryCreateResult> create(AnniversarySaveRequest request) async {
    created = request;
    return const AnniversaryCreateResult(
      anniversaryId: 'created',
      generation: 1,
      workEnqueued: true,
    );
  }

  @override
  Future<AnniversaryMutationResult> archive(String anniversaryId) =>
      throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> delete(String anniversaryId) =>
      Future.value(
        AnniversaryMutationResult(
          result: AnniversaryWriteResult.applied,
          generation: 1,
          workEnqueued: true,
        ),
      ).whenComplete(() => deleted = anniversaryId);

  @override
  Future<AnniversaryMutationResult> edit(
    String anniversaryId,
    AnniversarySaveRequest request,
  ) => throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> reorder({
    required AnniversaryStatus status,
    required List<String> orderedIds,
  }) => throw UnimplementedError();

  @override
  Future<AnniversaryMutationResult> restore(String anniversaryId) =>
      throw UnimplementedError();
}
