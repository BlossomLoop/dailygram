import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/application/history_projection_service.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/habits/domain/pause_repository.dart';
import 'package:dailygram/features/habits/domain/record_repository.dart';
import 'package:dailygram/features/habits/domain/schedule_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final from = BusinessDate.parse('2026-08-03');
  final to = BusinessDate.parse('2026-08-06');

  test(
    'projects the exact closed range with one read per repository',
    () async {
      final schedule = _schedule(effectiveFrom: from);
      final schedules = <HabitScheduleVersion>[schedule];
      final pauses = <HabitPause>[];
      final records = <HabitRecord>[];
      final scheduleRepository = _ScheduleFake(schedules: schedules);
      final pauseRepository = _PauseFake(pauses: pauses);
      final recordRepository = _RecordFake(records: records);
      final service = HistoryProjectionService(
        scheduleRepository: scheduleRepository,
        pauseRepository: pauseRepository,
        recordRepository: recordRepository,
      );

      final result = await service.projectDailyRange(
        habitId: 'habit-1',
        habitStartsOn: from.addDays(2),
        fromInclusive: from,
        toInclusive: to,
      );

      expect(result.map((value) => value.businessDate), [
        from,
        from.addDays(1),
        from.addDays(2),
        to,
      ]);
      expect(result.every((value) => value.record == null), isTrue);
      expect(result.map((value) => value.source), [
        DailyRequirementSource.lifecycleExcluded,
        DailyRequirementSource.lifecycleExcluded,
        DailyRequirementSource.scheduled,
        DailyRequirementSource.scheduled,
      ]);
      expect(scheduleRepository.requests, [_request(from, to)]);
      expect(pauseRepository.requests, [_request(from, to)]);
      expect(recordRepository.requests, [_request(from, to)]);
      expect(() => result.clear(), throwsUnsupportedError);
      expect(schedules, [schedule]);
      expect(pauses, isEmpty);
      expect(records, isEmpty);
    },
  );

  test(
    'combines schedule versions, pauses, and records without mutating inputs',
    () async {
      final first = _schedule(
        id: 'schedule-1',
        effectiveFrom: from,
        effectiveUntil: from.addDays(2),
        dailyTargetValueMilli: 10000,
      );
      final second = _schedule(
        id: 'schedule-2',
        effectiveFrom: from.addDays(2),
        dailyTargetValueMilli: 20000,
      );
      final pause = _pause(startsOn: from.addDays(1), endsOn: from.addDays(1));
      final record = _record(businessDate: from.addDays(2));
      final schedules = [first, second];
      final pauses = [pause];
      final records = [record];
      final schedulesBefore = List.of(schedules);
      final pausesBefore = List.of(pauses);
      final recordsBefore = List.of(records);
      final service = HistoryProjectionService(
        scheduleRepository: _ScheduleFake(schedules: schedules),
        pauseRepository: _PauseFake(pauses: pauses),
        recordRepository: _RecordFake(records: records),
      );

      final result = await service.projectDailyRange(
        habitId: 'habit-1',
        habitStartsOn: from,
        fromInclusive: from,
        toInclusive: to,
      );

      expect(result.map((value) => value.scheduleId), [
        'schedule-1',
        'schedule-1',
        'schedule-2',
        'schedule-2',
      ]);
      expect(result.map((value) => value.dailyTargetValueMilli), [
        10000,
        10000,
        20000,
        20000,
      ]);
      expect(result.map((value) => value.source), [
        DailyRequirementSource.scheduled,
        DailyRequirementSource.paused,
        DailyRequirementSource.scheduled,
        DailyRequirementSource.scheduled,
      ]);
      expect(result[2].record, same(record));
      expect(schedules, schedulesBefore);
      expect(pauses, pausesBefore);
      expect(records, recordsBefore);
    },
  );

  test(
    'projects an entirely pre-start range with the first schedule',
    () async {
      final startsOn = BusinessDate.parse('2026-08-10');
      final historyRecord = _record(businessDate: from.addDays(1));
      final scheduleRepository = _ScheduleFake(
        schedules: [_schedule(effectiveFrom: startsOn)],
        filterByRange: true,
      );
      final service = HistoryProjectionService(
        scheduleRepository: scheduleRepository,
        pauseRepository: _PauseFake(pauses: const []),
        recordRepository: _RecordFake(records: [historyRecord]),
      );

      final result = await service.projectDailyRange(
        habitId: 'habit-1',
        habitStartsOn: startsOn,
        fromInclusive: from,
        toInclusive: from.addDays(2),
      );

      expect(result, hasLength(3));
      expect(
        result.map((day) => day.source),
        everyElement(DailyRequirementSource.lifecycleExcluded),
      );
      expect(result[1].record, same(historyRecord));
      expect(scheduleRepository.requests, [_request(from, startsOn)]);
    },
  );

  test(
    'returns an immutable empty result for an inverted range without reads',
    () async {
      final scheduleRepository = _ScheduleFake(schedules: const []);
      final pauseRepository = _PauseFake(pauses: const []);
      final recordRepository = _RecordFake(records: const []);
      final service = HistoryProjectionService(
        scheduleRepository: scheduleRepository,
        pauseRepository: pauseRepository,
        recordRepository: recordRepository,
      );

      final result = await service.projectDailyRange(
        habitId: 'habit-1',
        habitStartsOn: from,
        fromInclusive: to,
        toInclusive: from,
      );

      expect(result, isEmpty);
      expect(() => result.add(_requirement(from)), throwsUnsupportedError);
      expect(scheduleRepository.requests, isEmpty);
      expect(pauseRepository.requests, isEmpty);
      expect(recordRepository.requests, isEmpty);
    },
  );

  test('rejects a blank habit locally without reads', () async {
    final scheduleRepository = _ScheduleFake(schedules: const []);
    final pauseRepository = _PauseFake(pauses: const []);
    final recordRepository = _RecordFake(records: const []);
    final service = HistoryProjectionService(
      scheduleRepository: scheduleRepository,
      pauseRepository: pauseRepository,
      recordRepository: recordRepository,
    );

    await expectLater(
      service.projectDailyRange(
        habitId: '   ',
        habitStartsOn: from,
        fromInclusive: from,
        toInclusive: to,
      ),
      throwsArgumentError,
    );
    expect(scheduleRepository.requests, isEmpty);
    expect(pauseRepository.requests, isEmpty);
    expect(recordRepository.requests, isEmpty);
  });

  test(
    'a true absence of schedules fails after the three bounded reads',
    () async {
      final scheduleRepository = _ScheduleFake(schedules: const []);
      final pauseRepository = _PauseFake(pauses: const []);
      final recordRepository = _RecordFake(records: const []);
      final service = HistoryProjectionService(
        scheduleRepository: scheduleRepository,
        pauseRepository: pauseRepository,
        recordRepository: recordRepository,
      );

      await expectLater(
        service.projectDailyRange(
          habitId: 'habit-1',
          habitStartsOn: from,
          fromInclusive: from,
          toInclusive: to,
        ),
        throwsStateError,
      );
      expect(scheduleRepository.requests, hasLength(1));
      expect(pauseRepository.requests, hasLength(1));
      expect(recordRepository.requests, hasLength(1));
    },
  );

  test('projector failures expose schedule gaps and overlaps', () async {
    final cases = <({String name, List<HabitScheduleVersion> schedules})>[
      (
        name: 'gap',
        schedules: [
          _schedule(effectiveFrom: from, effectiveUntil: from.addDays(1)),
          _schedule(id: 'schedule-2', effectiveFrom: from.addDays(2)),
        ],
      ),
      (
        name: 'overlap',
        schedules: [
          _schedule(effectiveFrom: from, effectiveUntil: from.addDays(3)),
          _schedule(id: 'schedule-2', effectiveFrom: from.addDays(2)),
        ],
      ),
    ];

    for (final testCase in cases) {
      final scheduleRepository = _ScheduleFake(schedules: testCase.schedules);
      final pauseRepository = _PauseFake(pauses: const []);
      final recordRepository = _RecordFake(records: const []);
      final service = HistoryProjectionService(
        scheduleRepository: scheduleRepository,
        pauseRepository: pauseRepository,
        recordRepository: recordRepository,
      );

      await expectLater(
        service.projectDailyRange(
          habitId: 'habit-1',
          habitStartsOn: from,
          fromInclusive: from,
          toInclusive: to,
        ),
        throwsStateError,
        reason: testCase.name,
      );
      expect(scheduleRepository.requests, hasLength(1), reason: testCase.name);
      expect(pauseRepository.requests, hasLength(1), reason: testCase.name);
      expect(recordRepository.requests, hasLength(1), reason: testCase.name);
    }
  });

  test(
    'repository errors pass through and stop subsequent sequential reads',
    () async {
      for (final stage in ['schedule', 'pause', 'record']) {
        final failure = StateError('$stage failed');
        final scheduleRepository = _ScheduleFake(
          schedules: [_schedule(effectiveFrom: from)],
          failure: stage == 'schedule' ? failure : null,
        );
        final pauseRepository = _PauseFake(
          pauses: const [],
          failure: stage == 'pause' ? failure : null,
        );
        final recordRepository = _RecordFake(
          records: const [],
          failure: stage == 'record' ? failure : null,
        );
        final service = HistoryProjectionService(
          scheduleRepository: scheduleRepository,
          pauseRepository: pauseRepository,
          recordRepository: recordRepository,
        );

        await expectLater(
          service.projectDailyRange(
            habitId: 'habit-1',
            habitStartsOn: from,
            fromInclusive: from,
            toInclusive: to,
          ),
          throwsA(same(failure)),
          reason: stage,
        );
        expect(scheduleRepository.requests, hasLength(1), reason: stage);
        expect(
          pauseRepository.requests,
          hasLength(stage == 'schedule' ? 0 : 1),
          reason: stage,
        );
        expect(
          recordRepository.requests,
          hasLength(stage == 'record' ? 1 : 0),
          reason: stage,
        );
      }
    },
  );
}

