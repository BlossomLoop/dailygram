import 'dart:async';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:dailygram/core/settings/drift_app_settings_repository.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/habit_commands.dart';
import 'package:dailygram/features/habits/application/habit_transaction_service.dart';
import 'package:dailygram/features/habits/data/drift_habit_repository.dart';
import 'package:dailygram/features/habits/data/drift_pause_repository.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/data/drift_schedule_repository.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/application/reminder_form_draft.dart';
import 'package:dailygram/features/reminders/application/reminder_lifecycle_coordinator.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/application/reminder_settings_controller.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/reminders/application/fake_local_notification_scheduler.dart';

void main() {
  test(
    'file database closes permission recovery, completion, undo and deleted notification target',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dailygram-m4-user-flow-',
      );
      final databaseFile = File('${directory.path}/dailygram.sqlite');
      final database = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      addTearDown(() async {
        await database.close();
        if (directory.existsSync()) {
          await directory.delete(recursive: true);
        }
      });

      final businessDate = BusinessDate.parse('2035-08-05');
      var nowUtc = DateTime.utc(2035, 8, 5, 0, 30);
      final ids = _IdSequence();
      final graph = _Graph(
        database,
        businessDate: businessDate,
        nowUtc: () => nowUtc,
        nextId: ids.next,
      );
      final reminderDraft =
          ReminderFormDraft.defaults(followUpDefault: FollowUpDefault.defaults)
              .confirmFirstTime(480)
              .addTime(1200)
              .setFollowUp(count: 0, intervalMinutes: 30);

      final created = await graph.transactions.createHabit(
        CreateHabitRequest(
          name: 'M4 user flow',
          recordType: RecordType.boolean,
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          startsOn: businessDate,
          initialSchedule: const WeekdaysScheduleDraft(
            weekdaysMask: 0x7f,
            dailyTargetValueMilli: 1000,
          ),
          reminder: reminderDraft,
        ),
      );
      const habitId = 'entity-1';
      expect(created.shouldRequestNotificationPermission, isTrue);
      expect(
        (await graph.reminders.load(habitId)).enabled,
        isTrue,
        reason: '拒绝通知权限不能回滚用户已保存的提醒配置。',
      );

      final scheduler = FakeLocalNotificationScheduler(
        reportedCapabilities: const NotificationSchedulerCapabilities(
          runtimePermissionGranted: false,
          appNotificationsEnabled: false,
          channelEnabled: true,
          exactSchedulingAvailable: false,
        ),
      );
      final denied = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      expect(denied.result.scheduled, 0);
      expect(scheduler.activeRegistrations, isEmpty);

      var capabilities = const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.denied,
        appNotificationsEnabled: false,
        channelEnabled: true,
        exactSchedulingAvailable: false,
      );
      final enqueuedGenerations = <int>[];
      final planningRepository = DriftReminderPlanningRepository(database);
      final lifecycle = ReminderLifecycleCoordinator(
        readCapabilities: () async => capabilities,
        advanceGeneration: planningRepository.advanceSystemGeneration,
        enqueueGeneration: (generation) async {
          enqueuedGenerations.add(generation);
        },
      );
      await lifecycle.onResumed();
      capabilities = const ReminderPlatformCapabilities(
        permissionStatus: ReminderPermissionStatus.allowed,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: true,
      );
      scheduler.reportedCapabilities = const NotificationSchedulerCapabilities(
        runtimePermissionGranted: true,
        appNotificationsEnabled: true,
        channelEnabled: true,
        exactSchedulingAvailable: true,
      );
      nowUtc = DateTime.utc(2035, 8, 5, 1);
      await lifecycle.onResumed();
      expect(enqueuedGenerations, hasLength(1));
      expect(
        enqueuedGenerations.single,
        (await planningRepository.readRuntimeState()).requestedGeneration,
      );

      final recovered = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      expect(recovered.result.scheduled, greaterThan(0));
      expect(
        scheduler.scheduleCalls.every(
          (request) => request.fireAtUtc.isAfter(nowUtc),
        ),
        isTrue,
        reason: '权限恢复后不得补发已经过去的提醒。',
      );
      final recoveredToday = recovered.planning.candidates
          .where((plan) => plan.businessDate == businessDate)
          .toList(growable: false);
      expect(recoveredToday, hasLength(1));
      expect(recoveredToday.single.fireAtUtc, DateTime.utc(2035, 8, 5, 12));

      nowUtc = DateTime.utc(2035, 8, 5, 2);
      await graph.transactions.recordToday(
        const TodayRecordRequest(
          habitId: habitId,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          writeSource: WriteSource.app,
          action: TodayToggleValue(
            operationId: '00000000-0000-4000-8000-000000000041',
          ),
        ),
      );
      final completed = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      expect(completed.result.cancelled, greaterThan(0));
      expect(
        scheduler.activeRegistrations.contains((
          recoveredToday.single.id,
          recoveredToday.single.scheduleRevision,
        )),
        isFalse,
      );

      await graph.records.delete(
        DeleteRecordCommand(habitId: habitId, businessDate: businessDate),
      );
      nowUtc = DateTime.utc(2035, 8, 5, 2, 30);
      final undone = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      final restoredToday = undone.planning.candidates
          .where((plan) => plan.businessDate == businessDate)
          .single;
      expect(restoredToday.fireAtUtc, DateTime.utc(2035, 8, 5, 12));
      expect(
        scheduler.activeRegistrations,
        contains((restoredToday.id, restoredToday.scheduleRevision)),
      );

      await graph.transactions.archiveHabit(
        const ArchiveHabitRequest(habitId: habitId),
      );
      await graph.transactions.deleteHabit(
        const DeleteHabitRequest(habitId: habitId),
      );
      final source = _SingleNotificationLaunchSource(
        const NotificationLaunchTarget(
          ownerType: NotificationLaunchOwnerType.habit,
          ownerId: habitId,
          payloadVersion: 1,
        ),
      );
      final target = PendingNotificationTarget(
        source: source,
        habitLookup: graph.habits.getById,
        anniversaryLookup: (_) async => null,
      );
      addTearDown(target.dispose);
      final outcome = target.outcomes.first;
      await target.start();
      target.setNavigationReady(true);
      expect(
        await outcome,
        const NotificationLaunchOutcome.todayWithWarning(),
        reason: '冷启动通知指向已删除习惯时只能安全回到今天页。',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

final class _Graph {
  _Graph(
    AppDatabase database, {
    required BusinessDate businessDate,
    required DateTime Function() nowUtc,
    required String Function() nextId,
  }) : habits = DriftHabitRepository(database),
       records = DriftRecordRepository(database),
       reminders = DriftReminderConfigRepository(database, nowUtc: nowUtc),
       transactions = HabitTransactionService(
         database: database,
         settingsRepository: DriftAppSettingsRepository(database),
         reminderConfigRepository: DriftReminderConfigRepository(
           database,
           nowUtc: nowUtc,
         ),
         habitRepository: DriftHabitRepository(database),
         pauseRepository: DriftPauseRepository(database),
         scheduleRepository: DriftScheduleRepository(database),
         recordRepository: DriftRecordRepository(database),
         nowUtc: nowUtc,
         currentBusinessDate: () => businessDate,
         nextId: nextId,
       );

  final DriftHabitRepository habits;
  final DriftRecordRepository records;
  final DriftReminderConfigRepository reminders;
  final HabitTransactionService transactions;
}

final class _IdSequence {
  var _value = 0;

  String next() => 'entity-${++_value}';
}

final class _SingleNotificationLaunchSource
    implements NotificationLaunchSource {
  _SingleNotificationLaunchSource(this._target);

  NotificationLaunchTarget? _target;

  @override
  Stream<void> get pendingTargetAvailable => const Stream.empty();

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async {
    final target = _target;
    _target = null;
    return target;
  }
}

Future<({ReminderPlanningResult planning, ReminderReconcileResult result})>
_reconcile({
  required AppDatabase database,
  required FakeLocalNotificationScheduler scheduler,
  required DateTime nowUtc,
}) async {
  final repository = DriftReminderPlanningRepository(database);
  final runtime = await repository.readRuntimeState();
  final snapshot = await DriftReminderPlanningSnapshotRepository(database).load(
    capturedAtUtc: nowUtc,
    timezoneId: 'Asia/Shanghai',
    platformCapacity: scheduler.reportedCapacity,
  );
  final planning = const ReminderPlanner().plan(snapshot);
  final result =
      await ReminderReconciler(
        repository: repository,
        scheduler: scheduler,
        nowUtc: () => nowUtc,
      ).reconcile(
        generation: runtime.requestedGeneration,
        expectedCompletedGeneration: runtime.completedGeneration,
        planning: planning,
        preferredMode: NotificationScheduleMode.ordinary,
      );
  return (planning: planning, result: result);
}
