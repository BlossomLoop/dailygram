import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart' as drift_db;
import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/application/habit_statistics_store.dart';
import 'package:dailygram/features/statistics/application/statistics_projection_service.dart';
import 'package:dailygram/features/statistics/data/drift_statistics_read_repository.dart';
import 'package:dailygram/features/statistics/data/statistics_read_repository.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _workerCellEnvironment = 'M7_STATISTICS_PERFORMANCE_CELL';
const _workerResultPrefix = 'M7_STATISTICS_PERFORMANCE_RESULT=';
const _isPerformanceWorker = bool.fromEnvironment(
  'M7_STATISTICS_PERFORMANCE_WORKER',
);

void main() {
  if (_isPerformanceWorker) {
    final workerCell = Platform.environment[_workerCellEnvironment];
    if (workerCell == null) {
      throw StateError('The isolated performance worker cell is missing.');
    }
    test('isolated performance worker', () async {
      final baseline = _loadPerformanceBaseline();
      final runs = await _measureIsolatedCell(workerCell, baseline: baseline);
      // ignore: avoid_print
      print('$_workerResultPrefix${jsonEncode(runs)}');
    }, timeout: const Timeout(Duration(minutes: 2)));
    return;
  }

  test(
    '1 50 51 500 habits and dense ten years keep 45 fixed performance cells',
    () async {
      final baseline = _loadPerformanceBaseline();
      final regressions = <String, int>{};
      var checkedCells = 0;

      for (final name in baseline.cells.keys) {
        final cell = baseline.cells[name]!;
        final runs = await _runIsolatedCell(name);
        expect(runs, hasLength(baseline.verificationRuns));
        for (var run = 0; run < runs.length; run++) {
          final result = runs[run];
          _recordRegression(
            regressions,
            '$name.read',
            result.readP95Us > cell.readP95Us * 2,
          );
          _recordRegression(
            regressions,
            '$name.projection',
            result.projectionP95Us > cell.projectionP95Us * 2,
          );
          _recordRegression(
            regressions,
            '$name.rss',
            result.peakRssDeltaKb > cell.peakRssDeltaKb * 2,
          );
          checkedCells += 3;
          // ignore: avoid_print
          print(
            'm7_statistics_performance cell=$name run=${run + 1} '
            'read_p50_us=${result.readP50Us} '
            'read_p95_us=${result.readP95Us} '
            'projection_p50_us=${result.projectionP50Us} '
            'projection_p95_us=${result.projectionP95Us} '
            'peak_rss_delta_kb=${result.peakRssDeltaKb} '
            'baseline_read_p50_us=${cell.readP50Us} '
            'baseline_projection_p50_us=${cell.projectionP50Us} '
            'isolated_process=true',
          );
        }
      }

      expect(checkedCells, 45);
      for (final entry in regressions.entries) {
        if (entry.key.endsWith('.rss')) {
          expect(
            entry.value,
            0,
            reason: '${entry.key} is a worst-case hard gate',
          );
        } else {
          expect(entry.value, lessThan(baseline.quorum), reason: entry.key);
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('external worker environment cannot bypass the parent gate', () async {
    final result = await Process.run(
      _flutterExecutable(),
      const [
        'test',
        '--no-pub',
        'test/features/statistics/application/statistics_performance_test.dart',
        '--plain-name',
        'parent mode probe',
        '--reporter',
        'expanded',
      ],
      workingDirectory: Directory.current.path,
      environment: const {_workerCellEnvironment: 'habits_1'},
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, isNot(contains(_workerResultPrefix)));
  });

  test('parent mode probe', () {
    expect(_isPerformanceWorker, isFalse);
  });

  test('record edit rebuilds one cached month segment', () async {
    final from = BusinessDate.parse('2026-01-05');
    final through = BusinessDate.parse('2026-12-31');
    final snapshot = _yearSnapshot(from, through);
    final reader = _StatisticsReaderFake(snapshot);
    final store = HabitStatisticsStore(reader: reader);

    await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: from,
      throughInclusive: through,
      openBusinessDate: through.addDays(1),
    );
    final before = store.segmentBuildCountForTests;
    reader.requests.clear();
    store.invalidateRecord(
      habitId: 'habit',
      date: BusinessDate.parse('2026-07-15'),
      scheduleKind: ScheduleKind.weekdays,
    );
    await store.loadHabitLifetime(
      habitId: 'habit',
      startsOn: from,
      throughInclusive: through,
      openBusinessDate: through.addDays(1),
    );

    expect(store.segmentBuildCountForTests, before + 1);
    expect(reader.requests, [
      (
        from: BusinessDate.parse('2026-07-01'),
        to: BusinessDate.parse('2026-08-02'),
      ),
    ]);
  });

  test('performance baseline shape and budgets fail closed', () {
    final source = File(
      'test/fixtures/statistics/statistics_performance_baseline_v1.json',
    ).readAsStringSync();
    final valid = jsonDecode(source) as Map<String, Object?>;
    expect(_PerformanceBaseline.load(source).cells, hasLength(5));

    Map<String, Object?> copy() =>
        jsonDecode(jsonEncode(valid)) as Map<String, Object?>;

    final extraRoot = copy()..['raw_private_field'] = 'secret';
    final missingMetadata = copy()..remove('source_platform');
    final extraCell = copy();
    ((extraCell['cells'] as Map<String, Object?>)['habits_1']!
            as Map<String, Object?>)['learned_in_run'] =
        1;
    final zeroBudget = copy();
    ((zeroBudget['cells'] as Map<String, Object?>)['habits_500']!
            as Map<String, Object?>)['read_p95_us'] =
        0;
    final invertedPercentile = copy();
    ((invertedPercentile['cells'] as Map<String, Object?>)['habits_50']!
            as Map<String, Object?>)['read_p50_us'] =
        4000;
    final oversizedBudget = copy();
    ((oversizedBudget['cells'] as Map<String, Object?>)['dense_10y']!
            as Map<String, Object?>)['projection_p95_us'] =
        100001;

    for (final invalid in [
      extraRoot,
      missingMetadata,
      extraCell,
      zeroBudget,
      invertedPercentile,
      oversizedBudget,
    ]) {
      expect(
        () => _PerformanceBaseline.load(jsonEncode(invalid)),
        throwsFormatException,
      );
    }
  });
}

_PerformanceBaseline _loadPerformanceBaseline() {
  return _PerformanceBaseline.load(
    File(
      'test/fixtures/statistics/statistics_performance_baseline_v1.json',
    ).readAsStringSync(),
  );
}

Future<List<_PerformanceRun>> _runIsolatedCell(String cell) async {
  final result = await Process.run(
    _flutterExecutable(),
    const [
      'test',
      '--no-pub',
      '--dart-define=M7_STATISTICS_PERFORMANCE_WORKER=true',
      'test/features/statistics/application/statistics_performance_test.dart',
      '--plain-name',
      'isolated performance worker',
      '--reporter',
      'expanded',
    ],
    workingDirectory: Directory.current.path,
    environment: {_workerCellEnvironment: cell},
  );
  if (result.exitCode != 0) {
    throw TestFailure(
      'Isolated performance worker failed for $cell.\n'
      'stdout:\n${result.stdout}\n'
      'stderr:\n${result.stderr}',
    );
  }
  final payloads = (result.stdout as String)
      .split('\n')
      .where((line) => line.startsWith(_workerResultPrefix))
      .toList(growable: false);
  if (payloads.length != 1) {
    throw StateError(
      'Isolated performance worker returned ${payloads.length} payloads.',
    );
  }
  final decoded = jsonDecode(
    payloads.single.substring(_workerResultPrefix.length),
  );
  if (decoded is! List<Object?>) {
    throw const FormatException('Invalid isolated performance result.');
  }
  return decoded.map(_PerformanceRun.fromJson).toList(growable: false);
}

String _flutterExecutable() {
  final configured = Platform.environment['FLUTTER_BIN'];
  if (configured != null &&
      configured.isNotEmpty &&
      File(configured).existsSync()) {
    return configured;
  }
  final resolved = File(Platform.resolvedExecutable).resolveSymbolicLinksSync();
  final separator = Platform.pathSeparator;
  final marker = '${separator}bin${separator}cache$separator';
  final markerIndex = resolved.indexOf(marker);
  if (markerIndex < 0) {
    throw StateError('Unable to locate the Flutter executable.');
  }
  final executable =
      '${resolved.substring(0, markerIndex)}${separator}bin${separator}flutter';
  if (!File(executable).existsSync()) {
    throw StateError('Flutter executable does not exist.');
  }
  return executable;
}

Future<List<_PerformanceRun>> _measureIsolatedCell(
  String cell, {
  required _PerformanceBaseline baseline,
}) async {
  if (!baseline.cells.containsKey(cell)) {
    throw FormatException('Unknown performance cell: $cell');
  }
  final initialMaxRssKb = ProcessInfo.maxRss ~/ 1024;
  if (cell == 'dense_10y') {
    return _measureDenseCell(
      baseline: baseline,
      initialMaxRssKb: initialMaxRssKb,
    );
  }
  final size = int.parse(cell.substring('habits_'.length));
  final observer = _StatisticsQueryObserver();
  final database = drift_db.AppDatabase(
    NativeDatabase.memory().interceptWith(observer),
  );
  try {
    await database.customSelect('SELECT 1').getSingle();
    await _seed(database, size);
    final repository = DriftStatisticsReadRepository(database);
    const projectionService = StatisticsProjectionService();
    final periodKey = StatisticsPeriodKey(
      period: StatisticsPeriod.month,
      anchorBusinessDate: BusinessDate.parse('2026-08-01'),
    );
    final ids = {for (var index = 0; index < size; index++) _habitId(index)};
    final runs = <_PerformanceRun>[];
    for (var run = 0; run < baseline.verificationRuns; run++) {
      for (var warmup = 0; warmup < baseline.warmupsPerRun; warmup++) {
        final snapshot = await repository.loadPeriod(
          habitIds: ids,
          fromInclusive: periodKey.projectionFromInclusive,
          toInclusive: periodKey.projectionToInclusive,
        );
        expect(
          projectionService
              .projectOverview(
                snapshot: snapshot,
                key: periodKey,
                asOf: BusinessDate.parse('2026-08-14'),
              )
              .byHabit,
          hasLength(size),
        );
      }
      final readSamples = <Duration>[];
      final projectionSamples = <Duration>[];
      for (var sample = 0; sample < baseline.samplesPerRun; sample++) {
        observer.reset();
        final readWatch = Stopwatch()..start();
        final snapshot = await repository.loadPeriod(
          habitIds: ids,
          fromInclusive: periodKey.projectionFromInclusive,
          toInclusive: periodKey.projectionToInclusive,
        );
        readWatch.stop();
        expect(observer.transactions, 1);
        expect(observer.operations, _expectedOperations);
        expect(observer.writes, 0);
        final projectionWatch = Stopwatch()..start();
        final overview = projectionService.projectOverview(
          snapshot: snapshot,
          key: periodKey,
          asOf: BusinessDate.parse('2026-08-14'),
        );
        projectionWatch.stop();
        expect(overview.byHabit, hasLength(size));
        expect(observer.operations, _expectedOperations);
        readSamples.add(readWatch.elapsed);
        projectionSamples.add(projectionWatch.elapsed);
      }
      runs.add(
        _PerformanceRun.fromSamples(
          readSamples: readSamples,
          projectionSamples: projectionSamples,
          initialMaxRssKb: initialMaxRssKb,
        ),
      );
    }
    return runs;
  } finally {
    await database.close();
  }
}

List<_PerformanceRun> _measureDenseCell({
  required _PerformanceBaseline baseline,
  required int initialMaxRssKb,
}) {
  final dense = _denseTenYearFixture();
  final runs = <_PerformanceRun>[];
  for (var run = 0; run < baseline.verificationRuns; run++) {
    for (var warmup = 0; warmup < baseline.warmupsPerRun; warmup++) {
      _projectDenseRequirements(dense);
      _projectDenseLifetime(dense);
    }
    final requirementSamples = <Duration>[];
    final lifetimeSamples = <Duration>[];
    for (var sample = 0; sample < baseline.samplesPerRun; sample++) {
      final requirementWatch = Stopwatch()..start();
      final metrics = _projectDenseRequirements(dense);
      requirementWatch.stop();
      _expectLinearMetrics(dense, metrics);
      final lifetimeWatch = Stopwatch()..start();
      final lifetime = _projectDenseLifetime(dense);
      lifetimeWatch.stop();
      expect(
        lifetime.cumulativeAchievedHabitDays,
        dense.dates.length - dense.pauses.length,
      );
      requirementSamples.add(requirementWatch.elapsed);
      lifetimeSamples.add(lifetimeWatch.elapsed);
    }
    runs.add(
      _PerformanceRun.fromSamples(
        readSamples: requirementSamples,
        projectionSamples: lifetimeSamples,
        initialMaxRssKb: initialMaxRssKb,
      ),
    );
  }
  return runs;
}

const _expectedOperations = <String>[
  'habits',
  'schedules',
  'pauses',
  'records',
];

String _habitId(int index) => 'habit-${index.toString().padLeft(3, '0')}';

Future<void> _seed(drift_db.AppDatabase database, int habitCount) {
  return database.batch((batch) {
    for (var index = 0; index < habitCount; index++) {
      final id = _habitId(index);
      batch.insert(
        database.habits,
        drift_db.HabitsCompanion.insert(
          id: id,
          name: 'Habit $index',
          recordType: 'boolean',
          unit: '次',
          targetValueMilli: 1000,
          widgetStepMilli: 1000,
          colorToken: 'blue',
          sortOrder: index,
          status: 'active',
          startsOn: '2026-07-27',
          createdAtUtc: 1,
          updatedAtUtc: 1,
        ),
      );
      batch.insert(
        database.habitScheduleVersions,
        drift_db.HabitScheduleVersionsCompanion.insert(
          id: 'schedule-$id',
          habitId: id,
          kind: 'weekdays',
          weekdaysMask: 0x7f,
          weeklyTargetDays: 7,
          dailyTargetValueMilli: 1000,
          effectiveFrom: '2026-07-27',
          createdAtUtc: 1,
        ),
      );
    }
  });
}

final class _StatisticsQueryObserver extends QueryInterceptor {
  final List<String> operations = [];
  int transactions = 0;
  int writes = 0;

  void reset() {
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
    if (sql.contains('FROM "habits"')) return 'habits';
    if (sql.contains('FROM "habit_schedule_versions"')) return 'schedules';
    if (sql.contains('FROM "habit_pauses"')) return 'pauses';
    if (sql.contains('FROM "habit_records"')) return 'records';
    return 'unknown';
  }
}

typedef _DenseFixture = ({
  BusinessDate from,
  BusinessDate to,
  List<BusinessDate> dates,
  Habit habit,
  List<HabitScheduleVersion> schedules,
  List<HabitPause> pauses,
  List<HabitRecord> records,
  StatisticsSnapshot snapshot,
});

_DenseFixture _denseTenYearFixture() {
  final from = BusinessDate.parse('2016-01-04');
  final to = BusinessDate.parse('2026-01-03');
  final dates = _closedRange(from, to);
  expect(dates, hasLength(3653));
  final boundaries = [
    for (var index = 0; index < 500; index++)
      dates[index * dates.length ~/ 500],
  ];
  final habit = Habit(
    id: 'dense',
    name: 'Dense habit',
    recordType: RecordType.boolean,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: from,
    createdAtUtc: DateTime.utc(2016),
    updatedAtUtc: DateTime.utc(2016),
  );
  final schedules = [
    for (var index = 0; index < boundaries.length; index++)
      HabitScheduleVersion(
        id: 'schedule-$index',
        habitId: habit.id,
        kind: ScheduleKind.weekdays,
        weekdaysMask: 0x7f,
        weeklyTargetDays: 7,
        dailyTargetValueMilli: 1000,
        effectiveFrom: boundaries[index],
        effectiveUntil: index + 1 == boundaries.length
            ? null
            : boundaries[index + 1],
        createdAtUtc: DateTime.utc(2016),
      ),
  ].reversed.toList();
  final pauses = [
    for (var index = 0; index < 500; index++)
      HabitPause(
        id: 'pause-$index',
        habitId: habit.id,
        startsOn: dates[index * 7],
        endsOn: dates[index * 7],
        createdAtUtc: DateTime.utc(2016),
      ),
  ].reversed.toList();
  final records = [
    for (final date in dates.reversed) _completeRecord(habit.id, date),
  ];
  final snapshot = StatisticsSnapshot(
    coveredFromInclusive: from,
    coveredToInclusive: to,
    habits: [habit],
    schedules: schedules,
    pauses: pauses,
    records: records,
  );
  return (
    from: from,
    to: to,
    dates: dates,
    habit: habit,
    schedules: schedules,
    pauses: pauses,
    records: records,
    snapshot: snapshot,
  );
}

DailyRequirementProjectionMetrics _projectDenseRequirements(
  _DenseFixture fixture,
) {
  final metrics = DailyRequirementProjectionMetrics();
  final result = const DailyRequirementProjector().project(
    habitId: fixture.habit.id,
    habitStartsOn: fixture.from,
    from: fixture.from,
    to: fixture.to,
    scheduleVersions: fixture.schedules,
    pauses: fixture.pauses,
    records: fixture.records,
    metrics: metrics,
  );
  expect(result, hasLength(fixture.dates.length));
  return metrics;
}

HabitLifetimeStatistics _projectDenseLifetime(_DenseFixture fixture) {
  return const StatisticsProjectionService().projectHabitLifetime(
    snapshot: fixture.snapshot,
    habitId: fixture.habit.id,
    throughInclusive: fixture.to,
    openBusinessDate: fixture.to.addDays(1),
  );
}

void _expectLinearMetrics(
  _DenseFixture fixture,
  DailyRequirementProjectionMetrics metrics,
) {
  expect(metrics.projectedDays, fixture.dates.length);
  expect(metrics.scheduleCursorAdvances, fixture.schedules.length - 1);
  expect(metrics.pauseCursorAdvances, fixture.pauses.length);
  expect(metrics.recordCursorAdvances, fixture.records.length);
  expect(
    metrics.normalizationWorkUnits,
    8 *
        (fixture.schedules.length +
            fixture.pauses.length +
            fixture.records.length),
  );
  expect(
    metrics.scheduleCursorComparisons,
    lessThanOrEqualTo(fixture.dates.length + fixture.schedules.length),
  );
  expect(
    metrics.pauseCursorComparisons,
    lessThanOrEqualTo(fixture.dates.length + fixture.pauses.length),
  );
  expect(
    metrics.recordCursorComparisons,
    lessThanOrEqualTo(fixture.dates.length * 2 + fixture.records.length),
  );
  expect(
    metrics.linearWorkUnits,
    lessThanOrEqualTo(
      fixture.dates.length +
          fixture.schedules.length +
          fixture.pauses.length +
          fixture.records.length,
    ),
  );
}

StatisticsSnapshot _yearSnapshot(BusinessDate from, BusinessDate to) {
  final habit = Habit(
    id: 'habit',
    name: 'Habit',
    recordType: RecordType.boolean,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: from,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
  return StatisticsSnapshot(
    coveredFromInclusive: from,
    coveredToInclusive: to,
    habits: [habit],
    schedules: [
      HabitScheduleVersion(
        id: 'schedule',
        habitId: habit.id,
        kind: ScheduleKind.weekdays,
        weekdaysMask: 0x7f,
        weeklyTargetDays: 7,
        dailyTargetValueMilli: 1000,
        effectiveFrom: from,
        createdAtUtc: DateTime.utc(2026),
      ),
    ],
    pauses: const [],
    records: [
      for (final date in _closedRange(from, to)) _completeRecord('habit', date),
    ],
  );
}

HabitRecord _completeRecord(String habitId, BusinessDate date) {
  return HabitRecord(
    habitId: habitId,
    businessDate: date,
    valueMilli: 1000,
    isComplete: true,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
    writeSource: WriteSource.app,
  );
}

List<BusinessDate> _closedRange(BusinessDate from, BusinessDate to) {
  final result = <BusinessDate>[];
  var date = from;
  while (true) {
    result.add(date);
    if (date == to) break;
    date = date.addDays(1);
  }
  return result;
}

final class _StatisticsReaderFake implements StatisticsReadRepository {
  _StatisticsReaderFake(this.snapshot);

  final StatisticsSnapshot snapshot;
  final List<({BusinessDate from, BusinessDate to})> requests = [];

  @override
  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    requests.add((from: fromInclusive, to: toInclusive));
    return StatisticsSnapshot(
      coveredFromInclusive: fromInclusive,
      coveredToInclusive: toInclusive,
      habits: snapshot.habits,
      schedules: snapshot.schedules
          .where(
            (value) =>
                value.effectiveFrom <= toInclusive &&
                (value.effectiveUntil == null ||
                    value.effectiveUntil! > fromInclusive),
          )
          .toList(),
      pauses: snapshot.pauses
          .where(
            (value) =>
                value.startsOn <= toInclusive &&
                (value.endsOn == null || value.endsOn! >= fromInclusive),
          )
          .toList(),
      records: snapshot.records
          .where(
            (value) =>
                value.businessDate >= fromInclusive &&
                value.businessDate <= toInclusive,
          )
          .toList(),
    );
  }

  @override
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) => throw UnimplementedError();
}

Duration _percentile(List<Duration> values, double percentile) {
  final sorted = [...values]..sort();
  return sorted[((sorted.length * percentile).ceil() - 1).clamp(
    0,
    sorted.length - 1,
  )];
}

void _recordRegression(Map<String, int> values, String key, bool regression) {
  if (regression) values[key] = (values[key] ?? 0) + 1;
}

final class _PerformanceRun {
  const _PerformanceRun({
    required this.readP50Us,
    required this.readP95Us,
    required this.projectionP50Us,
    required this.projectionP95Us,
    required this.peakRssDeltaKb,
  });

  factory _PerformanceRun.fromSamples({
    required List<Duration> readSamples,
    required List<Duration> projectionSamples,
    required int initialMaxRssKb,
  }) {
    final maxRssKb = ProcessInfo.maxRss ~/ 1024;
    return _PerformanceRun(
      readP50Us: _percentile(readSamples, 0.50).inMicroseconds,
      readP95Us: _percentile(readSamples, 0.95).inMicroseconds,
      projectionP50Us: _percentile(projectionSamples, 0.50).inMicroseconds,
      projectionP95Us: _percentile(projectionSamples, 0.95).inMicroseconds,
      peakRssDeltaKb: maxRssKb > initialMaxRssKb
          ? maxRssKb - initialMaxRssKb
          : 0,
    );
  }

  factory _PerformanceRun.fromJson(Object? value) {
    const keys = {
      'read_p50_us',
      'read_p95_us',
      'projection_p50_us',
      'projection_p95_us',
      'peak_rss_delta_kb',
    };
    if (value is! Map<String, Object?> ||
        value.length != keys.length ||
        value.keys.toSet().difference(keys).isNotEmpty) {
      throw const FormatException('Invalid isolated performance run shape.');
    }
    int nonNegative(String key) {
      final raw = value[key];
      if (raw is! int || raw < 0) {
        throw const FormatException('Invalid isolated performance value.');
      }
      return raw;
    }

    return _PerformanceRun(
      readP50Us: nonNegative('read_p50_us'),
      readP95Us: nonNegative('read_p95_us'),
      projectionP50Us: nonNegative('projection_p50_us'),
      projectionP95Us: nonNegative('projection_p95_us'),
      peakRssDeltaKb: nonNegative('peak_rss_delta_kb'),
    );
  }

  final int readP50Us;
  final int readP95Us;
  final int projectionP50Us;
  final int projectionP95Us;
  final int peakRssDeltaKb;

  Map<String, int> toJson() => {
    'read_p50_us': readP50Us,
    'read_p95_us': readP95Us,
    'projection_p50_us': projectionP50Us,
    'projection_p95_us': projectionP95Us,
    'peak_rss_delta_kb': peakRssDeltaKb,
  };
}

final class _PerformanceCell {
  const _PerformanceCell({
    required this.readP50Us,
    required this.readP95Us,
    required this.projectionP50Us,
    required this.projectionP95Us,
    required this.peakRssDeltaKb,
  });

  final int readP50Us;
  final int readP95Us;
  final int projectionP50Us;
  final int projectionP95Us;
  final int peakRssDeltaKb;
}

final class _PerformanceBaseline {
  const _PerformanceBaseline({
    required this.verificationRuns,
    required this.quorum,
    required this.warmupsPerRun,
    required this.samplesPerRun,
    required this.cells,
  });

  factory _PerformanceBaseline.load(String source) {
    final root = jsonDecode(source);
    if (root is! Map<String, Object?> ||
        root.keys.toSet().difference({
          'schema_version',
          'fixture',
          'captured_at_utc',
          'source_platform',
          'flutter_version',
          'measurement',
          'verification_runs',
          'quorum',
          'warmups_per_run',
          'samples_per_run',
          'cells',
        }).isNotEmpty ||
        root['schema_version'] != 1 ||
        root['fixture'] != 'm7_statistics_matrix_v1' ||
        root['captured_at_utc'] != '2026-08-14T09:30:00Z' ||
        root['source_platform'] != 'macOS arm64' ||
        root['flutter_version'] != '3.44.8' ||
        root['measurement'] !=
            '2 warmups, 5 samples, 3 verification runs, isolated process per cell' ||
        root['verification_runs'] != 3 ||
        root['quorum'] != 2 ||
        root['warmups_per_run'] != 2 ||
        root['samples_per_run'] != 5) {
      throw const FormatException('Invalid M7 statistics baseline root.');
    }
    final rawCells = root['cells'];
    final names = {
      'habits_1',
      'habits_50',
      'habits_51',
      'habits_500',
      'dense_10y',
    };
    if (rawCells is! Map<String, Object?> ||
        rawCells.length != names.length ||
        rawCells.keys.toSet().difference(names).isNotEmpty) {
      throw const FormatException('Invalid M7 statistics baseline cells.');
    }
    final cells = <String, _PerformanceCell>{};
    for (final name in names) {
      final raw = rawCells[name];
      const expectedKeys = {
        'read_p50_us',
        'read_p95_us',
        'projection_p50_us',
        'projection_p95_us',
        'peak_rss_delta_kb',
      };
      if (raw is! Map<String, Object?> ||
          raw.length != expectedKeys.length ||
          raw.keys.toSet().difference(expectedKeys).isNotEmpty) {
        throw const FormatException('Invalid M7 performance cell shape.');
      }
      int positive(String key) {
        final value = raw[key];
        if (value is! int || value <= 0) {
          throw const FormatException('Invalid M7 performance budget.');
        }
        return value;
      }

      final cell = _PerformanceCell(
        readP50Us: positive('read_p50_us'),
        readP95Us: positive('read_p95_us'),
        projectionP50Us: positive('projection_p50_us'),
        projectionP95Us: positive('projection_p95_us'),
        peakRssDeltaKb: positive('peak_rss_delta_kb'),
      );
      if (cell.readP50Us > cell.readP95Us ||
          cell.projectionP50Us > cell.projectionP95Us ||
          cell.readP95Us > 100000 ||
          cell.projectionP95Us > 100000 ||
          cell.peakRssDeltaKb > 262144) {
        throw const FormatException('Invalid M7 performance budget bounds.');
      }
      cells[name] = cell;
    }
    return _PerformanceBaseline(
      verificationRuns: root['verification_runs']! as int,
      quorum: root['quorum']! as int,
      warmupsPerRun: root['warmups_per_run']! as int,
      samplesPerRun: root['samples_per_run']! as int,
      cells: Map.unmodifiable(cells),
    );
  }

  final int verificationRuns;
  final int quorum;
  final int warmupsPerRun;
  final int samplesPerRun;
  final Map<String, _PerformanceCell> cells;
}
