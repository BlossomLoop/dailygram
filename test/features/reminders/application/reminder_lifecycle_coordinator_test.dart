import 'dart:async';

import 'package:dailygram/features/reminders/application/reminder_lifecycle_coordinator.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'first resume captures a baseline without advancing generation',
    () async {
      final advanced = <int>[];
      final enqueued = <int>[];
      final coordinator = ReminderLifecycleCoordinator(
        readCapabilities: () async => _denied,
        advanceGeneration: () async {
          advanced.add(7);
          return 7;
        },
        enqueueGeneration: (generation) async => enqueued.add(generation),
      );

      await coordinator.onResumed();
      await coordinator.onResumed();

      expect(advanced, isEmpty);
      expect(enqueued, isEmpty);
    },
  );

  test('capability change advances and enqueues exactly once', () async {
    var current = _denied;
    var advances = 0;
    final enqueued = <int>[];
    final coordinator = ReminderLifecycleCoordinator(
      readCapabilities: () async => current,
      advanceGeneration: () async => 40 + ++advances,
      enqueueGeneration: (generation) async => enqueued.add(generation),
    );

    await coordinator.onResumed();
    current = _allowed;
    await coordinator.onResumed();
    await coordinator.onResumed();

    expect(advances, 1);
    expect(enqueued, [41]);
  });

  test(
    'failed enqueue retries the same generation without advancing twice',
    () async {
      var current = _denied;
      var advances = 0;
      var enqueueAttempts = 0;
      final coordinator = ReminderLifecycleCoordinator(
        readCapabilities: () async => current,
        advanceGeneration: () async {
          advances += 1;
          return 12;
        },
        enqueueGeneration: (_) async {
          enqueueAttempts += 1;
          if (enqueueAttempts == 1) throw StateError('transient enqueue');
        },
      );

      await coordinator.onResumed();
      current = _allowed;
      await coordinator.onResumed();
      await coordinator.onResumed();

      expect(advances, 1);
      expect(enqueueAttempts, 2);
    },
  );

  test('read and advance failures remain fail-open and retryable', () async {
    var readAttempts = 0;
    var advanceAttempts = 0;
    var current = _denied;
    final enqueued = <int>[];
    final coordinator = ReminderLifecycleCoordinator(
      readCapabilities: () async {
        readAttempts += 1;
        if (readAttempts == 1) throw StateError('transient capability read');
        return current;
      },
      advanceGeneration: () async {
        advanceAttempts += 1;
        if (advanceAttempts == 1) throw StateError('transient database write');
        return 9;
      },
      enqueueGeneration: (generation) async => enqueued.add(generation),
    );

    await coordinator.onResumed();
    await coordinator.onResumed();
    current = _channelBlocked;
    await coordinator.onResumed();
    await coordinator.onResumed();

    expect(readAttempts, 4);
    expect(advanceAttempts, 2);
    expect(enqueued, [9]);
  });

  test(
    'concurrent resumed signals coalesce behind one in-flight read',
    () async {
      final release = Completer<void>();
      var reads = 0;
      final coordinator = ReminderLifecycleCoordinator(
        readCapabilities: () async {
          reads += 1;
          await release.future;
          return _denied;
        },
        advanceGeneration: () async => 1,
        enqueueGeneration: (_) async {},
      );

      final first = coordinator.onResumed();
      final second = coordinator.onResumed();
      final third = coordinator.onResumed();
      release.complete();
      await Future.wait([first, second, third]);

      expect(reads, 1);
    },
  );
}

const _denied = ReminderPlatformCapabilities(
  permissionStatus: ReminderPermissionStatus.denied,
  appNotificationsEnabled: true,
  channelEnabled: true,
  exactSchedulingAvailable: false,
);

const _allowed = ReminderPlatformCapabilities(
  permissionStatus: ReminderPermissionStatus.allowed,
  appNotificationsEnabled: true,
  channelEnabled: true,
  exactSchedulingAvailable: false,
);

const _channelBlocked = ReminderPlatformCapabilities(
  permissionStatus: ReminderPermissionStatus.allowed,
  appNotificationsEnabled: true,
  channelEnabled: false,
  exactSchedulingAvailable: false,
);
