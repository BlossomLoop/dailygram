import 'dart:io';

import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_repository.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const habitCount = 500;
  const expectedCandidates = 21000;
  final capturedAtUtc = DateTime.utc(2026, 8, 2, 16);
  late ReminderPlanningSnapshot snapshot;
  late ReminderPlanningResult planning;

  setUpAll(() {
    snapshot = _buildSnapshot(
      habitCount: habitCount,
      capturedAtUtc: capturedAtUtc,
    );
    planning = const ReminderPlanner().plan(snapshot);
    expect(planning.candidates, hasLength(expectedCandidates));
  });

  test(
    'Planner handles 500 enabled habits and 21,000 candidates within budget',
    () {
      const sampleCount = 7;
      final samples = <Duration>[];
      for (var index = 0; index < sampleCount; index++) {
        final stopwatch = Stopwatch()..start();
        final result = const ReminderPlanner().plan(snapshot);
        stopwatch.stop();
        expect(result.candidates, hasLength(expectedCandidates));
        samples.add(stopwatch.elapsed);
      }

      final sorted = [...samples]..sort();
      final median = sorted[sorted.length ~/ 2];
      final p95 =
          sorted[((sorted.length * 0.95).ceil() - 1).clamp(
            0,
            sorted.length - 1,
          )];
      // ignore: avoid_print
      print(
        'planner build=${kDebugMode ? 'debug' : 'profile/release'} '
        'candidates=$expectedCandidates samples=${_milliseconds(samples)} '
        'median_ms=${median.inMicroseconds / 1000} '
        'p95_ms=${p95.inMicroseconds / 1000}',
      );

      expect(median, lessThanOrEqualTo(const Duration(milliseconds: 250)));
      expect(p95, lessThanOrEqualTo(const Duration(milliseconds: 500)));
    },
  );

  test(
    'snapshot loads 500 habits from a real file in seven fixed queries',
    () async {
      const sampleCount = 5;
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-reminder-snapshot-',
      );
      final counter = _StatementCounter();
      final database = drift_db.AppDatabase(
        NativeDatabase(
          File('${temporaryDirectory.path}/snapshot.sqlite'),
          setup: configureNativeDatabase,
        ).interceptWith(counter),
      );
      addTearDown(() async {
        await database.close();
        await temporaryDirectory.delete(recursive: true);
      });
      await database.customSelect('SELECT 1').getSingle();
      await _seedSnapshotFixture(database, habitCount);
      final repository = DriftReminderPlanningSnapshotRepository(database);
      final seedSnapshot = await repository.load(
        capturedAtUtc: capturedAtUtc,
        timezoneId: 'Asia/Shanghai',
        platformCapacity: 128,
      );
      final seedPlanning = const ReminderPlanner().plan(seedSnapshot);
      final runtime = await DriftReminderPlanningRepository(
        database,
      ).readRuntimeState();
      await DriftReminderPlanningRepository(database).preparePlans(
        candidates: seedPlanning.candidates,
        selectedIds: {for (final plan in seedPlanning.withinCapacity) plan.id},
        processedGeneration: runtime.requestedGeneration,
        expectedCompletedGeneration: runtime.completedGeneration,
        nowUtc: capturedAtUtc,
      );
      final samples = <Duration>[];

      for (var index = 0; index < sampleCount; index++) {
        counter.clear();
        final stopwatch = Stopwatch()..start();
        final loaded = await repository.load(
          capturedAtUtc: capturedAtUtc,
          timezoneId: 'Asia/Shanghai',
          platformCapacity: 128,
        );
        stopwatch.stop();

        expect(loaded.habits, hasLength(habitCount));
        expect(
          const ReminderPlanner().plan(loaded).candidates,
          hasLength(21000),
        );
        expect(counter.selects, 7);
        expect(counter.transactions, 1);
        expect(counter.inserts, 0);
        expect(counter.updates, 0);
        expect(counter.deletes, 0);
        expect(counter.customWrites, 0);
        samples.add(stopwatch.elapsed);
      }

      final sorted = [...samples]..sort();
      final median = sorted[sorted.length ~/ 2];
      final p95 =
          sorted[((sorted.length * 0.95).ceil() - 1).clamp(
            0,
            sorted.length - 1,
          )];
      // ignore: avoid_print
      print(
        'snapshot build=${kDebugMode ? 'debug' : 'profile/release'} '
        'habits=$habitCount samples=${_milliseconds(samples)} '
        'median_ms=${median.inMicroseconds / 1000} '
        'p95_ms=${p95.inMicroseconds / 1000} selects=7',
      );

      expect(median, lessThanOrEqualTo(const Duration(milliseconds: 500)));
      expect(p95, lessThanOrEqualTo(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'snapshot loads 500 anniversary owners in eight fixed queries',
    () async {
      const anniversaryCount = 500;
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-anniversary-snapshot-',
      );
      final counter = _StatementCounter();
      final database = drift_db.AppDatabase(
        NativeDatabase(
          File('${temporaryDirectory.path}/snapshot.sqlite'),
          setup: configureNativeDatabase,
        ).interceptWith(counter),
      );
      addTearDown(() async {
        await database.close();
        await temporaryDirectory.delete(recursive: true);
      });
      await database.customSelect('SELECT 1').getSingle();
      await _seedAnniversarySnapshotFixture(database, anniversaryCount);
      final repository = DriftReminderPlanningSnapshotRepository(database);
      const planner = ReminderPlanner(
        anniversaryOccurrenceService: AnniversaryOccurrenceService(
          lunarCalendar: LunarCalendarAdapter(),
        ),
      );

      counter.clear();
      final stopwatch = Stopwatch()..start();
      final loaded = await repository.load(
        capturedAtUtc: capturedAtUtc,
        timezoneId: 'Asia/Shanghai',
        platformCapacity: 128,
      );
      final result = planner.plan(loaded);
      stopwatch.stop();

      expect(loaded.anniversaries, hasLength(anniversaryCount));
      expect(result.candidates, hasLength(anniversaryCount));
      expect(
        result.candidates.map((plan) => plan.owner).toSet(),
        hasLength(anniversaryCount),
      );
      expect(counter.selects, 8);
      expect(counter.transactions, 1);
      expect(counter.inserts, 0);
      expect(counter.updates, 0);
      expect(counter.deletes, 0);
      expect(counter.customWrites, 0);
      expect(
        stopwatch.elapsed,
        lessThanOrEqualTo(const Duration(milliseconds: 500)),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'repository diff uses fixed bulk statements and stays within 500ms',
    () async {
      const sampleCount = 5;
      final coldSamples = <Duration>[];
      final nonEmptySamples = <Duration>[];
      for (var index = 0; index < sampleCount; index++) {
        final counter = _StatementCounter();
        final database = drift_db.AppDatabase(
          NativeDatabase.memory().interceptWith(counter),
        );
        try {
          await database.customSelect('SELECT 1').getSingle();
          await database.customStatement(
            'UPDATE reminder_runtime_state SET requested_generation = 1 '
            'WHERE singleton_id = 1',
          );
          final repository = DriftReminderPlanningRepository(database);
          final selectedIds = {
            for (final plan in planning.withinCapacity) plan.id,
          };
          counter.clear();

          final coldStopwatch = Stopwatch()..start();
          final coldPrepared = await repository.preparePlans(
            candidates: planning.candidates,
            selectedIds: selectedIds,
            processedGeneration: 1,
            expectedCompletedGeneration: 0,
            nowUtc: capturedAtUtc,
          );
          coldStopwatch.stop();

          expect(coldPrepared.generationAccepted, isTrue);
          expect(coldPrepared.readyToSchedule, hasLength(128));
          _expectFixedDiffStatements(
            counter,
            customWrites: 278,
            customWriteReason:
                'one expiry write plus 277 chunks of at most 76 plans',
          );
          coldSamples.add(coldStopwatch.elapsed);

          final outsideSelection = planning.candidates
              .where((plan) => !selectedIds.contains(plan.id))
              .toList(growable: false);
          final scheduledIds = [
            for (final plan in outsideSelection.take(32)) plan.id,
          ];
          final existingCancelPendingIds = [
            for (final plan in outsideSelection.skip(32).take(32)) plan.id,
          ];
          final debtPlan = outsideSelection[64];
          await _setProjectionStatus(
            database,
            ids: scheduledIds,
            status: 'scheduled',
          );
          await _setProjectionStatus(
            database,
            ids: existingCancelPendingIds,
            status: 'cancel_pending',
          );
          await database.customStatement(
            '''
              INSERT INTO notification_cancellation_debts
                (stable_id, schedule_revision, created_at_utc, updated_at_utc)
              VALUES (?, ?, ?, ?)
            ''',
            [
              debtPlan.id,
              debtPlan.scheduleRevision,
              capturedAtUtc.millisecondsSinceEpoch,
              capturedAtUtc.millisecondsSinceEpoch,
            ],
          );
          expect(
            await _projectionCount(database),
            expectedCandidates,
            reason: 'non-empty diff must measure an existing 21k-row table',
          );

          counter.clear();
          final nonEmptyStopwatch = Stopwatch()..start();
          final nonEmptyPrepared = await repository.preparePlans(
            candidates: planning.candidates,
            selectedIds: selectedIds,
            processedGeneration: 1,
            expectedCompletedGeneration: 0,
            nowUtc: capturedAtUtc,
          );
          nonEmptyStopwatch.stop();

          expect(nonEmptyPrepared.generationAccepted, isTrue);
          expect(nonEmptyPrepared.readyToSchedule, hasLength(128));
          expect(nonEmptyPrepared.cancelPending, hasLength(65));
          expect(
            nonEmptyPrepared.cancelPending.map((identity) => identity.id),
            containsAll(<String>{
              ...scheduledIds,
              ...existingCancelPendingIds,
              debtPlan.id,
            }),
          );
          _expectFixedDiffStatements(
            counter,
            customWrites: 2,
            customWriteReason:
                'one expiry write plus one bulk cancellation lock',
          );
          nonEmptySamples.add(nonEmptyStopwatch.elapsed);
        } finally {
          await database.close();
        }
      }

      final (coldMedian, coldP95) = _medianAndP95(coldSamples);
      final (nonEmptyMedian, nonEmptyP95) = _medianAndP95(nonEmptySamples);
      // ignore: avoid_print
      print(
        'reconciler_diff_cold '
        'build=${kDebugMode ? 'debug' : 'profile/release'} '
        'candidates=$expectedCandidates '
        'samples=${_milliseconds(coldSamples)} '
        'median_ms=${coldMedian.inMicroseconds / 1000} '
        'p95_ms=${coldP95.inMicroseconds / 1000} '
        'selects=3 custom_writes=278',
      );
      // ignore: avoid_print
      print(
        'reconciler_diff_nonempty '
        'build=${kDebugMode ? 'debug' : 'profile/release'} '
        'projections=$expectedCandidates '
        'samples=${_milliseconds(nonEmptySamples)} '
        'median_ms=${nonEmptyMedian.inMicroseconds / 1000} '
        'p95_ms=${nonEmptyP95.inMicroseconds / 1000} '
        'selects=3 custom_writes=2',
      );

      expect(coldMedian, lessThanOrEqualTo(const Duration(milliseconds: 500)));
      expect(coldP95, lessThanOrEqualTo(const Duration(milliseconds: 500)));
      expect(
        nonEmptyMedian,
        lessThanOrEqualTo(const Duration(milliseconds: 500)),
      );
      expect(nonEmptyP95, lessThanOrEqualTo(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

ReminderPlanningSnapshot _buildSnapshot({
  required int habitCount,
  required DateTime capturedAtUtc,
}) {
  final createdAt = DateTime.utc(2026);
  final startsOn = BusinessDate.parse('2026-01-01');
  final habits = <HabitReminderPlanningSnapshot>[];
  for (var index = 0; index < habitCount; index++) {
    final id = 'performance-habit-${index.toString().padLeft(3, '0')}';
    final configResult = ReminderConfig.create(
      habitId: id,
      enabled: true,
      minuteOfDays: const [480, 720, 960],
      followUpCount: 3,
      followUpIntervalMinutes: 30,
    );
    final config = (configResult as ReminderConfigSuccess).value;
    habits.add(
      HabitReminderPlanningSnapshot(
        habit: Habit(
          id: id,
          name: 'Performance habit $index',
          recordType: RecordType.boolean,
          unit: 'done',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: index,
          status: HabitStatus.active,
          startsOn: startsOn,
          createdAtUtc: createdAt,
          updatedAtUtc: createdAt,
        ),
        config: config,
        sourceTimes: [
          for (
            var timeIndex = 0;
            timeIndex < config.minuteOfDays.length;
            timeIndex++
          )
            ReminderSourceTime(
              id: '$id-time-$timeIndex',
              minuteOfDay: config.minuteOfDays[timeIndex],
            ),
        ],
        scheduleVersions: [
          HabitScheduleVersion(
            id: '$id-schedule',
            habitId: id,
            kind: ScheduleKind.weekdays,
            weekdaysMask: 0x7f,
            weeklyTargetDays: 7,
            dailyTargetValueMilli: 1000,
            effectiveFrom: startsOn,
            createdAtUtc: createdAt,
          ),
        ],
        pauses: const [],
        records: const [],
        scheduleRevision: 1,
        anonymousSnapshot: false,
      ),
    );
  }
  return ReminderPlanningSnapshot(
    capturedAtUtc: capturedAtUtc,
    timezoneId: 'Asia/Shanghai',
    rolloverMinute: 0,
    platformCapacity: 128,
    habits: habits,
  );
}

String _milliseconds(List<Duration> samples) => samples
    .map((sample) => (sample.inMicroseconds / 1000).toStringAsFixed(3))
    .join(',');

(Duration, Duration) _medianAndP95(List<Duration> samples) {
  final sorted = [...samples]..sort();
  return (
    sorted[sorted.length ~/ 2],
    sorted[((sorted.length * 0.95).ceil() - 1).clamp(0, sorted.length - 1)],
  );
}

void _expectFixedDiffStatements(
  _StatementCounter counter, {
  required int customWrites,
  required String customWriteReason,
}) {
  expect(counter.selects, 3, reason: 'runtime, projection, debt snapshots');
  expect(counter.inserts, 0);
  expect(counter.updates, 0);
  expect(counter.deletes, 0);
  expect(counter.customWrites, customWrites, reason: customWriteReason);
}

Future<void> _setProjectionStatus(
  drift_db.AppDatabase database, {
  required List<String> ids,
  required String status,
}) => database.customStatement(
  'UPDATE scheduled_notifications SET status = ?, scheduled_mode = ? '
  'WHERE id IN (${List.filled(ids.length, '?').join(', ')})',
  [status, 'ordinary', ...ids],
);

Future<int> _projectionCount(drift_db.AppDatabase database) async {
  final row = await database
      .customSelect('SELECT COUNT(*) AS value FROM scheduled_notifications')
      .getSingle();
  return row.read<int>('value');
}

Future<void> _seedSnapshotFixture(
  drift_db.AppDatabase database,
  int habitCount,
) {
  const now = 1;
  return database.batch((batch) {
    for (var index = 0; index < habitCount; index++) {
      final id = 'performance-habit-${index.toString().padLeft(3, '0')}';
      batch.insert(
        database.habits,
        drift_db.HabitsCompanion.insert(
          id: id,
          name: 'Performance habit $index',
          recordType: 'boolean',
          unit: 'done',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: index,
          status: 'active',
          startsOn: '2026-01-01',
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      batch.insert(
        database.habitScheduleVersions,
        drift_db.HabitScheduleVersionsCompanion.insert(
          id: '$id-schedule',
          habitId: id,
          kind: 'weekdays',
          weekdaysMask: 0x7f,
          weeklyTargetDays: 7,
          dailyTargetValueMilli: 1000,
          effectiveFrom: '2026-01-01',
          createdAtUtc: now,
        ),
      );
      batch.insert(
        database.habitReminderConfigs,
        drift_db.HabitReminderConfigsCompanion.insert(
          habitId: id,
          enabled: true,
          followUpCount: const Value(3),
          followUpIntervalMinutes: const Value(30),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      for (var timeIndex = 0; timeIndex < 3; timeIndex++) {
        batch.insert(
          database.habitReminderTimes,
          drift_db.HabitReminderTimesCompanion.insert(
            id: '$id-time-$timeIndex',
            habitId: id,
            minuteOfDay: 480 + timeIndex * 240,
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
      }
    }
  });
}

Future<void> _seedAnniversarySnapshotFixture(
  drift_db.AppDatabase database,
  int anniversaryCount,
) {
  const now = 1;
  return database.batch((batch) {
    for (var index = 0; index < anniversaryCount; index++) {
      final id = 'performance-anniversary-${index.toString().padLeft(3, '0')}';
      batch.insert(
        database.anniversaries,
        drift_db.AnniversariesCompanion.insert(
          id: id,
          name: 'Performance anniversary $index',
          calendarType: 'gregorian',
          month: 8,
          day: 15,
          isLeapMonth: 0,
          repeatYearly: 1,
          colorToken: 'rose',
          sortOrder: index,
          status: 'active',
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
      batch.insert(
        database.anniversaryReminders,
        drift_db.AnniversaryRemindersCompanion.insert(
          id: '$id-reminder',
          anniversaryId: id,
          daysBefore: 0,
          minuteOfDay: 9 * 60,
          enabled: 1,
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      );
    }
  });
}

final class _StatementCounter extends QueryInterceptor {
  int selects = 0;
  int inserts = 0;
  int updates = 0;
  int deletes = 0;
  int customWrites = 0;
  int transactions = 0;

  void clear() {
    selects = 0;
    inserts = 0;
    updates = 0;
    deletes = 0;
    customWrites = 0;
    transactions = 0;
  }

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) {
    transactions++;
    return super.beginTransaction(parent);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    inserts++;
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    updates++;
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    deletes++;
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    customWrites++;
    return super.runCustom(executor, statement, args);
  }
}
