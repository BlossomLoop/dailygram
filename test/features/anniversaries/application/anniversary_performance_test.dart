import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/reminders/data/drift_reminder_planning_snapshot_repository.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    '500 anniversaries with five reminders keep a fixed batch and P95 quorum',
    () async {
      final baseline = _PerformanceBaseline.load(
        File(
          'test/fixtures/anniversaries/'
          'anniversary_performance_baseline_v1.json',
        ).readAsStringSync(),
      );
      final directory = await Directory.systemTemp.createTemp(
        'dailygram-m6-anniversary-performance-',
      );
      final counter = _StatementCounter();
      final database = drift_db.AppDatabase(
        NativeDatabase(
          File('${directory.path}/dailygram.sqlite'),
          setup: configureNativeDatabase,
        ).interceptWith(counter),
      );
      addTearDown(() async {
        await database.close();
        await directory.delete(recursive: true);
      });
      await database.customSelect('SELECT 1').getSingle();
      await _seed(database);

      final repository = DriftReminderPlanningSnapshotRepository(database);
      const planner = ReminderPlanner(
        anniversaryOccurrenceService: AnniversaryOccurrenceService(
          lunarCalendar: LunarCalendarAdapter(),
        ),
      );
      final capturedAtUtc = DateTime.utc(2026, 8, 1);
      var snapshotRegressions = 0;
      var planningRegressions = 0;

      for (var run = 0; run < baseline.verificationRuns; run++) {
        for (var warmup = 0; warmup < baseline.warmupsPerRun; warmup++) {
          final snapshot = await repository.load(
            capturedAtUtc: capturedAtUtc,
            timezoneId: 'UTC',
            platformCapacity: 128,
          );
          expect(planner.plan(snapshot).candidates, hasLength(2500));
        }

        final snapshotSamples = <Duration>[];
        final planningSamples = <Duration>[];
        for (var sample = 0; sample < baseline.samplesPerRun; sample++) {
          counter.clear();
          final snapshotWatch = Stopwatch()..start();
          final snapshot = await repository.load(
            capturedAtUtc: capturedAtUtc,
            timezoneId: 'UTC',
            platformCapacity: 128,
          );
          snapshotWatch.stop();

          expect(snapshot.anniversaries, hasLength(500));
          expect(snapshot.anniversaries.first.reminders, hasLength(5));
          expect(counter.transactions, 1);
          expect(counter.operations, _expectedOperations);
          expect(counter.writes, 0);

          final planningWatch = Stopwatch()..start();
          final planning = planner.plan(snapshot);
          planningWatch.stop();
          expect(planning.candidates, hasLength(2500));
          expect(
            planning.candidates.map((value) => value.owner).toSet(),
            hasLength(500),
          );
          snapshotSamples.add(snapshotWatch.elapsed);
          planningSamples.add(planningWatch.elapsed);
        }

        final snapshotP95 = _p95(snapshotSamples);
        final planningP95 = _p95(planningSamples);
        if (snapshotP95.inMicroseconds > baseline.snapshotP95Us * 2) {
          snapshotRegressions++;
        }
        if (planningP95.inMicroseconds > baseline.planningP95Us * 2) {
          planningRegressions++;
        }
        // ignore: avoid_print
        print(
          'm6_anniversary_performance run=${run + 1} '
          'snapshot_p95_us=${snapshotP95.inMicroseconds} '
          'planning_p95_us=${planningP95.inMicroseconds} selects=8',
        );
      }

      expect(snapshotRegressions, lessThan(baseline.quorum));
      expect(planningRegressions, lessThan(baseline.quorum));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

const _expectedOperations = <String>[
  'settings',
  'habits',
  'anniversaries',
  'anniversary_reminders',
  'schedules',
  'pauses',
  'records',
  'projection_revisions',
];

Duration _p95(List<Duration> values) {
  final sorted = [...values]..sort();
  return sorted[((sorted.length * 0.95).ceil() - 1).clamp(
    0,
    sorted.length - 1,
  )];
}

Future<void> _seed(drift_db.AppDatabase database) {
  const now = 1;
  return database.batch((batch) {
    for (var index = 0; index < 500; index++) {
      final id = 'm6-performance-${index.toString().padLeft(3, '0')}';
      batch.insert(
        database.anniversaries,
        drift_db.AnniversariesCompanion.insert(
          id: id,
          name: 'Anniversary $index',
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
      for (var reminder = 0; reminder < 5; reminder++) {
        batch.insert(
          database.anniversaryReminders,
          drift_db.AnniversaryRemindersCompanion.insert(
            id: '$id-reminder-$reminder',
            anniversaryId: id,
            daysBefore: reminder,
            minuteOfDay: 9 * 60 + reminder * 30,
            enabled: 1,
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        );
      }
    }
  });
}

final class _StatementCounter extends QueryInterceptor {
  final List<String> operations = [];
  int transactions = 0;
  int writes = 0;

  void clear() {
    operations.clear();
    transactions = 0;
    writes = 0;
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
    operations.add(_operation(statement));
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    writes++;
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    writes++;
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    writes++;
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    writes++;
    return super.runCustom(executor, statement, args);
  }

  String _operation(String sql) {
    if (sql.trim() == 'SELECT 1') return 'preflight';
    if (sql.contains('FROM app_settings')) return 'settings';
    if (sql.contains('FROM habits h\n')) return 'habits';
    if (sql.contains('FROM anniversaries')) return 'anniversaries';
    if (sql.contains('FROM anniversary_reminders')) {
      return 'anniversary_reminders';
    }
    if (sql.contains('FROM habit_schedule_versions')) return 'schedules';
    if (sql.contains('FROM habit_pauses')) return 'pauses';
    if (sql.contains('FROM habit_records')) return 'records';
    if (sql.contains('FROM scheduled_notifications current_projection')) {
      return 'projection_revisions';
    }
    throw StateError('Unexpected snapshot SELECT.');
  }
}

final class _PerformanceBaseline {
  const _PerformanceBaseline({
    required this.verificationRuns,
    required this.quorum,
    required this.warmupsPerRun,
    required this.samplesPerRun,
    required this.snapshotP95Us,
    required this.planningP95Us,
  });

  factory _PerformanceBaseline.load(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, Object?> ||
        decoded.keys.toSet().difference(_fields).isNotEmpty ||
        decoded.length != _fields.length ||
        decoded['schema_version'] != 1 ||
        decoded['fixture'] != '500_anniversaries_x_5_reminders') {
      throw const FormatException('Invalid anniversary performance baseline.');
    }
    final values = [
      decoded['verification_runs'],
      decoded['quorum'],
      decoded['warmups_per_run'],
      decoded['samples_per_run'],
      decoded['snapshot_p95_us'],
      decoded['planning_p95_us'],
    ];
    if (values.any((value) => value is! int || value <= 0)) {
      throw const FormatException('Invalid anniversary performance budget.');
    }
    final verificationRuns = decoded['verification_runs']! as int;
    final quorum = decoded['quorum']! as int;
    if (quorum > verificationRuns) {
      throw const FormatException('Invalid anniversary performance quorum.');
    }
    return _PerformanceBaseline(
      verificationRuns: verificationRuns,
      quorum: quorum,
      warmupsPerRun: decoded['warmups_per_run']! as int,
      samplesPerRun: decoded['samples_per_run']! as int,
      snapshotP95Us: decoded['snapshot_p95_us']! as int,
      planningP95Us: decoded['planning_p95_us']! as int,
    );
  }

  static const _fields = <String>{
    'schema_version',
    'fixture',
    'verification_runs',
    'quorum',
    'warmups_per_run',
    'samples_per_run',
    'snapshot_p95_us',
    'planning_p95_us',
  };

  final int verificationRuns;
  final int quorum;
  final int warmupsPerRun;
  final int samplesPerRun;
  final int snapshotP95Us;
  final int planningP95Us;
}
