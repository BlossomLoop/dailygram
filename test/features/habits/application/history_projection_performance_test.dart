import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('projects ten years with one bounded read per repository', () async {
    final from = BusinessDate.parse('2016-01-01');
    final to = BusinessDate.parse('2025-12-31');
    final dates = _closedRange(from, to);
    expect(dates, hasLength(3653));

    final schedule = HabitScheduleVersion(
      id: 'schedule-1',
      habitId: 'habit-1',
      kind: ScheduleKind.weekdays,
      weekdaysMask: 0x7f,
      weeklyTargetDays: 7,
      dailyTargetValueMilli: 1000,
      effectiveFrom: from,
      createdAtUtc: DateTime.utc(2016),
    );
    final records = [for (final date in dates) _completeRecord(date)];

    final warmup = _Harness(schedule: schedule, records: records);
    await warmup.service.projectDailyRange(
      habitId: 'habit-1',
      habitStartsOn: from,
      fromInclusive: from,
      toInclusive: to,
    );

    final measured = _Harness(schedule: schedule, records: records);
    final stopwatch = Stopwatch()..start();
    final result = await measured.service.projectDailyRange(
      habitId: 'habit-1',
      habitStartsOn: from,
      fromInclusive: from,
      toInclusive: to,
    );
    stopwatch.stop();

    expect(measured.scheduleRepository.readCount, 1);
    expect(measured.pauseRepository.readCount, 1);
    expect(measured.recordRepository.readCount, 1);
    expect(measured.scheduleRepository.lastRange, (from, to));
    expect(measured.pauseRepository.lastRange, (from, to));
    expect(measured.recordRepository.lastRange, (from, to));

    expect(result, hasLength(dates.length));
    expect(result.length, records.length);
    for (var index = 0; index < result.length; index++) {
      expect(result[index].businessDate, dates[index]);
      expect(result[index].record, same(records[index]));
      expect(result[index].required, isTrue);
      expect(result[index].record!.isComplete, isTrue);
    }
    expect(() => result.clear(), throwsUnsupportedError);

    debugPrint(
      'history_projection_10y_wall_clock_us='
      '${stopwatch.elapsedMicroseconds}',
    );
  });

  test('dense ten-year projection has a hard linear cursor bound', () {
    final from = BusinessDate.parse('2016-01-01');
    final to = BusinessDate.parse('2025-12-31');
    final dates = _closedRange(from, to);
    final boundaries = [
      for (var index = 0; index < 500; index++)
        dates[index * dates.length ~/ 500],
    ];
    final schedules = [
      for (var index = 0; index < boundaries.length; index++)
        HabitScheduleVersion(
          id: 'schedule-$index',
          habitId: 'habit-1',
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
          habitId: 'habit-1',
          startsOn: dates[index * 7],
          endsOn: dates[index * 7],
          createdAtUtc: DateTime.utc(2016),
        ),
    ].reversed.toList();
    final records = [for (final date in dates.reversed) _completeRecord(date)];
    final scheduleSnapshot = List<HabitScheduleVersion>.of(schedules);
    final pauseSnapshot = List<HabitPause>.of(pauses);
    final recordSnapshot = List<HabitRecord>.of(records);
    final metrics = DailyRequirementProjectionMetrics();

    final result = const DailyRequirementProjector().project(
      habitId: 'habit-1',
      habitStartsOn: from,
      from: from,
      to: to,
      scheduleVersions: schedules,
      pauses: pauses,
      records: records,
      metrics: metrics,
    );

    expect(result, hasLength(dates.length));
    expect(metrics.projectedDays, dates.length);
    expect(metrics.scheduleCursorAdvances, schedules.length - 1);
    expect(metrics.pauseCursorAdvances, pauses.length);
    expect(metrics.recordCursorAdvances, records.length);
    expect(
      metrics.normalizationWorkUnits,
      8 * (schedules.length + pauses.length + records.length),
    );
    expect(
      metrics.scheduleCursorComparisons,
      lessThanOrEqualTo(dates.length + schedules.length),
    );
    expect(
      metrics.pauseCursorComparisons,
      lessThanOrEqualTo(dates.length + pauses.length),
    );
    expect(
      metrics.recordCursorComparisons,
      lessThanOrEqualTo(dates.length * 2 + records.length),
    );
    expect(
      metrics.linearWorkUnits,
      lessThanOrEqualTo(
        dates.length + schedules.length + pauses.length + records.length,
      ),
    );
    expect(schedules, scheduleSnapshot);
    expect(pauses, pauseSnapshot);
    expect(records, recordSnapshot);
  });
}

