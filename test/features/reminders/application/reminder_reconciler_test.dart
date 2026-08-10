import 'dart:async';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_coordination_service.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_local_notification_scheduler.dart';

void main() {
  late AppDatabase database;
  late DriftReminderPlanningRepository repository;
  late FakeLocalNotificationScheduler scheduler;
  late ReminderReconciler reconciler;
  final now = DateTime.utc(2026, 8, 3, 1);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = DriftReminderPlanningRepository(database);
    scheduler = FakeLocalNotificationScheduler();
    reconciler = ReminderReconciler(
      repository: repository,
      scheduler: scheduler,
      nowUtc: () => now,
    );
    await database.customSelect('SELECT 1').getSingle();
    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 1 '
      'WHERE singleton_id = 1',
    );
  });

  tearDown(() => database.close());

  test('schedule result rejects a missing or contradictory actual mode', () {
    expect(
      () => NotificationScheduleResult(code: ScheduleResultCode.scheduled),
      throwsArgumentError,
    );
    expect(
      () => NotificationScheduleResult(
        code: ScheduleResultCode.platformFailure,
        actualMode: NotificationScheduleMode.ordinary,
      ),
      throwsArgumentError,
    );
    expect(
      NotificationScheduleResult(
        code: ScheduleResultCode.alreadyExists,
        actualMode: NotificationScheduleMode.exact,
      ).succeeded,
      isTrue,
    );
  });

  test('planned item becomes scheduled with actual ordinary mode', () async {
    final plan = _plan('a', 10);
    await reconciler.reconcile(
      generation: 1,
      expectedCompletedGeneration: 0,
      planning: ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );

    expect(scheduler.scheduleCalls.single.id, 'a');
    final row = await _row(database, 'a');
    expect(row.status, 'scheduled');
    expect(row.scheduledMode, 'ordinary');
  });

  test('exact preference degrades to ordinary when unavailable', () async {
    scheduler.reportedCapabilities = const NotificationSchedulerCapabilities(
      runtimePermissionGranted: true,
      appNotificationsEnabled: true,
      channelEnabled: true,
      exactSchedulingAvailable: false,
    );
    final plan = _plan('a', 10);
    await reconciler.reconcile(
      generation: 1,
      expectedCompletedGeneration: 0,
      planning: ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      ),
      preferredMode: NotificationScheduleMode.exact,
    );

    expect(
      scheduler.scheduleCalls.single.preferredMode,
      NotificationScheduleMode.ordinary,
    );
    expect((await _row(database, 'a')).scheduledMode, 'ordinary');
  });

  test(
    'permission or channel block keeps candidates planned and diagnosed',
    () async {
      var generation = 1;
      for (final entry in [
        (
          const NotificationSchedulerCapabilities(
            runtimePermissionGranted: false,
            appNotificationsEnabled: true,
            channelEnabled: true,
            exactSchedulingAvailable: true,
          ),
          'permission_blocked',
        ),
        (
          const NotificationSchedulerCapabilities(
            runtimePermissionGranted: true,
            appNotificationsEnabled: true,
            channelEnabled: false,
            exactSchedulingAvailable: true,
          ),
          'channel_blocked',
        ),
        (
          const NotificationSchedulerCapabilities(
            runtimePermissionGranted: true,
            appNotificationsEnabled: false,
            channelEnabled: true,
            exactSchedulingAvailable: true,
          ),
          'permission_blocked',
        ),
        (
          const NotificationSchedulerCapabilities(
            runtimePermissionGranted: false,
            appNotificationsEnabled: false,
            channelEnabled: false,
            exactSchedulingAvailable: true,
          ),
          'permission_blocked',
        ),
      ]) {
        scheduler.reportedCapabilities = entry.$1;
        final plan = _plan('blocked-$generation', 10);
        final result = await reconciler.reconcile(
          generation: generation,
          expectedCompletedGeneration: generation - 1,
          planning: ReminderPlanningResult(
            candidates: [plan],
            withinCapacity: [plan],
          ),
          preferredMode: NotificationScheduleMode.exact,
        );
        expect((await _row(database, plan.id)).status, 'planned');
        final runtime = await database
            .select(database.reminderRuntimeState)
            .getSingle();
        expect(runtime.lastResult, 'partial');
        expect(runtime.lastErrorCode, entry.$2);
        expect(result.retryableFailures, 0);
        generation++;
        await database.customStatement(
          'UPDATE reminder_runtime_state SET requested_generation = ? '
          'WHERE singleton_id = 1',
          [generation],
        );
      }
      expect(scheduler.scheduleCalls, isEmpty);
    },
  );

  test(
    'permission loss locks and cancels an already scheduled candidate',
    () async {
      final plan = _plan('a', 10);
      final planning = ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      );
      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );
      scheduler.reportedCapabilities = const NotificationSchedulerCapabilities(
        runtimePermissionGranted: false,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: true,
      );
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );

      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect(scheduler.cancelCalls.single.id, 'a');
      expect((await _row(database, 'a')).status, 'planned');
      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.lastResult, 'partial');
      expect(runtime.lastErrorCode, 'permission_blocked');
    },
  );

  test(
    'platform capacity truncates selected sequence without reordering it',
    () async {
      scheduler.reportedCapacity = 2;
      final candidates = [_plan('a', 30), _plan('b', 10), _plan('c', 20)];
      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: candidates,
          withinCapacity: [candidates[1], candidates[2], candidates[0]],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect(scheduler.scheduleCalls.map((call) => call.id), ['b', 'c']);
      expect((await _row(database, 'a')).status, 'planned');
      expect((await _row(database, 'b')).status, 'scheduled');
      expect((await _row(database, 'c')).status, 'scheduled');
    },
  );

  test(
    'default platform budget registers 128 and preserves all 130 plans',
    () async {
      final plans = [
        for (var index = 0; index < 130; index++) _plan('p$index', index + 1),
      ];

      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: plans,
          withinCapacity: plans,
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect(scheduler.scheduleCalls.length, 128);
      expect(
        await database.select(database.scheduledNotifications).get(),
        hasLength(130),
      );
      expect((await _row(database, 'p128')).status, 'planned');
      expect((await _row(database, 'p129')).status, 'planned');
    },
  );

  test('one schedule failure does not block the remaining item', () async {
    scheduler.scheduleFailures['a'] = ScheduleResultCode.platformFailure;
    final plans = [_plan('a', 10), _plan('b', 20)];
    await reconciler.reconcile(
      generation: 1,
      expectedCompletedGeneration: 0,
      planning: ReminderPlanningResult(
        candidates: plans,
        withinCapacity: plans,
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );

    expect((await _row(database, 'a')).status, 'planned');
    expect((await _row(database, 'b')).status, 'scheduled');
    expect(scheduler.scheduleCalls.map((call) => call.id), ['a', 'b']);
    final runtime = await database
        .select(database.reminderRuntimeState)
        .getSingle();
    expect(runtime.lastErrorCode, 'reconcile_retry');
  });

  test(
    'alreadyExists confirms scheduled using the returned actual mode',
    () async {
      scheduler.scheduleFailures['a'] = ScheduleResultCode.alreadyExists;
      scheduler.scheduleActualModes['a'] = NotificationScheduleMode.ordinary;
      final plan = _plan('a', 10);

      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.exact,
      );

      final row = await _row(database, 'a');
      expect(row.status, 'scheduled');
      expect(row.scheduledMode, 'ordinary');
    },
  );

  test(
    'payloadRejected becomes terminal payload_invalid and is not retried',
    () async {
      scheduler.scheduleFailures['a'] = ScheduleResultCode.payloadRejected;
      final plan = _plan('a', 10);
      final planning = ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      );

      final result = await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );
      var runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.lastResult, 'partial');
      expect(runtime.lastErrorCode, 'payload_invalid');
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );

      final row = await _row(database, 'a');
      expect(row.status, 'suppressed');
      expect(row.terminalReason, 'payload_invalid');
      expect(scheduler.scheduleCalls, hasLength(1));
      expect(result.retryableFailures, 0);
      runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.lastResult, 'success');
      expect(runtime.lastErrorCode, isNull);
    },
  );

  test(
    'capacityExceeded stays planned and increments capacity waiting',
    () async {
      scheduler.scheduleFailures['a'] = ScheduleResultCode.capacityExceeded;
      final plan = _plan('a', 10);

      final result = await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect((await _row(database, 'a')).status, 'planned');
      final runtime = await database
          .select(database.reminderRuntimeState)
          .getSingle();
      expect(runtime.capacityWaitingCount, 1);
      expect(runtime.lastResult, 'partial');
      expect(runtime.lastErrorCode, 'capacity_waiting');
      expect(result.retryableFailures, 0);
    },
  );

  for (final resultCode in [
    ScheduleResultCode.permissionBlocked,
    ScheduleResultCode.channelBlocked,
  ]) {
    test(
      '$resultCode keeps planned and cancels existing scheduled rows',
      () async {
        final existing = _plan('existing', 20);
        await reconciler.reconcile(
          generation: 1,
          expectedCompletedGeneration: 0,
          planning: ReminderPlanningResult(
            candidates: [existing],
            withinCapacity: [existing],
          ),
          preferredMode: NotificationScheduleMode.ordinary,
        );
        await database.customStatement(
          'UPDATE reminder_runtime_state SET requested_generation = 2 '
          'WHERE singleton_id = 1',
        );
        final blocked = _plan('blocked', 10);
        scheduler.scheduleFailures['blocked'] = resultCode;

        final result = await reconciler.reconcile(
          generation: 2,
          expectedCompletedGeneration: 1,
          planning: ReminderPlanningResult(
            candidates: [blocked, existing],
            withinCapacity: [blocked, existing],
          ),
          preferredMode: NotificationScheduleMode.ordinary,
        );

        expect((await _row(database, 'blocked')).status, 'planned');
        expect((await _row(database, 'existing')).status, 'planned');
        expect(
          scheduler.cancelCalls.map((call) => call.id),
          contains('existing'),
        );
        expect(result.retryableFailures, 0);
        final runtime = await database
            .select(database.reminderRuntimeState)
            .getSingle();
        expect(runtime.lastResult, 'partial');
        expect(
          runtime.lastErrorCode,
          resultCode == ScheduleResultCode.permissionBlocked
              ? 'permission_blocked'
              : 'channel_blocked',
        );
      },
    );
  }

  test(
    'same revision drift does not reschedule while a higher revision does',
    () async {
      final original = _plan('a', 10);
      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [original],
          withinCapacity: [original],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      final sameRevisionDrift = _plan('a', 20);
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: ReminderPlanningResult(
          candidates: [sameRevisionDrift],
          withinCapacity: [sameRevisionDrift],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      expect((await _row(database, 'a')).status, 'cancelled');
      expect(scheduler.scheduleCalls, hasLength(1));

      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 3 '
        'WHERE singleton_id = 1',
      );
      final nextRevision = _plan('a', 20, revision: 2);
      await reconciler.reconcile(
        generation: 3,
        expectedCompletedGeneration: 2,
        planning: ReminderPlanningResult(
          candidates: [nextRevision],
          withinCapacity: [nextRevision],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect((await _row(database, 'a')).status, 'scheduled');
      expect((await _row(database, 'a')).scheduleRevision, 2);
      expect(scheduler.scheduleCalls, hasLength(2));
    },
  );

  test('a thrown platform failure does not block the remaining item', () async {
    scheduler.scheduleThrows.add('a');
    final plans = [_plan('a', 10), _plan('b', 20)];

    await reconciler.reconcile(
      generation: 1,
      expectedCompletedGeneration: 0,
      planning: ReminderPlanningResult(
        candidates: plans,
        withinCapacity: plans,
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );

    expect((await _row(database, 'a')).status, 'planned');
    expect((await _row(database, 'b')).status, 'scheduled');
  });

  test('cancel failure remains pending and a later pass retries', () async {
    final plan = _plan('a', 10);
    await reconciler.reconcile(
      generation: 1,
      expectedCompletedGeneration: 0,
      planning: ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );
    await database.customStatement(
      "UPDATE scheduled_notifications SET status = 'cancel_pending' WHERE id = 'a'",
    );
    scheduler.cancelFailures['a'] = CancelResultCode.platformFailure;

    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 2 '
      'WHERE singleton_id = 1',
    );
    await reconciler.reconcile(
      generation: 2,
      expectedCompletedGeneration: 1,
      planning: ReminderPlanningResult(
        candidates: const [],
        withinCapacity: const [],
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );
    expect((await _row(database, 'a')).status, 'cancel_pending');

    scheduler.cancelFailures.clear();
    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 3 '
      'WHERE singleton_id = 1',
    );
    await reconciler.reconcile(
      generation: 3,
      expectedCompletedGeneration: 2,
      planning: ReminderPlanningResult(
        candidates: const [],
        withinCapacity: const [],
      ),
      preferredMode: NotificationScheduleMode.ordinary,
    );
    expect((await _row(database, 'a')).status, 'cancelled');
    expect(scheduler.cancelCalls.length, 2);
  });

  test(
    'a later coordination retries settled cancel_pending only once',
    () async {
      final plan = _plan('a', 10);
      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await database.customStatement(
        "UPDATE scheduled_notifications SET status = 'cancel_pending' "
        "WHERE id = 'a'",
      );
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      scheduler.cancelFailures['a'] = CancelResultCode.platformFailure;
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: ReminderPlanningResult(
          candidates: const [],
          withinCapacity: const [],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      scheduler.cancelCalls.clear();
      var planningCalls = 0;
      final service = ReminderCoordinationService(
        repository: repository,
        reconciler: reconciler,
        plan: (_) async {
          planningCalls++;
          return ReminderPlanningResult(
            candidates: const [],
            withinCapacity: const [],
          );
        },
        preferredMode: () async => NotificationScheduleMode.ordinary,
      );

      await service.coordinate();

      expect(scheduler.cancelCalls, hasLength(1));
      expect(planningCalls, 1);
      expect((await _row(database, 'a')).status, 'cancel_pending');
    },
  );

  test(
    'registration confirmation failure is repaired idempotently next pass',
    () async {
      final failing = _FailOnceMarkScheduledRepository(repository);
      final retryingReconciler = ReminderReconciler(
        repository: failing,
        scheduler: scheduler,
        nowUtc: () => now,
      );
      final plan = _plan('a', 10);
      final planning = ReminderPlanningResult(
        candidates: [plan],
        withinCapacity: [plan],
      );

      await retryingReconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );
      expect((await _row(database, 'a')).status, 'planned');
      final afterCompensation = await repository.readRuntimeState();
      expect(afterCompensation.requestedGeneration, 2);
      expect(afterCompensation.completedGeneration, 0);
      await retryingReconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );
      expect((await _row(database, 'a')).status, 'scheduled');
      expect(scheduler.scheduleCalls.map((call) => (call.id, call.revision)), [
        ('a', 1),
        ('a', 1),
      ]);
    },
  );

  for (final compensationCase in ['markCancelled', 'debt']) {
    test(
      '$compensationCase repository failure prevents generation completion',
      () async {
        final failing = _FailOnceMarkScheduledRepository(
          repository,
          throwMarkCancelled: compensationCase == 'markCancelled',
          throwDebt: compensationCase == 'debt',
        );
        final guardedReconciler = ReminderReconciler(
          repository: failing,
          scheduler: scheduler,
          nowUtc: () => now,
        );
        if (compensationCase == 'debt') {
          scheduler.cancelFailures['compensation-error'] =
              CancelResultCode.platformFailure;
        }
        final plan = _plan('compensation-error', 10);

        await expectLater(
          guardedReconciler.reconcile(
            generation: 1,
            expectedCompletedGeneration: 0,
            planning: ReminderPlanningResult(
              candidates: [plan],
              withinCapacity: [plan],
            ),
            preferredMode: NotificationScheduleMode.ordinary,
          ),
          throwsStateError,
        );

        final state = await repository.readRuntimeState();
        expect(
          state.requestedGeneration,
          compensationCase == 'markCancelled' ? 2 : 1,
        );
        expect(state.completedGeneration, 0);
        if (compensationCase == 'markCancelled') {
          expect(
            (await repository.listCancelPending()).map(
              (item) => (item.id, item.revision),
            ),
            [('compensation-error', 1)],
          );
        }
      },
    );
  }

  test(
    'same revision drift stays closed after registration confirmation fails',
    () async {
      final failing = _FailOnceMarkScheduledRepository(repository);
      final retryingReconciler = ReminderReconciler(
        repository: failing,
        scheduler: scheduler,
        nowUtc: () => now,
      );
      final original = _plan('planned-drift', 10);
      await retryingReconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [original],
          withinCapacity: [original],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      expect((await _row(database, original.id)).status, 'planned');

      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      final changed = _plan('planned-drift', 20);
      await retryingReconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: ReminderPlanningResult(
          candidates: [changed],
          withinCapacity: [changed],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect(scheduler.scheduleCalls, hasLength(1));
      expect(
        (await _row(database, original.id)).fireAtUtc,
        original.fireAtUtc.millisecondsSinceEpoch,
      );
    },
  );

  test(
    'stale registration is cancelled after gen2 suppresses its projection',
    () async {
      final scheduleStarted = Completer<void>();
      final releaseSchedule = Completer<void>();
      scheduler.onSchedule = (_) async {
        scheduleStarted.complete();
        await releaseSchedule.future;
      };
      final stale = _plan('orphan', 10);
      final staleFuture = reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [stale],
          withinCapacity: [stale],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await scheduleStarted.future;
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: const [],
          withinCapacity: const [],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      releaseSchedule.complete();
      await staleFuture;

      expect(scheduler.cancelCalls.map((call) => (call.id, call.revision)), [
        ('orphan', 1),
      ]);
      expect(scheduler.activeRegistrations, isEmpty);
      expect((await _row(database, 'orphan')).status, isNot('scheduled'));
    },
  );

  test(
    'failed stale-registration cancel is persisted for a new retry generation',
    () async {
      final scheduleStarted = Completer<void>();
      final releaseSchedule = Completer<void>();
      scheduler.onSchedule = (_) async {
        scheduleStarted.complete();
        await releaseSchedule.future;
      };
      scheduler.cancelFailures['orphan-retry'] =
          CancelResultCode.platformFailure;
      final stale = _plan('orphan-retry', 10);
      final staleFuture = reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [stale],
          withinCapacity: [stale],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await scheduleStarted.future;
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: const [],
          withinCapacity: const [],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      releaseSchedule.complete();
      await staleFuture;

      expect((await _row(database, stale.id)).status, 'suppressed');
      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('orphan-retry', 1)],
      );
      final state = await repository.readRuntimeState();
      expect(state.completedGeneration, 2);
      expect(state.requestedGeneration, 3);
      expect(scheduler.activeRegistrations, {('orphan-retry', 1)});
    },
  );

  test(
    'rev1 cancellation debt survives while rev2 remains current and scheduled',
    () async {
      final scheduleStarted = Completer<void>();
      final releaseSchedule = Completer<void>();
      scheduler.onSchedule = (request) async {
        if (request.revision == 1) {
          scheduleStarted.complete();
          await releaseSchedule.future;
        }
      };
      scheduler.cancelFailures['shared-id'] = CancelResultCode.platformFailure;
      final revision1 = _plan('shared-id', 10);
      final revision1Future = reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [revision1],
          withinCapacity: [revision1],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await scheduleStarted.future;
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      final revision2 = _plan('shared-id', 20, revision: 2);
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [revision2],
          withinCapacity: [revision2],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      releaseSchedule.complete();
      await revision1Future;

      final current = await _row(database, 'shared-id');
      expect(current.scheduleRevision, 2);
      expect(current.status, 'scheduled');
      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('shared-id', 1)],
      );
      var state = await repository.readRuntimeState();
      expect(state.completedGeneration, 2);
      expect(state.requestedGeneration, 3);

      scheduler.cancelFailures.clear();
      scheduler.onSchedule = null;
      await reconciler.reconcile(
        generation: 3,
        expectedCompletedGeneration: 2,
        planning: ReminderPlanningResult(
          candidates: [revision2],
          withinCapacity: [revision2],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      expect(await repository.listCancelPending(), isEmpty);
      final retained = await _row(database, 'shared-id');
      expect(retained.scheduleRevision, 2);
      expect(retained.status, 'scheduled');
      expect(scheduler.activeRegistrations, {('shared-id', 2)});
      state = await repository.readRuntimeState();
      expect(state.completedGeneration, 3);
      expect(state.retryCount, 0);
    },
  );

  test(
    'stale gen1 does not cancel the identical registration confirmed by gen2',
    () async {
      final firstScheduleStarted = Completer<void>();
      final releaseFirstSchedule = Completer<void>();
      var scheduleOrdinal = 0;
      scheduler.onSchedule = (_) async {
        scheduleOrdinal++;
        if (scheduleOrdinal == 1) {
          firstScheduleStarted.complete();
          await releaseFirstSchedule.future;
        }
      };
      final plan = _plan('same-identity', 10);
      final generation1 = reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await firstScheduleStarted.future;
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      releaseFirstSchedule.complete();
      await generation1;

      expect(scheduler.cancelCalls, isEmpty);
      expect(scheduler.activeRegistrations, {('same-identity', 1)});
      final current = await _row(database, plan.id);
      expect(current.status, 'scheduled');
      expect(current.scheduleRevision, 1);
      final state = await repository.readRuntimeState();
      expect(state.requestedGeneration, 2);
      expect(state.completedGeneration, 2);
    },
  );

  test(
    'completed newer generation rejects stale mode migration without writes',
    () async {
      final plan = _plan('stale-mode', 10);
      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 1,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );

      await reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.exact,
      );

      final current = await _row(database, plan.id);
      expect(current.status, 'scheduled');
      expect(current.scheduledMode, 'ordinary');
      expect(scheduler.cancelCalls, isEmpty);
      final state = await repository.readRuntimeState();
      expect(state.requestedGeneration, 2);
      expect(state.completedGeneration, 2);
    },
  );

  test(
    'mode-mismatched stale registration survives failed compensation and replans',
    () async {
      final firstScheduleStarted = Completer<void>();
      final releaseFirstSchedule = Completer<void>();
      var scheduleOrdinal = 0;
      scheduler.onSchedule = (_) async {
        scheduleOrdinal++;
        if (scheduleOrdinal == 1) {
          firstScheduleStarted.complete();
          await releaseFirstSchedule.future;
        }
      };
      final plan = _plan('mode-race', 10);
      final generation1 = reconciler.reconcile(
        generation: 1,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.ordinary,
      );
      await firstScheduleStarted.future;
      await database.customStatement(
        'UPDATE reminder_runtime_state SET requested_generation = 2 '
        'WHERE singleton_id = 1',
      );
      await reconciler.reconcile(
        generation: 2,
        expectedCompletedGeneration: 0,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.exact,
      );

      scheduler.cancelFailures[plan.id] = CancelResultCode.platformFailure;
      releaseFirstSchedule.complete();
      await generation1;

      expect(scheduler.activeRegistrationModes, {
        ('mode-race', 1): NotificationScheduleMode.ordinary,
      });
      expect((await _row(database, plan.id)).status, 'cancel_pending');
      expect(
        (await repository.listCancelPending()).map(
          (item) => (item.id, item.revision),
        ),
        [('mode-race', 1)],
      );
      var state = await repository.readRuntimeState();
      expect(state.requestedGeneration, 3);
      expect(state.completedGeneration, 2);

      scheduler.onSchedule = null;
      scheduler.cancelFailures.clear();
      await reconciler.reconcile(
        generation: 3,
        expectedCompletedGeneration: 2,
        planning: ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        ),
        preferredMode: NotificationScheduleMode.exact,
      );

      final current = await _row(database, plan.id);
      expect(current.status, 'scheduled');
      expect(current.scheduledMode, 'exact');
      expect(scheduler.activeRegistrationModes, {
        ('mode-race', 1): NotificationScheduleMode.exact,
      });
      expect(await repository.listCancelPending(), isEmpty);
      state = await repository.readRuntimeState();
      expect(state.requestedGeneration, 3);
      expect(state.completedGeneration, 3);
      expect(state.retryCount, 0);
    },
  );

  test(
    'coordination catches a generation advanced during scheduling',
    () async {
      final plan = _plan('a', 10);
      var planningCalls = 0;
      var advanced = false;
      scheduler.onSchedule = (_) async {
        if (!advanced) {
          advanced = true;
          await database.customStatement(
            'UPDATE reminder_runtime_state SET requested_generation = 2 '
            'WHERE singleton_id = 1',
          );
        }
      };
      final service = ReminderCoordinationService(
        repository: repository,
        reconciler: reconciler,
        plan: (capacity) async {
          planningCalls++;
          return ReminderPlanningResult(
            candidates: [plan],
            withinCapacity: [plan],
          );
        },
        preferredMode: () async => NotificationScheduleMode.ordinary,
      );

      await service.coordinate();

      final state = await repository.readRuntimeState();
      expect(state.completedGeneration, 3);
      expect(state.requestedGeneration, 3);
      expect(planningCalls, 2);
      expect(scheduler.scheduleCalls.length, 2);
      expect(scheduler.cancelCalls.length, 1);
      expect(scheduler.activeRegistrations, {('a', 1)});
    },
  );

  test(
    'already completed generation produces zero platform and DB writes',
    () async {
      await database.customStatement(
        'UPDATE reminder_runtime_state SET completed_generation = 1 '
        'WHERE singleton_id = 1',
      );
      var planningCalls = 0;
      final service = ReminderCoordinationService(
        repository: repository,
        reconciler: reconciler,
        plan: (_) async {
          planningCalls++;
          return ReminderPlanningResult(
            candidates: const [],
            withinCapacity: const [],
          );
        },
        preferredMode: () async => NotificationScheduleMode.ordinary,
      );

      await service.coordinate();

      expect(planningCalls, 0);
      expect(scheduler.scheduleCalls, isEmpty);
      expect(scheduler.cancelCalls, isEmpty);
    },
  );

  test('concurrent coordination never loses the latest generation', () async {
    final plan = _plan('a', 10);
    var advanced = false;
    final service = ReminderCoordinationService(
      repository: repository,
      reconciler: reconciler,
      plan: (_) async {
        if (!advanced) {
          advanced = true;
          await database.customStatement(
            'UPDATE reminder_runtime_state SET requested_generation = 3 '
            'WHERE singleton_id = 1',
          );
        }
        return ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        );
      },
      preferredMode: () async => NotificationScheduleMode.ordinary,
    );

    await Future.wait([service.coordinate(), service.coordinate()]);

    final state = await repository.readRuntimeState();
    expect(state.requestedGeneration, 3);
    expect(state.completedGeneration, 3);
  });

  test('stale gen1 cannot project or register after gen2 completes', () async {
    final planStarted = Completer<void>();
    final releasePlan = Completer<void>();
    final stalePlan = _plan('stale', 10);
    final serviceA = ReminderCoordinationService(
      repository: repository,
      reconciler: reconciler,
      plan: (_) async {
        planStarted.complete();
        await releasePlan.future;
        return ReminderPlanningResult(
          candidates: [stalePlan],
          withinCapacity: [stalePlan],
        );
      },
      preferredMode: () async => NotificationScheduleMode.ordinary,
    );
    final futureA = serviceA.coordinate();
    await planStarted.future;
    await database.customStatement(
      'UPDATE reminder_runtime_state SET requested_generation = 2 '
      'WHERE singleton_id = 1',
    );
    final serviceB = ReminderCoordinationService(
      repository: repository,
      reconciler: reconciler,
      plan: (_) async => ReminderPlanningResult(
        candidates: const [],
        withinCapacity: const [],
      ),
      preferredMode: () async => NotificationScheduleMode.ordinary,
    );

    await serviceB.coordinate();
    releasePlan.complete();
    await futureA;

    expect(
      await database.select(database.scheduledNotifications).get(),
      isEmpty,
    );
    expect(scheduler.scheduleCalls, isEmpty);
    final state = await repository.readRuntimeState();
    expect(state.requestedGeneration, 2);
    expect(state.completedGeneration, 2);
  });

  test(
    'same generation concurrent coordination converges with strict CAS',
    () async {
      var arrivals = 0;
      final bothPlanned = Completer<void>();
      final plan = _plan('same-generation', 10);
      Future<ReminderPlanningResult> coordinatedPlan(int _) async {
        arrivals++;
        if (arrivals == 2) {
          bothPlanned.complete();
        }
        await bothPlanned.future;
        return ReminderPlanningResult(
          candidates: [plan],
          withinCapacity: [plan],
        );
      }

      final services = [
        for (var index = 0; index < 2; index++)
          ReminderCoordinationService(
            repository: repository,
            reconciler: reconciler,
            plan: coordinatedPlan,
            preferredMode: () async => NotificationScheduleMode.ordinary,
          ),
      ];
      await Future.wait([for (final service in services) service.coordinate()]);

      final state = await repository.readRuntimeState();
      expect(state.requestedGeneration, 1);
      expect(state.completedGeneration, 1);
      expect((await _row(database, 'same-generation')).status, 'scheduled');
      expect(scheduler.scheduleCalls.length, inInclusiveRange(1, 2));
      expect(scheduler.activeRegistrations, {('same-generation', 1)});
    },
  );
}

