import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/data/drift_record_repository.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_config_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/reminders/application/fake_local_notification_scheduler.dart';

void main() {
  test(
    'v2 migration to current schema closes planning, trigger, restart, undo and deletion',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-m4-planning-',
      );
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      await File(
        'test/fixtures/database/schema_v2.sqlite',
      ).copy(databaseFile.path);
      final capturedAtUtc = DateTime.utc(2035, 8, 4, 16);
      final businessDate = BusinessDate.parse('2035-08-05');
      const habitId = 'm4-flow-habit';
      final scheduler = FakeLocalNotificationScheduler();
      var database = _open(databaseFile);
      addTearDown(() async {
        await database.close();
        if (await temporaryDirectory.exists()) {
          await temporaryDirectory.delete(recursive: true);
        }
      });

      await database.customSelect('SELECT 1').getSingle();
      expect(
        (await database.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        5,
      );
      await _seedHabit(database, habitId, businessDate, capturedAtUtc);
      final configResult = ReminderConfig.create(
        habitId: habitId,
        enabled: true,
        minuteOfDays: const [480, 1200],
        followUpCount: 0,
        followUpIntervalMinutes: 30,
      );
      await DriftReminderConfigRepository(
        database,
        nowUtc: () => capturedAtUtc,
      ).save((configResult as ReminderConfigSuccess).value);

      final initial = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: capturedAtUtc,
      );
      expect(initial.planning.candidates, hasLength(14));
      expect(initial.result.scheduled, 14);
      expect(scheduler.activeRegistrations, hasLength(14));

      final recordWrittenAt = capturedAtUtc.add(const Duration(hours: 9));
      await DriftRecordRepository(database).setValue(
        SetRecordValueCommand(
          context: RecordWriteContext(
            habitId: habitId,
            businessDate: businessDate,
            targetValueMilli: 1000,
            isRequired: true,
            timezoneId: 'Asia/Shanghai',
            utcOffsetMinutes: 480,
            writtenAtUtc: recordWrittenAt,
            writeSource: WriteSource.app,
          ),
          valueMilli: 1000,
        ),
      );
      final invalidated = await _businessDateRows(
        database,
        habitId,
        businessDate,
      );
      expect(invalidated, hasLength(2));
      expect(
        invalidated.every((row) => row.status == 'cancel_pending'),
        isTrue,
      );
      final requestedBeforeRestart = (await DriftReminderPlanningRepository(
        database,
      ).readRuntimeState()).requestedGeneration;

      await database.close();
      database = _open(databaseFile);
      final afterRestart = await DriftReminderPlanningRepository(
        database,
      ).readRuntimeState();
      expect(afterRestart.requestedGeneration, requestedBeforeRestart);
      expect(
        afterRestart.completedGeneration,
        lessThan(requestedBeforeRestart),
      );

      final restarted = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: recordWrittenAt,
      );
      expect(restarted.result.cancelled, 2);
      final currentAfterCompletion = restarted.planning.candidates
          .where((plan) => plan.businessDate == businessDate)
          .toList();
      expect(currentAfterCompletion, isEmpty);
      expect(
        scheduler.activeRegistrations.where(
          (identity) => invalidated.any(
            (row) =>
                row.id == identity.$1 && row.scheduleRevision == identity.$2,
          ),
        ),
        isEmpty,
      );

      await DriftRecordRepository(database).delete(
        DeleteRecordCommand(habitId: habitId, businessDate: businessDate),
      );
      final undoAtUtc = capturedAtUtc.add(const Duration(hours: 10));
      final undone = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: undoAtUtc,
      );
      final restoredToday = undone.planning.candidates
          .where((plan) => plan.businessDate == businessDate)
          .toList();
      expect(restoredToday, hasLength(1));
      expect(restoredToday.single.fireAtUtc, DateTime.utc(2035, 8, 5, 12));
      expect(
        scheduler.activeRegistrations.contains((
          restoredToday.single.id,
          restoredToday.single.scheduleRevision,
        )),
        isTrue,
      );

      await database.customStatement(
        "UPDATE habits SET status = 'archived', updated_at_utc = ? WHERE id = ?",
        [undoAtUtc.millisecondsSinceEpoch, habitId],
      );
      await database.customStatement('DELETE FROM habits WHERE id = ?', [
        habitId,
      ]);
      final identityToFail = scheduler.activeRegistrations.first;
      scheduler.cancelFailures[identityToFail.$1] =
          CancelResultCode.platformFailure;

      final deletionPass = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: undoAtUtc,
      );
      expect(deletionPass.snapshot.habits, isEmpty);
      expect(deletionPass.result.retryableFailures, 1);
      expect(scheduler.activeRegistrations, {identityToFail});
      final planningRepository = DriftReminderPlanningRepository(database);
      expect(
        (await planningRepository.listCancelPending()).map(
          (identity) => (identity.id, identity.revision),
        ),
        contains(identityToFail),
      );

      final retryState = await planningRepository.readRuntimeState();
      expect(
        await planningRepository.requestRetryGeneration(
          expectedGeneration: retryState.requestedGeneration,
        ),
        isTrue,
      );
      scheduler.cancelFailures.remove(identityToFail.$1);
      final retryPass = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: undoAtUtc.add(const Duration(minutes: 1)),
      );
      expect(retryPass.result.retryableFailures, 0);
      expect(scheduler.activeRegistrations, isEmpty);
      expect(await planningRepository.listCancelPending(), isEmpty);
      expect(
        await database.select(database.notificationCancellationDebts).get(),
        isEmpty,
      );
      expect(
        await (database.select(
          database.habits,
        )..where((row) => row.id.equals(habitId))).getSingleOrNull(),
        isNull,
      );

      await database.close();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'timezone change bumps the same stable ID revision and reschedules it',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-m4-timezone-',
      );
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      await File(
        'test/fixtures/database/schema_v2.sqlite',
      ).copy(databaseFile.path);
      final database = _open(databaseFile);
      addTearDown(() async {
        await database.close();
        if (await temporaryDirectory.exists()) {
          await temporaryDirectory.delete(recursive: true);
        }
      });
      final capturedAtUtc = DateTime.utc(2035, 8, 5, 10);
      final businessDate = BusinessDate.parse('2035-08-05');
      const habitId = 'm4-timezone-habit';
      final scheduler = FakeLocalNotificationScheduler();
      await database.customSelect('SELECT 1').getSingle();
      await _seedHabit(database, habitId, businessDate, capturedAtUtc);
      final config =
          ReminderConfig.create(
                habitId: habitId,
                enabled: true,
                minuteOfDays: const [1200],
                followUpCount: 0,
                followUpIntervalMinutes: 30,
              )
              as ReminderConfigSuccess;
      await DriftReminderConfigRepository(
        database,
        nowUtc: () => capturedAtUtc,
      ).save(config.value);

      final shanghai = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: capturedAtUtc,
      );
      final original = shanghai.planning.candidates.singleWhere(
        (plan) => plan.businessDate == businessDate,
      );
      expect(
        scheduler.activeRegistrations,
        contains((original.id, original.scheduleRevision)),
      );

      await database.customStatement(
        'UPDATE reminder_runtime_state '
        'SET requested_generation = requested_generation + 1 '
        'WHERE singleton_id = 1',
      );
      final newYork = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: capturedAtUtc,
        timezoneId: 'America/New_York',
      );
      final replacement = newYork.planning.candidates.singleWhere(
        (plan) => plan.id == original.id,
      );

      expect(
        replacement.scheduleRevision,
        greaterThan(original.scheduleRevision),
      );
      expect(replacement.fireAtUtc, isNot(original.fireAtUtc));
      expect(
        scheduler.activeRegistrations,
        isNot(contains((original.id, original.scheduleRevision))),
      );
      expect(
        scheduler.activeRegistrations,
        contains((replacement.id, replacement.scheduleRevision)),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'semantic changes remain monotonic when persisted clocks do not advance',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-m4-revision-',
      );
      final databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
      await File(
        'test/fixtures/database/schema_v2.sqlite',
      ).copy(databaseFile.path);
      final database = _open(databaseFile);
      addTearDown(() async {
        await database.close();
        if (await temporaryDirectory.exists()) {
          await temporaryDirectory.delete(recursive: true);
        }
      });
      final futureTimestamp = DateTime.utc(2040, 8, 5, 10);
      final businessDate = BusinessDate.parse('2040-08-05');
      const habitId = 'm4-monotonic-habit';
      final scheduler = FakeLocalNotificationScheduler();
      await database.customSelect('SELECT 1').getSingle();
      await _seedHabit(database, habitId, businessDate, futureTimestamp);
      final config =
          ReminderConfig.create(
                habitId: habitId,
                enabled: true,
                minuteOfDays: const [1200],
                followUpCount: 0,
                followUpIntervalMinutes: 30,
              )
              as ReminderConfigSuccess;
      await DriftReminderConfigRepository(
        database,
        nowUtc: () => futureTimestamp,
      ).save(config.value);

      final initial = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: futureTimestamp,
      );
      var current = initial.planning.candidates.singleWhere(
        (plan) => plan.businessDate == businessDate,
      );

      await database.customStatement(
        'UPDATE habits SET name = ?, updated_at_utc = ? WHERE id = ?',
        [
          'Renamed under clock rollback',
          futureTimestamp.millisecondsSinceEpoch,
          habitId,
        ],
      );
      final renamed = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: futureTimestamp,
      );
      final renamedPlan = renamed.planning.candidates.singleWhere(
        (plan) => plan.id == current.id,
      );
      expect(
        renamedPlan.scheduleRevision,
        greaterThan(current.scheduleRevision),
      );
      expect(
        scheduler.activeRegistrations,
        contains((renamedPlan.id, renamedPlan.scheduleRevision)),
      );
      current = renamedPlan;

      await database.customStatement(
        'UPDATE app_settings SET value_json = \'true\', updated_at_utc = 1 '
        'WHERE "key" = \'notification_privacy\'',
      );
      final private = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: futureTimestamp,
      );
      final privatePlan = private.planning.candidates.singleWhere(
        (plan) => plan.id == current.id,
      );
      expect(
        privatePlan.scheduleRevision,
        greaterThan(current.scheduleRevision),
      );
      expect(
        scheduler.activeRegistrations,
        contains((privatePlan.id, privatePlan.scheduleRevision)),
      );
      current = privatePlan;

      await database.customStatement(
        'UPDATE habit_reminder_times '
        'SET minute_of_day = 1260, updated_at_utc = ? '
        'WHERE habit_id = ?',
        [futureTimestamp.millisecondsSinceEpoch, habitId],
      );
      final retimed = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: futureTimestamp,
      );
      final retimedPlan = retimed.planning.candidates.singleWhere(
        (plan) => plan.id == current.id,
      );
      expect(
        retimedPlan.scheduleRevision,
        greaterThan(current.scheduleRevision),
      );
      expect(retimedPlan.fireAtUtc, isNot(current.fireAtUtc));
      expect(
        scheduler.activeRegistrations,
        contains((retimedPlan.id, retimedPlan.scheduleRevision)),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

AppDatabase _open(File databaseFile) =>
    AppDatabase(NativeDatabase(databaseFile, setup: configureNativeDatabase));

Future<void> _seedHabit(
  AppDatabase database,
  String habitId,
  BusinessDate startsOn,
  DateTime nowUtc,
) async {
  final now = nowUtc.millisecondsSinceEpoch;
  await database
      .into(database.habits)
      .insert(
        HabitsCompanion.insert(
          id: habitId,
          name: 'M4 flow habit',
          recordType: 'boolean',
          unit: 'done',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: 0,
          status: 'active',
          startsOn: startsOn.toString(),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
  await database
      .into(database.habitScheduleVersions)
      .insert(
        HabitScheduleVersionsCompanion.insert(
          id: '$habitId-schedule',
          habitId: habitId,
          kind: 'weekdays',
          weekdaysMask: 0x7f,
          weeklyTargetDays: 7,
          dailyTargetValueMilli: 1000,
          effectiveFrom: startsOn.toString(),
          createdAtUtc: now,
        ),
      );
}

Future<
  ({
    ReminderPlanningSnapshot snapshot,
    ReminderPlanningResult planning,
    ReminderReconcileResult result,
  })
>
_reconcile({
  required AppDatabase database,
  required FakeLocalNotificationScheduler scheduler,
  required DateTime nowUtc,
  String timezoneId = 'Asia/Shanghai',
}) async {
  final repository = DriftReminderPlanningRepository(database);
  final runtime = await repository.readRuntimeState();
  final snapshot = await DriftReminderPlanningSnapshotRepository(database).load(
    capturedAtUtc: nowUtc,
    timezoneId: timezoneId,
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
  return (snapshot: snapshot, planning: planning, result: result);
}

Future<List<ScheduledNotification>> _businessDateRows(
  AppDatabase database,
  String habitId,
  BusinessDate businessDate,
) {
  final query = database.select(database.scheduledNotifications)
    ..where(
      (row) =>
          row.ownerId.equals(habitId) &
          row.businessDate.equals(businessDate.toString()),
    );
  return query.get();
}