typedef _RangeRequest = ({
  String habitId,
  BusinessDate fromInclusive,
  BusinessDate toInclusive,
});

_RangeRequest _request(BusinessDate from, BusinessDate to) =>
    (habitId: 'habit-1', fromInclusive: from, toInclusive: to);

final class _ScheduleFake implements ScheduleRepository {
  _ScheduleFake({
    required this.schedules,
    this.failure,
    this.filterByRange = false,
  });

  final List<HabitScheduleVersion> schedules;
  final Object? failure;
  final bool filterByRange;
  final List<_RangeRequest> requests = [];

  @override
  Future<List<HabitScheduleVersion>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    requests.add((
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    ));
    if (failure != null) throw failure!;
    if (!filterByRange) return List.unmodifiable(schedules);
    return List.unmodifiable(
      schedules.where(
        (schedule) =>
            schedule.effectiveFrom <= toInclusive &&
            (schedule.effectiveUntil == null ||
                schedule.effectiveUntil! > fromInclusive),
      ),
    );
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

final class _PauseFake implements PauseRepository {
  _PauseFake({required this.pauses, this.failure});
  final List<HabitPause> pauses;
  final Object? failure;
  final List<_RangeRequest> requests = [];

  @override
  Future<List<HabitPause>> listInRange({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  }) async {
    requests.add((
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    ));
    if (failure != null) throw failure!;
    return List.unmodifiable(pauses);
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
  Future<HabitPause?> findOnDate({
    required String habitId,
    required BusinessDate onDate,
  }) => throw UnsupportedError('not used');
  @override
  Future<int> countAvailableDaysInWeek({
    required String habitId,
    required BusinessDate weekStartsOn,
    required BusinessDate habitStartsOn,
  }) => throw UnsupportedError('not used');
}

final class _RecordFake implements RecordRepository {
  _RecordFake({required this.records, this.failure});
  final List<HabitRecord> records;
  final Object? failure;
  final List<_RangeRequest> requests = [];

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
    requests.add((
      habitId: habitId,
      fromInclusive: fromInclusive,
      toInclusive: toInclusive,
    ));
    if (failure != null) throw failure!;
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

HabitScheduleVersion _schedule({
  String id = 'schedule-1',
  required BusinessDate effectiveFrom,
  BusinessDate? effectiveUntil,
  int dailyTargetValueMilli = 10000,
}) => HabitScheduleVersion(
  id: id,
  habitId: 'habit-1',
  kind: ScheduleKind.weekdays,
  weekdaysMask: 0x7f,
  weeklyTargetDays: 7,
  dailyTargetValueMilli: dailyTargetValueMilli,
  effectiveFrom: effectiveFrom,
  effectiveUntil: effectiveUntil,
  createdAtUtc: DateTime.utc(2026, 8, 1),
);

HabitPause _pause({required BusinessDate startsOn, BusinessDate? endsOn}) =>
    HabitPause(
      id: 'pause-1',
      habitId: 'habit-1',
      startsOn: startsOn,
      endsOn: endsOn,
      createdAtUtc: DateTime.utc(2026, 8, 1),
    );

HabitRecord _record({required BusinessDate businessDate}) => HabitRecord(
  habitId: 'habit-1',
  businessDate: businessDate,
  valueMilli: 20000,
  isComplete: true,
  timezoneId: 'Asia/Shanghai',
  utcOffsetMinutes: 480,
  createdAtUtc: DateTime.utc(2026, 8, 1),
  updatedAtUtc: DateTime.utc(2026, 8, 1),
  writeSource: WriteSource.app,
);

DailyRequirement _requirement(BusinessDate date) => DailyRequirement(
  habitId: 'habit-1',
  businessDate: date,
  scheduleId: 'schedule-1',
  scheduleKind: ScheduleKind.weekdays,
  weeklyTargetDays: 7,
  dailyTargetValueMilli: 10000,
  eligibleForProgress: true,
  required: true,
  source: DailyRequirementSource.scheduled,
  record: null,
);
