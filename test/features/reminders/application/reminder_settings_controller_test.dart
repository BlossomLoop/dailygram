import 'dart:async';

import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/app_settings_repository.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'load exposes the closed platform and persisted settings snapshot',
    () async {
      final gateway = _GatewayFake(
        capabilities: const ReminderPlatformCapabilities(
          permissionStatus: ReminderPermissionStatus.allowed,
          appNotificationsEnabled: true,
          channelEnabled: true,
          exactSchedulingAvailable: false,
        ),
        capacity: 128,
      );
      final repository = _SettingsRepositoryFake();
      final controller = _controller(
        gateway: gateway,
        repository: repository,
        enabledHabitCount: 4,
      );

      await controller.load();

      final state = controller.state as ReminderSettingsReady;
      expect(state.snapshot.permissionStatus, ReminderPermissionStatus.allowed);
      expect(state.snapshot.appNotificationsEnabled, isTrue);
      expect(state.snapshot.channelEnabled, isTrue);
      expect(state.snapshot.exactSchedulingAvailable, isFalse);
      expect(state.snapshot.capacity, 128);
      expect(state.snapshot.enabledHabitCount, 4);
      expect(state.snapshot.precisionMode, ReminderPrecisionMode.ordinary);
    },
  );

  test('load failure is safe and retry can recover', () async {
    final gateway = _GatewayFake()..failCapabilityRead = true;
    final controller = _controller(gateway: gateway);

    await controller.load();

    expect(controller.state, isA<ReminderSettingsLoadFailure>());
    gateway.failCapabilityRead = false;

    await controller.retry();

    expect(controller.state, isA<ReminderSettingsReady>());
  });

  test(
    'exact preference save reads the advanced generation before enqueue',
    () async {
      final repository = _SettingsRepositoryFake();
      final enqueued = <int>[];
      var generationReads = 0;
      final controller = _controller(
        repository: repository,
        readRequestedGeneration: () async {
          generationReads += 1;
          return 7;
        },
        enqueue: (generation) async => enqueued.add(generation),
      );
      await controller.load();

      final result = await controller.setPrecisionMode(
        ReminderPrecisionMode.exactPreferred,
      );

      expect(result, ReminderSettingsActionResult.completed);
      expect(repository.precisionWrites, [
        ReminderPrecisionMode.exactPreferred,
      ]);
      expect(generationReads, 1);
      expect(enqueued, [7]);
      final state = controller.state as ReminderSettingsReady;
      expect(
        state.snapshot.precisionMode,
        ReminderPrecisionMode.exactPreferred,
      );
    },
  );

  test(
    'enqueue failure keeps the saved precision with a safe action result',
    () async {
      final repository = _SettingsRepositoryFake();
      final controller = _controller(
        repository: repository,
        readRequestedGeneration: () async => 9,
        enqueue: (_) async => throw StateError('private enqueue detail'),
      );
      await controller.load();

      final result = await controller.setPrecisionMode(
        ReminderPrecisionMode.exactPreferred,
      );

      expect(result, ReminderSettingsActionResult.coordinationDeferred);
      expect(repository.precisionWrites, [
        ReminderPrecisionMode.exactPreferred,
      ]);
      final state = controller.state as ReminderSettingsReady;
      expect(
        state.snapshot.precisionMode,
        ReminderPrecisionMode.exactPreferred,
      );
      expect(
        state.lastActionResult,
        ReminderSettingsActionResult.coordinationDeferred,
      );
    },
  );

  test(
    'generation read failure keeps the saved precision as coordination deferred',
    () async {
      final repository = _SettingsRepositoryFake();
      final controller = _controller(
        repository: repository,
        readRequestedGeneration: () async =>
            throw StateError('private generation detail'),
      );
      await controller.load();

      final result = await controller.setPrecisionMode(
        ReminderPrecisionMode.exactPreferred,
      );

      expect(result, ReminderSettingsActionResult.coordinationDeferred);
      expect(repository.precisionWrites, [
        ReminderPrecisionMode.exactPreferred,
      ]);
      final state = controller.state as ReminderSettingsReady;
      expect(
        state.snapshot.precisionMode,
        ReminderPrecisionMode.exactPreferred,
      );
      expect(
        state.lastActionResult,
        ReminderSettingsActionResult.coordinationDeferred,
      );
    },
  );

  test('a pending action fences a concurrent write', () async {
    final pending = Completer<ReminderTestNotificationResultCode>();
    final repository = _SettingsRepositoryFake();
    final gateway = _GatewayFake()..pendingTestResult = pending.future;
    final controller = _controller(gateway: gateway, repository: repository);
    await controller.load();

    final first = controller.sendTestReminder();
    await Future<void>.delayed(Duration.zero);
    final second = await controller.setPrecisionMode(
      ReminderPrecisionMode.exactPreferred,
    );

    expect(second, ReminderSettingsActionResult.busy);
    expect(repository.precisionWrites, isEmpty);
    pending.complete(ReminderTestNotificationResultCode.scheduled);
    expect(await first, ReminderSettingsActionResult.completed);
  });

  test('permission request refreshes all platform capability facts', () async {
    final gateway = _GatewayFake(
      capabilities: const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.denied,
        appNotificationsEnabled: false,
        channelEnabled: false,
        exactSchedulingAvailable: false,
      ),
    );
    final controller = _controller(gateway: gateway);
    await controller.load();
    gateway.capabilities = const ReminderPlatformCapabilities(
      permissionStatus: ReminderPermissionStatus.allowed,
      appNotificationsEnabled: true,
      channelEnabled: true,
      exactSchedulingAvailable: true,
    );

    final result = await controller.requestNotificationPermission();

    expect(result, ReminderSettingsActionResult.completed);
    expect(gateway.permissionRequestCalls, 1);
    final state = controller.state as ReminderSettingsReady;
    expect(state.snapshot.permissionStatus, ReminderPermissionStatus.allowed);
    expect(state.snapshot.appNotificationsEnabled, isTrue);
    expect(state.snapshot.channelEnabled, isTrue);
    expect(state.snapshot.exactSchedulingAvailable, isTrue);
  });

  test(
    'system settings actions are closed and platform failures are safe',
    () async {
      final gateway = _GatewayFake();
      final controller = _controller(gateway: gateway);
      await controller.load();

      for (final destination in ReminderSystemSettingsDestination.values) {
        expect(
          await controller.openSystemSettings(destination),
          ReminderSettingsActionResult.completed,
        );
      }
      expect(
        gateway.openedDestinations,
        ReminderSystemSettingsDestination.values,
      );

      gateway.failSettingsOpen = true;
      expect(
        await controller.openSystemSettings(
          ReminderSystemSettingsDestination.appNotifications,
        ),
        ReminderSettingsActionResult.platformFailure,
      );
      final state = controller.state as ReminderSettingsReady;
      expect(
        state.lastActionResult,
        ReminderSettingsActionResult.platformFailure,
      );
    },
  );

  for (final result in [
    ReminderTestNotificationResultCode.scheduled,
    ReminderTestNotificationResultCode.permissionBlocked,
  ]) {
    test('test reminder reports the closed ${result.name} result', () async {
      final gateway = _GatewayFake(testResult: result);
      final controller = _controller(gateway: gateway);
      await controller.load();

      await controller.sendTestReminder();

      expect(gateway.testReminderCalls, 1);
      final state = controller.state as ReminderSettingsReady;
      expect(state.testReminderResult, result);
      expect(
        state.testReminderResult ==
            ReminderTestNotificationResultCode.scheduled,
        result == ReminderTestNotificationResultCode.scheduled,
      );
    });
  }
}