typedef _Range = (BusinessDate fromInclusive, BusinessDate toInclusive);

final class _Harness {
  _Harness({
    required HabitScheduleVersion schedule,
    required List<HabitRecord> records,
  }) : scheduleRepository = _ScheduleRepository(schedule),
       pauseRepository = _PauseRepository(),
       recordRepository = _RecordRepository(records) {
    service = HistoryProjectionService(
      scheduleRepository: scheduleRepository,
      pauseRepository: pauseRepository,
      recordRepository: recordRepository,
    );
  }

  final _ScheduleRepository scheduleRepository;
  final _PauseRepository pauseRepository;
  final _RecordRepository recordRepository;
  late final HistoryProjectionService service;
}

final class _ScheduleRepository implements ScheduleRepository {
  _ScheduleRepository(this.schedule);

  final HabitScheduleVersion schedule;
  int readCount = 0;
  _Range? lastRange;

  @override
  Future<List<HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    readCount++;
    lastRange = (fromInclusive, toInclusive);
    return List.unmodifiable([schedule]);
  }

  @override
  Future<void> create(CreateScheduleCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<void> replace(ReplaceScheduleCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<HabitScheduleVersion> resolveEffective({
    required String habitId,
    required BusinessDate onDate,
  }) => throw UnsupportedError('not used');
}

final class _PauseRepository implements PauseRepository {
  int readCount = 0;
  _Range? lastRange;

  @override
  Future<List<HabitPause>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    readCount++;
    lastRange = (fromInclusive, toInclusive);
    return const <HabitPause>[];
  }

  @override
  Future<void> create(CreatePauseCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<HabitPause> closeOpen(CloseOpenPauseCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<HabitPause> getOpen({required String habitId}) =>
      throw UnsupportedError('not used');

  @override
  Future<HabitPause> reopenClosed(ReopenClosedPauseCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<int> countAvailableDaysInWeek({
    required String habitId,
    required BusinessDate weekStartsOn,
    required BusinessDate habitStartsOn,
  }) => throw UnsupportedError('not used');

  @override
  Future<HabitPause?> findOnDate({
    required String habitId,
    required BusinessDate onDate,
  }) => throw UnsupportedError('not used');
}

final class _RecordRepository implements RecordRepository {
  _RecordRepository(this.records);

  final List<HabitRecord> records;
  int readCount = 0;
  _Range? lastRange;

  @override
  Future<HabitRecord?> getByDate({
    required String habitId,
    required BusinessDate businessDate,
  }) => throw UnsupportedError('not used');

  @override
  Future<List<HabitRecord>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    readCount++;
    lastRange = (fromInclusive, toInclusive);
    return List.unmodifiable(records);
  }

  @override
  Future<void> delete(DeleteRecordCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<RecordWriteResult> incrementValue(
    IncrementRecordValueCommand command,
  ) => throw UnsupportedError('not used');

  @override
  Future<RecordWriteResult> setValue(SetRecordValueCommand command) =>
      throw UnsupportedError('not used');

  @override
  Future<RecordWriteResult> toggleValue(ToggleRecordValueCommand command) =>
      throw UnsupportedError('not used');
}

List<BusinessDate> _closedRange(BusinessDate from, BusinessDate to) {
  final result = <BusinessDate>[];
  for (var date = from; date <= to; date = date.addDays(1)) {
    result.add(date);
  }
  return List.unmodifiable(result);
}

HabitRecord _completeRecord(BusinessDate date) => HabitRecord(
  habitId: 'habit-1',
  businessDate: date,
  valueMilli: 1000,
  isComplete: true,
  timezoneId: 'Asia/Shanghai',
  utcOffsetMinutes: 480,
  createdAtUtc: DateTime.utc(2016),
  updatedAtUtc: DateTime.utc(2016),
  writeSource: WriteSource.app,
);
