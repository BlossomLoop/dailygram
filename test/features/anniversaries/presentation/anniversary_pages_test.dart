import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversaries_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_detail_page.dart';
import 'package:dailygram/features/anniversaries/presentation/anniversary_form_page.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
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

    final yearField = find.byType(TextFormField).first;
    await tester.enterText(yearField, '2020');
    await tester.pumpAndSettle();
    final monthField = find.byType(DropdownButtonFormField<int>).first;
    await tester.tap(monthField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('4').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNotNull,
    );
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
  });
}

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
