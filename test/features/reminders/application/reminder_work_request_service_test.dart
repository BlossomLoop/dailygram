import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/production_database_opener.dart';
import 'package:dailygram/core/time/device_time_context.dart';
import 'package:dailygram/features/reminders/application/reminder_background_dispatcher.dart';
import 'package:dailygram/features/reminders/application/reminder_generation.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:workmanager/workmanager.dart';

void main() {
  test('periodic first open captures the device timezone', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    DatabaseMigrationContext? capturedContext;
    final service = ReminderWorkRequestService.production(
      productionDatabaseOpener: () => openProductionDatabaseForDevice(
        deviceTimeSource: const _ShanghaiDeviceTimeSource(),
        nowUtc: () => DateTime.utc(2026, 8, 12, 1),
        databaseFactory: (context) {
          capturedContext = context;
          return database;
        },
      ),
      registerOneOff: (_) async {},
      registerPeriodic: (_) async {},
    );

    expect(await service.runPeriodic(), ReminderHeadlessRunResult.success);
    expect(capturedContext?.timezoneId, 'Asia/Shanghai');
    expect(capturedContext?.migratedAtUtc, DateTime.utc(2026, 8, 12, 1));
  });

  test('periodic safety net is fixed at 12 hours with no network', () async {
    final requests = <ReminderPeriodicWorkRequest>[];
    final service = ReminderWorkRequestService(
      readRuntime: () async => const ReminderRuntimeSnapshot(
        requestedGeneration: 4,
        completedGeneration: 4,
        retryCount: 0,
      ),
      advanceGeneration: () async => 5,
      registerOneOff: (_) async {},
      registerPeriodic: (request) async => requests.add(request),
    );

    await service.registerPeriodicSafetyNet();

    expect(requests, hasLength(1));
    final request = requests.single;
    expect(request.uniqueName, reminderBackgroundPeriodicUniqueWorkName);
    expect(request.taskName, reminderBackgroundPeriodicTaskName);
    expect(request.frequency, const Duration(hours: 12));
    expect(request.initialDelay, const Duration(hours: 12));
    expect(request.networkType, NetworkType.notRequired);
    expect(request.updateExisting, isTrue);
    expect(request.inputData, isEmpty);
  });

  test(
    'periodic callback advances once then enqueues only the successor',
    () async {
      final events = <String>[];
      final requests = <ReminderBackgroundWorkRequest>[];
      final service = ReminderWorkRequestService(
        readRuntime: () async => const ReminderRuntimeSnapshot(
          requestedGeneration: 8,
          completedGeneration: 8,
          retryCount: 0,
        ),
        advanceGeneration: () async {
          events.add('advance');
          return 9;
        },
        registerOneOff: (request) async {
          events.add('enqueue');
          requests.add(request);
        },
        registerPeriodic: (_) async {},
      );

      final result = await service.runPeriodic();

      expect(result, ReminderHeadlessRunResult.success);
      expect(events, ['advance', 'enqueue']);
      expect(requests.single.initialDelay, const Duration(seconds: 1));
      expect(requests.single.inputData, const {
        reminderBackgroundGenerationInputKey: 9,
      });
    },
  );

  test(
    'bootstrap recovery advances once before enqueueing the successor',
    () async {
      final events = <String>[];
      final requests = <ReminderBackgroundWorkRequest>[];
      final service = ReminderWorkRequestService(
        readRuntime: () async => const ReminderRuntimeSnapshot(
          requestedGeneration: 12,
          completedGeneration: 12,
          retryCount: 0,
        ),
        advanceGeneration: () async {
          events.add('advance');
          return 13;
        },
        registerOneOff: (request) async {
          events.add('enqueue');
          requests.add(request);
        },
        registerPeriodic: (_) async {},
      );

      await service.enqueueRecoveryGeneration();

      expect(events, ['advance', 'enqueue']);
      expect(requests.single.initialDelay, const Duration(seconds: 1));
      expect(requests.single.inputData, const {
        reminderBackgroundGenerationInputKey: 13,
      });
    },
  );

  test(
    'one-off success enqueues a generation committed after its payload',
    () async {
      final requests = <ReminderBackgroundWorkRequest>[];
      final service = ReminderWorkRequestService(
        readRuntime: () async => const ReminderRuntimeSnapshot(
          requestedGeneration: 2,
          completedGeneration: 1,
          retryCount: 0,
        ),
        advanceGeneration: () async => 3,
        registerOneOff: (request) async => requests.add(request),
        registerPeriodic: (_) async {},
      );

      final result = await service.runOneOff(
        generation: 1,
        reconcile: (_) async => ReminderHeadlessRunResult.success,
      );

      expect(result, ReminderHeadlessRunResult.success);
      expect(requests.single.inputData, const {
        reminderBackgroundGenerationInputKey: 2,
      });
    },
  );

  test('one-off successor enqueue failure retries the current work', () async {
    final service = ReminderWorkRequestService(
      readRuntime: () async => const ReminderRuntimeSnapshot(
        requestedGeneration: 2,
        completedGeneration: 1,
        retryCount: 0,
      ),
      advanceGeneration: () async => 3,
      registerOneOff: (_) async => throw StateError('work manager busy'),
      registerPeriodic: (_) async {},
    );

    expect(
      await service.runOneOff(
        generation: 1,
        reconcile: (_) async => ReminderHeadlessRunResult.success,
      ),
      ReminderHeadlessRunResult.retry,
    );
  });

  test('periodic advance failure retries without enqueueing', () async {
    var enqueueCalls = 0;
    final service = ReminderWorkRequestService(
      readRuntime: () async => const ReminderRuntimeSnapshot(
        requestedGeneration: 0,
        completedGeneration: 0,
        retryCount: 0,
      ),
      advanceGeneration: () async => throw StateError('database busy'),
      registerOneOff: (_) async => enqueueCalls++,
      registerPeriodic: (_) async {},
    );

    expect(await service.runPeriodic(), ReminderHeadlessRunResult.retry);
    expect(enqueueCalls, 0);
  });

  test(
    'periodic generation overflow fails permanently without enqueueing',
    () async {
      var enqueueCalls = 0;
      final service = ReminderWorkRequestService(
        readRuntime: () async => const ReminderRuntimeSnapshot(
          requestedGeneration: reminderBackgroundMaxGeneration,
          completedGeneration: reminderBackgroundMaxGeneration,
          retryCount: 0,
        ),
        advanceGeneration: () async => throw const ReminderGenerationOverflow(),
        registerOneOff: (_) async => enqueueCalls++,
        registerPeriodic: (_) async {},
      );

      expect(await service.runPeriodic(), ReminderHeadlessRunResult.failure);
      expect(enqueueCalls, 0);
    },
  );

  test('periodic permanent database and payload errors do not retry', () async {
    for (final error in <Object>[
      UnsupportedDatabaseVersionException('future schema'),
      const FormatException('corrupt payload'),
      ArgumentError('invalid contract value'),
    ]) {
      final service = ReminderWorkRequestService(
        readRuntime: () async => const ReminderRuntimeSnapshot(
          requestedGeneration: 0,
          completedGeneration: 0,
          retryCount: 0,
        ),
        advanceGeneration: () async => throw error,
        registerOneOff: (_) async {},
        registerPeriodic: (_) async {},
      );

      expect(
        await service.runPeriodic(),
        ReminderHeadlessRunResult.failure,
        reason: error.runtimeType.toString(),
      );
    }
  });
}

final class _ShanghaiDeviceTimeSource implements DeviceTimeContextSource {
  const _ShanghaiDeviceTimeSource();

  @override
  Future<DeviceTimeContext> current() async => const DeviceTimeContext(
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
  );
}