Future<ScheduledNotification> _row(AppDatabase database, String id) =>
    (database.select(
      database.scheduledNotifications,
    )..where((row) => row.id.equals(id))).getSingle();

final class _FailOnceMarkScheduledRepository
    implements ReminderPlanningRepository {
  _FailOnceMarkScheduledRepository(
    this.delegate, {
    this.throwMarkCancelled = false,
    this.throwDebt = false,
  });
  final ReminderPlanningRepository delegate;
  final bool throwMarkCancelled;
  final bool throwDebt;
  bool _failed = false;

  @override
  Future<ReminderRuntimeSnapshot> readRuntimeState() =>
      delegate.readRuntimeState();

  @override
  Future<List<ReminderProjectionIdentity>> listCancelPending() =>
      delegate.listCancelPending();

  @override
  Future<PreparedReminderPlans> preparePlans({
    required List<ReminderPlan> candidates,
    required Set<String> selectedIds,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    NotificationScheduleMode? expectedMode,
  }) => delegate.preparePlans(
    candidates: candidates,
    selectedIds: selectedIds,
    processedGeneration: processedGeneration,
    expectedCompletedGeneration: expectedCompletedGeneration,
    nowUtc: nowUtc,
    expectedMode: expectedMode,
  );

  @override
  Future<bool> requestRetryGeneration({required int expectedGeneration}) =>
      delegate.requestRetryGeneration(expectedGeneration: expectedGeneration);

  @override
  Future<bool> markCancelled({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) {
    if (throwMarkCancelled) {
      throw StateError('Injected cancellation completion failure.');
    }
    return delegate.markCancelled(id: id, revision: revision, nowUtc: nowUtc);
  }

  @override
  Future<bool> markScheduled({
    required String id,
    required int revision,
    required NotificationScheduleMode mode,
    required int processedGeneration,
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
  }) async {
    if (!_failed) {
      _failed = true;
      throw StateError('Injected database confirmation failure.');
    }
    return delegate.markScheduled(
      id: id,
      revision: revision,
      mode: mode,
      processedGeneration: processedGeneration,
      expectedCompletedGeneration: expectedCompletedGeneration,
      nowUtc: nowUtc,
    );
  }

  @override
  Future<bool> markRegistrationCancellationPending({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) {
    if (throwDebt) {
      throw StateError('Injected cancellation debt failure.');
    }
    return delegate.markRegistrationCancellationPending(
      id: id,
      revision: revision,
      nowUtc: nowUtc,
    );
  }

  @override
  Future<bool> isScheduledPlanConfirmed({
    required ReminderPlan plan,
    required NotificationScheduleMode mode,
  }) => delegate.isScheduledPlanConfirmed(plan: plan, mode: mode);

  @override
  Future<void> suppressExpiredPlanned(DateTime nowUtc) =>
      delegate.suppressExpiredPlanned(nowUtc);

  @override
  Future<void> cleanupTerminal({
    required DateTime nowUtc,
    required Duration retention,
  }) => delegate.cleanupTerminal(nowUtc: nowUtc, retention: retention);

  @override
  Future<bool> completeGeneration(
    int generation, {
    required int expectedCompletedGeneration,
    required DateTime nowUtc,
    ReminderReconcileStatus result = ReminderReconcileStatus.success,
    String? errorCode,
    int capacityWaiting = 0,
  }) => delegate.completeGeneration(
    generation,
    expectedCompletedGeneration: expectedCompletedGeneration,
    nowUtc: nowUtc,
    result: result,
    errorCode: errorCode,
    capacityWaiting: capacityWaiting,
  );

  @override
  Future<bool> markFired({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) => delegate.markFired(id: id, revision: revision, nowUtc: nowUtc);

  @override
  Future<bool> markSuppressed({
    required String id,
    required int revision,
    required String reason,
    required DateTime nowUtc,
  }) => delegate.markSuppressed(
    id: id,
    revision: revision,
    reason: reason,
    nowUtc: nowUtc,
  );

  @override
  Future<bool> markPlannedPayloadInvalid({
    required String id,
    required int revision,
    required DateTime nowUtc,
  }) => delegate.markPlannedPayloadInvalid(
    id: id,
    revision: revision,
    nowUtc: nowUtc,
  );
}

ReminderPlan _plan(String id, int minuteOffset, {int revision = 1}) {
  final fire = DateTime.utc(2026, 8, 3, 1).add(Duration(minutes: minuteOffset));
  return ReminderPlan(
    id: id,
    habitId: 'habit-$id',
    sourceTimeId: 'time-$id',
    businessDate: BusinessDate(2026, 8, 3),
    fireAtUtc: fire,
    expiresAtUtc: fire.add(const Duration(hours: 2)),
    kind: ReminderKind.primary,
    sequence: 0,
    scheduleRevision: revision,
    payloadVersion: 1,
    payloadJson:
        '{"id":"$id","habit_id":"habit-$id","habit_name":"H",'
        '"kind":"primary","business_date":"2026-08-03",'
        '"payload_version":1,"schedule_revision":$revision}',
  );
}