ReminderSettingsController _controller({
  _GatewayFake? gateway,
  _SettingsRepositoryFake? repository,
  int enabledHabitCount = 0,
  Future<int> Function()? readRequestedGeneration,
  Future<void> Function(int generation)? enqueue,
}) {
  return ReminderSettingsController(
    gateway: gateway ?? _GatewayFake(),
    settingsRepository: repository ?? _SettingsRepositoryFake(),
    readEnabledHabitCount: () async => enabledHabitCount,
    readRequestedGeneration: readRequestedGeneration ?? () async => 0,
    enqueueGeneration: enqueue ?? (_) async {},
  );
}

final class _GatewayFake implements ReminderSettingsGateway {
  _GatewayFake({
    this.capabilities = const ReminderPlatformCapabilities(
      permissionStatus: ReminderPermissionStatus.denied,
      appNotificationsEnabled: false,
      channelEnabled: false,
      exactSchedulingAvailable: false,
    ),
    this.capacity = 128,
    this.testResult = ReminderTestNotificationResultCode.scheduled,
  });

  ReminderPlatformCapabilities capabilities;
  int capacity;
  ReminderTestNotificationResultCode testResult;
  bool failCapabilityRead = false;
  int testReminderCalls = 0;
  int permissionRequestCalls = 0;
  bool failSettingsOpen = false;
  final List<ReminderSystemSettingsDestination> openedDestinations = [];
  Future<ReminderTestNotificationResultCode>? pendingTestResult;

  @override
  Future<int> readCapacity() async => capacity;

  @override
  Future<ReminderPlatformCapabilities> readCapabilities() async {
    if (failCapabilityRead) throw StateError('private platform detail');
    return capabilities;
  }

  @override
  Future<ReminderTestNotificationResultCode> scheduleTestReminder() async {
    testReminderCalls += 1;
    return await (pendingTestResult ?? Future.value(testResult));
  }

  @override
  Future<ReminderPermissionStatus> requestNotificationPermission() async {
    permissionRequestCalls += 1;
    return capabilities.permissionStatus;
  }

  @override
  Future<void> openSystemSettings(
    ReminderSystemSettingsDestination destination,
  ) async {
    if (failSettingsOpen) throw StateError('private platform detail');
    openedDestinations.add(destination);
  }
}

final class _SettingsRepositoryFake implements AppSettingsRepository {
  AppPreferences value = const AppPreferences.defaults();
  final precisionWrites = <ReminderPrecisionMode>[];
  final StreamController<AppPreferences> _changes =
      StreamController<AppPreferences>.broadcast();

  @override
  Future<AppPreferences> load() async => value;

  @override
  Stream<AppPreferences> watch() async* {
    yield value;
    yield* _changes.stream;
  }

  @override
  Future<void> setReminderPrecisionMode(ReminderPrecisionMode mode) async {
    precisionWrites.add(mode);
    value = AppPreferences(
      themeMode: value.themeMode,
      rolloverMinute: value.rolloverMinute,
      onboardingComplete: value.onboardingComplete,
      notificationPrivacy: value.notificationPrivacy,
      followUpDefault: value.followUpDefault,
      reminderPrecisionMode: mode,
    );
    _changes.add(value);
  }

  @override
  Future<void> setFollowUpDefault(FollowUpDefault value) async {}

  @override
  Future<void> setNotificationPrivacy(bool value) async {}

  @override
  Future<void> setOnboardingComplete(bool value) async {}

  @override
  Future<void> setRolloverMinute(int minuteOfDay) async {}

  @override
  Future<void> setThemeMode(AppThemePreference value) async {}
}
