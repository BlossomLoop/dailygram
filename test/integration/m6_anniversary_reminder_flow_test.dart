import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_transaction_service.dart';
import 'package:dailygram/features/anniversaries/data/drift_anniversary_repository.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/reminders/application/local_notification_scheduler.dart';
import 'package:dailygram/features/reminders/application/pending_notification_target.dart';
import 'package:dailygram/features/reminders/application/reminder_reconciler.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/reminders/application/fake_local_notification_scheduler.dart';

void main() {
  test(
    'edit archive restore and delete reconcile anniversary identities safely',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database.customSelect('SELECT 1').getSingle();

      var nextId = 0;
      var writeAt = DateTime.utc(2026, 8, 13);
      final repository = DriftAnniversaryRepository(database);
      final service = AnniversaryTransactionService(
        database: database,
        repository: repository,
        lunarCalendar: const LunarCalendarAdapter(),
        nowUtc: () => writeAt,
        nextId: () => 'm6-reminder-${++nextId}',
        enqueueGeneration: (_) async {},
      );
      final scheduler = FakeLocalNotificationScheduler();
      final created = await service.create(
        AnniversarySaveRequest(
          name: '相识纪念日',
          dateSpec: AnniversaryDateSpec.gregorian(
            year: 2026,
            month: 8,
            day: 15,
            recurrence: AnniversaryRecurrence.once,
          ),
          colorToken: 'rose',
          reminders: [
            AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 9 * 60),
          ],
        ),
      );

      var nowUtc = DateTime.utc(2026, 8, 13, 1);
      final initial = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      final initialPlan = initial.planning.candidates.single;
      expect(initialPlan.owner.id, created.anniversaryId);
      expect(initialPlan.payloadVersion, 2);
      expect(
        scheduler.activeRegistrations,
        contains((initialPlan.id, initialPlan.scheduleRevision)),
      );

      writeAt = writeAt.add(const Duration(seconds: 1));
      expect(
        (await service.edit(
          created.anniversaryId,
          AnniversarySaveRequest(
            name: '相识纪念日',
            dateSpec: AnniversaryDateSpec.gregorian(
              year: 2026,
              month: 8,
              day: 15,
              recurrence: AnniversaryRecurrence.once,
            ),
            colorToken: 'rose',
            reminders: [
              AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 10 * 60),
            ],
          ),
        )).result,
        AnniversaryWriteResult.applied,
      );
      nowUtc = nowUtc.add(const Duration(minutes: 1));
      final edited = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      final editedPlan = edited.planning.candidates.single;
      expect(editedPlan.id, isNot(initialPlan.id));
      expect(
        scheduler.cancelCalls.map((request) => (request.id, request.revision)),
        contains((initialPlan.id, initialPlan.scheduleRevision)),
      );
      expect(
        scheduler.activeRegistrations,
        isNot(contains((initialPlan.id, initialPlan.scheduleRevision))),
      );
      expect(
        scheduler.activeRegistrations,
        contains((editedPlan.id, editedPlan.scheduleRevision)),
      );

      writeAt = writeAt.add(const Duration(seconds: 1));
      expect(
        (await service.archive(created.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      nowUtc = nowUtc.add(const Duration(minutes: 1));
      final archived = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      expect(archived.planning.candidates, isEmpty);
      expect(scheduler.activeRegistrations, isEmpty);

      writeAt = writeAt.add(const Duration(seconds: 1));
      expect(
        (await service.restore(created.anniversaryId)).result,
        AnniversaryWriteResult.applied,
      );
      nowUtc = nowUtc.add(const Duration(minutes: 1));
      final restored = await _reconcile(
        database: database,
        scheduler: scheduler,
        nowUtc: nowUtc,
      );
      expect(restored.planning.candidates, hasLength(1));
      expect(scheduler.activeRegistrations, hasLength(1));

      writeAt = writeAt.add(const Duration(seconds: 1));
      await service.archive(created.anniversaryId);
      writeAt = writeAt.add(const Duration(seconds: 1));
      await service.delete(created.anniversaryId);
      final target = PendingNotificationTarget(
        source: _SingleNotificationLaunchSource(
          NotificationLaunchTarget(
            ownerType: NotificationLaunchOwnerType.anniversary,
            ownerId: created.anniversaryId,
            payloadVersion: 2,
          ),
        ),
        habitLookup: (_) async => null,
        anniversaryLookup: repository.getById,
      );
      addTearDown(target.dispose);
      final outcome = target.outcomes.first;
      await target.start();
      target.setNavigationReady(true);
      expect(
        await outcome,
        const NotificationLaunchOutcome.todayWithWarning(),
        reason: '已删除纪念日的陈旧通知不得重新打开或泄露实体名称。',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

final class _SingleNotificationLaunchSource
    implements NotificationLaunchSource {
  _SingleNotificationLaunchSource(this._target);

  NotificationLaunchTarget? _target;

  @override
  Stream<void> get pendingTargetAvailable => const Stream.empty();

  @override
  Future<NotificationLaunchTarget?> takePendingTarget() async {
    final value = _target;
    _target = null;
    return value;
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
    timezoneId: 'UTC',
    platformCapacity: scheduler.reportedCapacity,
  );
  final planning = const ReminderPlanner(
    anniversaryOccurrenceService: AnniversaryOccurrenceService(
      lunarCalendar: LunarCalendarAdapter(),
    ),
  ).plan(snapshot);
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
