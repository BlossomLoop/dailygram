import 'package:dailygram/app/app.dart';
import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/app/providers/widget_providers.dart';
import 'package:dailygram/app/routing/app_router.dart';
import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/features/reminders/application/reminder_diagnostics_controller.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/features/reminders/domain/reminder_diagnostics.dart';
import 'package:dailygram/features/reminders/presentation/reminder_diagnostics_page.dart';
import 'package:dailygram/features/reminders/presentation/reminder_settings_page.dart';
import 'package:dailygram/features/widgets/domain/widget_diagnostics.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('settings exposes state, repair actions and 10 second test', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final gateway = _SettingsGatewayFake();
    addTearDown(database.close);

    await _pump(
      tester,
      child: const ReminderSettingsPage(),
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        appSettingsRepositoryProvider.overrideWithValue(
          DriftAppSettingsRepository(database),
        ),
        reminderSettingsGatewayProvider.overrideWithValue(gateway),
        reminderSettingsEnqueueProvider.overrideWithValue((_) async {}),
      ],
    );

    expect(find.text('提醒设置'), findsOneWidget);
    expect(find.text('通知权限：未允许'), findsOneWidget);
    expect(find.text('应用通知：已开启'), findsOneWidget);
    expect(find.text('提醒渠道：已开启'), findsOneWidget);
    expect(find.text('精确提醒：不可用'), findsOneWidget);
    expect(find.text('已启用提醒 0 / 容量 128'), findsOneWidget);
    expect(find.text('普通模式'), findsOneWidget);
    expect(find.text('尽量准点'), findsOneWidget);
    expect(find.text('请求通知权限'), findsOneWidget);
    expect(find.text('打开通知设置'), findsOneWidget);
    expect(find.text('提醒渠道设置'), findsOneWidget);
    expect(find.text('精确提醒设置'), findsOneWidget);
    expect(find.text('电池与后台设置'), findsOneWidget);
    expect(find.textContaining('小米'), findsOneWidget);

    await tester.tap(find.text('请求通知权限'));
    await tester.pumpAndSettle();
    expect(find.text('通知权限：已允许'), findsOneWidget);
    expect(gateway.permissionRequests, 1);

    final testAction = find.text('发送测试提醒（10 秒）');
    await tester.ensureVisible(testAction);
    await tester.pumpAndSettle();
    await tester.tap(testAction);
    await tester.pumpAndSettle();
    expect(find.text('测试提醒已安排，将在约 10 秒后出现'), findsOneWidget);
    expect(gateway.testReminderCalls, 1);
  });

  testWidgets('diagnostics supports idle, safe failure and retry', (
    tester,
  ) async {
    final reader = _DiagnosticsReaderFake()
      ..failure = StateError('habitId raw');
    final controller = ReminderDiagnosticsController(reader);

    await _pump(
      tester,
      child: const ReminderDiagnosticsPage(),
      overrides: [
        reminderDiagnosticsControllerProvider.overrideWith((ref) => controller),
        widgetDiagnosticsReaderProvider.overrideWithValue(
          _healthyWidgetDiagnosticsReader(),
        ),
      ],
    );

    expect(find.text('暂时无法读取提醒诊断，请重试'), findsOneWidget);
    expect(find.textContaining('habitId'), findsNothing);
    reader.failure = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('暂无运行数据'), findsOneWidget);
    expect(find.text('请求代际：0'), findsOneWidget);
    expect(find.text('完成代际：0'), findsOneWidget);
  });

  testWidgets('settings remains reachable at narrow 2x dark layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await _pump(
      tester,
      dark: true,
      child: const ReminderSettingsPage(),
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        appSettingsRepositoryProvider.overrideWithValue(
          DriftAppSettingsRepository(database),
        ),
        reminderSettingsGatewayProvider.overrideWithValue(
          _SettingsGatewayFake(),
        ),
        reminderSettingsEnqueueProvider.overrideWithValue((_) async {}),
      ],
    );

    expect(tester.takeException(), isNull);
    expect(find.text('提醒设置'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('暂时无法读取提醒设置，请重试'), findsNothing);
    final testAction = find.text('发送测试提醒（10 秒）');
    await tester.scrollUntilVisible(testAction, 240);
    await tester.pumpAndSettle();
    expect(testAction.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'diagnostics labels local times and remains ordered at narrow 2x dark layout',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(640, 1280);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final reader = _DiagnosticsReaderFake()
        ..diagnostics = ReminderDiagnostics(
          requestedGeneration: 4,
          completedGeneration: 3,
          scheduledCount: 2,
          retryCount: 1,
          capacityWaitingCount: 0,
          lastResult: ReminderDiagnosticsResult.partial,
          lastErrorCode: ReminderDiagnosticsErrorCode.reconcileRetry,
          lastRecoveryEvent: ReminderDiagnosticsRecoveryEvent.boot,
          lastReconciledAtUtc: DateTime.utc(2026, 8, 10, 8, 0),
          lastRecoveryAtUtc: DateTime.utc(2026, 8, 10, 7, 30),
        );
      final widgetReader = _WidgetDiagnosticsReaderFake(
        WidgetDiagnostics(
          configuredCount: 3,
          liveTodayCount: 2,
          liveSingleCount: 1,
          staleBindingCount: 4,
          lastResult: WidgetDiagnosticsResult.databaseBusy,
          lastUpdatedAtUtc: DateTime.utc(2026, 8, 11, 8),
        ),
      );

      await _pump(
        tester,
        dark: true,
        child: const ReminderDiagnosticsPage(),
        overrides: [
          reminderDiagnosticsControllerProvider.overrideWith(
            (ref) => ReminderDiagnosticsController(reader),
          ),
          widgetDiagnosticsReaderProvider.overrideWithValue(widgetReader),
        ],
      );

      expect(tester.takeException(), isNull);
      expect(find.text('请求代际：4'), findsOneWidget);
      expect(find.text('完成代际：3'), findsOneWidget);
      expect(find.textContaining('最近协调时间：'), findsOneWidget);
      expect(find.textContaining('最近恢复时间：'), findsOneWidget);
      expect(find.textContaining('2026-08-10T'), findsNothing);
      expect(find.text('小组件健康'), findsOneWidget);
      expect(find.text('已配置：3'), findsOneWidget);
      expect(find.text('Today 在线：2'), findsOneWidget);
      expect(find.text('单习惯在线：1'), findsOneWidget);
      expect(find.text('陈旧绑定：4'), findsOneWidget);
      expect(find.text('最近结果：数据库繁忙'), findsOneWidget);
      expect(find.textContaining('最近刷新：'), findsOneWidget);
      final semanticsRoot = tester
          .binding
          .renderViews
          .single
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      final orderedLabels = _semanticsLabelsInTraversalOrder(
        semanticsRoot,
      ).toList();
      expect(
        orderedLabels.indexOf('请求代际：4'),
        lessThan(orderedLabels.indexOf('完成代际：3')),
      );
      expect(
        orderedLabels.indexOf('完成代际：3'),
        lessThan(orderedLabels.indexOf('已调度：2')),
      );
      expect(
        orderedLabels.lastIndexWhere((text) => text.startsWith('最近恢复时间：')),
        lessThan(orderedLabels.indexOf('小组件健康')),
      );
      semanticsHandle.dispose();
    },
  );

  testWidgets('widget diagnostics failure is isolated and retry is safe', (
    tester,
  ) async {
    final widgetReader = _WidgetDiagnosticsReaderFake(
      WidgetDiagnostics(
        configuredCount: 1,
        liveTodayCount: 1,
        liveSingleCount: 0,
        staleBindingCount: 0,
        lastResult: WidgetDiagnosticsResult.success,
        lastUpdatedAtUtc: DateTime.utc(2026, 8, 11, 8),
      ),
    )..failure = StateError('habitId raw payload');

    await _pump(
      tester,
      child: const ReminderDiagnosticsPage(),
      overrides: [
        reminderDiagnosticsControllerProvider.overrideWith(
          (ref) => ReminderDiagnosticsController(_DiagnosticsReaderFake()),
        ),
        widgetDiagnosticsReaderProvider.overrideWithValue(widgetReader),
      ],
    );

    expect(find.text('请求代际：0'), findsOneWidget);
    expect(find.text('暂时无法读取小组件诊断，请重试'), findsOneWidget);
    expect(find.textContaining('habitId'), findsNothing);
    expect(find.textContaining('payload'), findsNothing);

    widgetReader.failure = null;
    await tester.tap(find.text('重试小组件诊断'));
    await tester.pumpAndSettle();

    expect(find.text('已配置：1'), findsOneWidget);
    expect(widgetReader.readCount, 2);
  });

  testWidgets('widget diagnostics idle omits a fake last refresh time', (
    tester,
  ) async {
    final widgetReader = _WidgetDiagnosticsReaderFake(
      const WidgetDiagnostics(
        configuredCount: 0,
        liveTodayCount: 0,
        liveSingleCount: 0,
        staleBindingCount: 0,
        lastResult: WidgetDiagnosticsResult.idle,
        lastUpdatedAtUtc: null,
      ),
    );

    await _pump(
      tester,
      child: const ReminderDiagnosticsPage(),
      overrides: [
        reminderDiagnosticsControllerProvider.overrideWith(
          (ref) => ReminderDiagnosticsController(_DiagnosticsReaderFake()),
        ),
        widgetDiagnosticsReaderProvider.overrideWithValue(widgetReader),
      ],
    );

    expect(find.text('最近结果：暂无'), findsAtLeastNWidgets(1));
    expect(find.textContaining('最近刷新：'), findsNothing);
    expect(find.textContaining('1970'), findsNothing);
  });

  testWidgets('settings distinguishes permanent, app and channel blocking', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final gateway = _SettingsGatewayFake()
      ..capabilities = const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.permanentlyDenied,
        appNotificationsEnabled: false,
        channelEnabled: false,
        exactSchedulingAvailable: true,
      );

    await _pump(
      tester,
      child: const ReminderSettingsPage(),
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        appSettingsRepositoryProvider.overrideWithValue(
          DriftAppSettingsRepository(database),
        ),
        reminderSettingsGatewayProvider.overrideWithValue(gateway),
        reminderSettingsEnqueueProvider.overrideWithValue((_) async {}),
      ],
    );

    expect(find.text('通知权限：已永久拒绝'), findsOneWidget);
    expect(find.text('应用通知：已关闭'), findsOneWidget);
    expect(find.text('提醒渠道：已关闭'), findsOneWidget);
    expect(find.text('精确提醒：可用'), findsOneWidget);
  });

  testWidgets('production router opens reminder settings and diagnostics', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = DriftAppSettingsRepository(database);
    final router = createAppRouter(initialLocation: '/settings');
    addTearDown(database.close);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          appSettingsRepositoryProvider.overrideWithValue(repository),
          reminderSettingsGatewayProvider.overrideWithValue(
            _SettingsGatewayFake(),
          ),
          reminderSettingsEnqueueProvider.overrideWithValue((_) async {}),
          todayItemsProvider.overrideWith((ref) async => const []),
          todayAnniversaryProjectionProvider.overrideWith(
            (ref) async => const [],
          ),
          widgetDiagnosticsReaderProvider.overrideWithValue(
            _healthyWidgetDiagnosticsReader(),
          ),
        ],
        child: DailyGramApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('提醒与通知'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/settings/reminders');
    expect(find.text('提醒设置'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('提醒诊断'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/settings/diagnostics');
    expect(find.text('提醒诊断'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  });
}

Iterable<String> _semanticsLabelsInTraversalOrder(SemanticsNode node) sync* {
  if (node.label.isNotEmpty) yield node.label;
  for (final child in node.debugListChildrenInOrder(
    DebugSemanticsDumpOrder.traversalOrder,
  )) {
    yield* _semanticsLabelsInTraversalOrder(child);
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget child,
  required List<Override> overrides,
  bool dark = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final class _SettingsGatewayFake implements ReminderSettingsGateway {
  ReminderPlatformCapabilities capabilities =
      const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.denied,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: false,
      );
  int permissionRequests = 0;
  int testReminderCalls = 0;

  @override
  Future<ReminderPlatformCapabilities> readCapabilities() async => capabilities;

  @override
  Future<int> readCapacity() async => 128;

  @override
  Future<ReminderPermissionStatus> requestNotificationPermission() async {
    permissionRequests += 1;
    capabilities = const ReminderPlatformCapabilities(
      permissionStatus: ReminderPermissionStatus.allowed,
      appNotificationsEnabled: true,
      channelEnabled: true,
      exactSchedulingAvailable: false,
    );
    return ReminderPermissionStatus.allowed;
  }

  @override
  Future<void> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  ) async {}

  @override
  Future<ReminderTestNotificationResultCode> scheduleTestReminder() async {
    testReminderCalls += 1;
    return ReminderTestNotificationResultCode.scheduled;
  }
}

final class _DiagnosticsReaderFake implements ReminderDiagnosticsReader {
  Object? failure;
  ReminderDiagnostics diagnostics = const ReminderDiagnostics(
    requestedGeneration: 0,
    completedGeneration: 0,
    scheduledCount: 0,
    retryCount: 0,
    capacityWaitingCount: 0,
    lastResult: ReminderDiagnosticsResult.idle,
    lastErrorCode: null,
    lastRecoveryEvent: null,
    lastReconciledAtUtc: null,
    lastRecoveryAtUtc: null,
  );

  @override
  Future<ReminderDiagnostics> read() async {
    final currentFailure = failure;
    if (currentFailure != null) throw currentFailure;
    return diagnostics;
  }
}

final class _WidgetDiagnosticsReaderFake implements WidgetDiagnosticsReader {
  _WidgetDiagnosticsReaderFake(this.diagnostics);

  final WidgetDiagnostics diagnostics;
  Object? failure;
  int readCount = 0;

  @override
  Future<WidgetDiagnostics> read() async {
    readCount += 1;
    final currentFailure = failure;
    if (currentFailure != null) throw currentFailure;
    return diagnostics;
  }
}

_WidgetDiagnosticsReaderFake _healthyWidgetDiagnosticsReader() {
  return _WidgetDiagnosticsReaderFake(
    WidgetDiagnostics(
      configuredCount: 0,
      liveTodayCount: 0,
      liveSingleCount: 0,
      staleBindingCount: 0,
      lastResult: WidgetDiagnosticsResult.success,
      lastUpdatedAtUtc: DateTime.utc(2026, 8, 11, 8),
    ),
  );
}
