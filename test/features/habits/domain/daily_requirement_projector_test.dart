import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/daily_requirement_projector.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const projector = DailyRequirementProjector();

  test('weekdays marks only selected weekdays as required', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-04'),
      scheduleVersions: [
        _weekdaysSchedule(weekdaysMask: 1 << (DateTime.monday - 1)),
      ],
      pauses: const [],
      records: const [],
    );

    expect(result, hasLength(2));
    expect(
      result[0],
      isA<DailyRequirement>()
          .having(
            (day) => day.businessDate,
            'businessDate',
            _date('2026-08-03'),
          )
          .having((day) => day.required, 'required', isTrue)
          .having(
            (day) => day.eligibleForProgress,
            'eligibleForProgress',
            isTrue,
          )
          .having(
            (day) => day.dailyTargetValueMilli,
            'dailyTargetValueMilli',
            10000,
          )
          .having(
            (day) => day.source,
            'source',
            DailyRequirementSource.scheduled,
          )
          .having(
            (day) => day.excludedFromProgress,
            'excludedFromProgress',
            isFalse,
          )
          .having((day) => day.record, 'record', isNull),
    );
    expect(result[1].required, isFalse);
    expect(result[1].eligibleForProgress, isFalse);
    expect(result[1].source, DailyRequirementSource.offSchedule);
    expect(result[1].excludedFromProgress, isTrue);
  });

  test('weekly quota days are eligible but never hard daily requirements', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-09'),
      scheduleVersions: [_quotaSchedule()],
      pauses: [_pause(startsOn: '2026-08-05', endsOn: '2026-08-05')],
      records: const [],
    );

    expect(result, hasLength(7));
    for (final day in result.where(
      (day) => day.businessDate != _date('2026-08-05'),
    )) {
      expect(day.scheduleKind, ScheduleKind.weeklyQuota);
      expect(day.weeklyTargetDays, 4);
      expect(day.required, isFalse);
      expect(day.eligibleForProgress, isTrue);
      expect(day.source, DailyRequirementSource.scheduled);
      expect(day.excludedFromProgress, isFalse);
    }
    expect(result[2].required, isFalse);
    expect(result[2].eligibleForProgress, isFalse);
    expect(result[2].source, DailyRequirementSource.paused);
    expect(result[2].excludedFromProgress, isTrue);
  });

  test('DailyRequirement rejects inconsistent public states', () {
    final invalidCalls = <DailyRequirement Function()>[
      () => _requirement(
        eligibleForProgress: false,
        required: true,
        source: DailyRequirementSource.offSchedule,
      ),
      () => _requirement(
        eligibleForProgress: true,
        required: false,
        source: DailyRequirementSource.paused,
      ),
      () => _requirement(
        eligibleForProgress: false,
        required: false,
        source: DailyRequirementSource.scheduled,
      ),
      () => _requirement(
        scheduleKind: ScheduleKind.weeklyQuota,
        eligibleForProgress: true,
        required: true,
        source: DailyRequirementSource.scheduled,
      ),
    ];

    for (final call in invalidCalls) {
      expect(call, throwsArgumentError);
    }
  });

  test('eligible weekdays cannot opt out of being required', () {
    expect(
      () => _requirement(
        eligibleForProgress: true,
        required: false,
        source: DailyRequirementSource.scheduled,
      ),
      throwsArgumentError,
    );
  });

  test('DailyRequirement rejects a blank habit id', () {
    expect(
      () => _requirement(
        habitId: '  ',
        eligibleForProgress: true,
        required: true,
        source: DailyRequirementSource.scheduled,
      ),
      throwsArgumentError,
    );
  });

  test('DailyRequirement rejects a record from another habit or date', () {
    final businessDate = _date('2026-08-03');
    final invalidRecords = [
      _record('2026-08-03', habitId: 'habit-2'),
      _record('2026-08-04'),
    ];

    for (final record in invalidRecords) {
      expect(
        () => _requirement(
          businessDate: businessDate,
          record: record,
          eligibleForProgress: true,
          required: true,
          source: DailyRequirementSource.scheduled,
        ),
        throwsArgumentError,
      );
    }
  });

  test('excludedFromProgress is derived from eligibility', () {
    final eligible = _requirement(
      eligibleForProgress: true,
      required: true,
      source: DailyRequirementSource.scheduled,
    );
    final excluded = _requirement(
      eligibleForProgress: false,
      required: false,
      source: DailyRequirementSource.offSchedule,
    );

    expect(eligible.excludedFromProgress, isFalse);
    expect(excluded.excludedFromProgress, isTrue);
  });

  test('closed pauses exclude both inclusive boundary dates', () {
    final pausedRecord = _record('2026-08-04', isComplete: true);
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-06'),
      scheduleVersions: [_weekdaysSchedule(weekdaysMask: 0x7f)],
      pauses: [_pause(startsOn: '2026-08-04', endsOn: '2026-08-05')],
      records: [pausedRecord],
    );

    expect(result.map((day) => day.source), [
      DailyRequirementSource.scheduled,
      DailyRequirementSource.paused,
      DailyRequirementSource.paused,
      DailyRequirementSource.scheduled,
    ]);
    expect(result[1].record, same(pausedRecord));
    expect(result[1].excludedFromProgress, isTrue);
    expect(result[1].required, isFalse);
  });

  test('open pause is bounded by the requested projection range', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-05'),
      scheduleVersions: [_weekdaysSchedule(weekdaysMask: 0x7f)],
      pauses: [_pause(startsOn: '2026-08-04')],
      records: const [],
    );

    expect(result, hasLength(3));
    expect(result.map((day) => day.source), [
      DailyRequirementSource.scheduled,
      DailyRequirementSource.paused,
      DailyRequirementSource.paused,
    ]);
  });

  test('dates before the habit start are lifecycle excluded', () {
    final startsOn = _date('2026-08-05');
    final beforeStartRecord = _record('2026-08-04', isComplete: true);

    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: startsOn,
      from: _date('2026-08-03'),
      to: _date('2026-08-07'),
      scheduleVersions: [
        _weekdaysSchedule(
          effectiveFrom: startsOn.toString(),
          weekdaysMask: 0x7f,
        ),
      ],
      pauses: const [],
      records: [beforeStartRecord],
    );

    expect(result, hasLength(5));
    expect(
      result.take(2).map((day) => day.source),
      everyElement(DailyRequirementSource.lifecycleExcluded),
    );
    expect(result.take(2).every((day) => !day.eligibleForProgress), isTrue);
    expect(result[1].record, same(beforeStartRecord));
    expect(result.skip(2).every((day) => day.eligibleForProgress), isTrue);
  });

  test('rejects duplicate schedule and pause ids before projection', () {
    final schedule = _weekdaysSchedule(weekdaysMask: 0x7f);
    final pause = _pause(startsOn: '2026-08-03', endsOn: '2026-08-03');

    expect(
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-03'),
        to: _date('2026-08-03'),
        scheduleVersions: [schedule, schedule],
        pauses: const [],
        records: const [],
      ),
      throwsStateError,
    );
    expect(
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-03'),
        to: _date('2026-08-03'),
        scheduleVersions: [schedule],
        pauses: [pause, pause],
        records: const [],
      ),
      throwsStateError,
    );
  });

  test('effectiveUntil is exclusive at a schedule version boundary', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-04'),
      to: _date('2026-08-05'),
      scheduleVersions: [
        _weekdaysSchedule(
          id: 'schedule-old',
          effectiveUntil: '2026-08-05',
          weekdaysMask: 0x7f,
          dailyTargetValueMilli: 10000,
        ),
        _weekdaysSchedule(
          id: 'schedule-new',
          effectiveFrom: '2026-08-05',
          weekdaysMask: 0x7f,
          dailyTargetValueMilli: 20000,
        ),
      ],
      pauses: const [],
      records: const [],
    );

    expect(result.map((day) => day.scheduleId), [
      'schedule-old',
      'schedule-new',
    ]);
    expect(result.map((day) => day.dailyTargetValueMilli), [10000, 20000]);
  });

  test('radix normalization orders dates across the high-byte boundary', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('0127-12-31'),
      from: _date('0128-01-01'),
      to: _date('0128-01-01'),
      scheduleVersions: [
        _weekdaysSchedule(
          id: 'schedule-new-century',
          effectiveFrom: '0128-01-01',
          weekdaysMask: 0x7f,
        ),
        _weekdaysSchedule(
          id: 'schedule-old-century',
          effectiveFrom: '0127-12-31',
          effectiveUntil: '0128-01-01',
          weekdaysMask: 0x7f,
        ),
      ],
      pauses: const [],
      records: const [],
    );

    expect(result.single.scheduleId, 'schedule-new-century');
  });

  test('an inverted range is empty without requiring schedules', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-04'),
      to: _date('2026-08-03'),
      scheduleVersions: const [],
      pauses: const [],
      records: const [],
    );

    expect(result, isEmpty);
  });

  test('a single-day range emits exactly one day even without a record', () {
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-03'),
      scheduleVersions: [_weekdaysSchedule(weekdaysMask: 0x7f)],
      pauses: const [],
      records: const [],
    );

    expect(result, hasLength(1));
    expect(result.single.businessDate, _date('2026-08-03'));
    expect(result.single.record, isNull);
  });

  test('off-schedule record remains observable but is excluded', () {
    final offScheduleRecord = _record('2026-08-04', isComplete: true);
    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-04'),
      to: _date('2026-08-04'),
      scheduleVersions: [
        _weekdaysSchedule(weekdaysMask: 1 << (DateTime.monday - 1)),
      ],
      pauses: const [],
      records: [offScheduleRecord],
    );

    expect(result.single.record, same(offScheduleRecord));
    expect(result.single.source, DailyRequirementSource.offSchedule);
    expect(result.single.required, isFalse);
    expect(result.single.eligibleForProgress, isFalse);
    expect(result.single.excludedFromProgress, isTrue);
  });

  test('duplicate record dates fail in both input orders', () {
    final incomplete = _record('2026-08-03');
    final complete = _record('2026-08-03', isComplete: true);

    for (final records in [
      [incomplete, complete],
      [complete, incomplete],
    ]) {
      expect(
        () => projector.project(
          habitId: 'habit-1',
          habitStartsOn: _date('2026-08-03'),
          from: _date('2026-08-03'),
          to: _date('2026-08-03'),
          scheduleVersions: [_weekdaysSchedule(weekdaysMask: 0x7f)],
          pauses: const [],
          records: records,
        ),
        throwsStateError,
      );
    }
  });

  test('schedule gaps fail instead of silently choosing a version', () {
    expect(
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-05'),
        to: _date('2026-08-05'),
        scheduleVersions: [
          _weekdaysSchedule(id: 'before-gap', effectiveUntil: '2026-08-05'),
          _weekdaysSchedule(id: 'after-gap', effectiveFrom: '2026-08-06'),
        ],
        pauses: const [],
        records: const [],
      ),
      throwsStateError,
    );
  });

  test('overlapping schedule versions fail instead of selecting one', () {
    expect(
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-05'),
        to: _date('2026-08-05'),
        scheduleVersions: [
          _weekdaysSchedule(id: 'overlap-a', effectiveUntil: '2026-08-07'),
          _weekdaysSchedule(id: 'overlap-b', effectiveFrom: '2026-08-05'),
        ],
        pauses: const [],
        records: const [],
      ),
      throwsStateError,
    );
  });

  test('rejects schedule, pause, and record data from another habit', () {
    final validSchedule = _weekdaysSchedule(weekdaysMask: 0x7f);
    final calls = <List<DailyRequirement> Function()>[
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-03'),
        to: _date('2026-08-03'),
        scheduleVersions: [_weekdaysSchedule(habitId: 'habit-2')],
        pauses: const [],
        records: const [],
      ),
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-03'),
        to: _date('2026-08-03'),
        scheduleVersions: [validSchedule],
        pauses: [_pause(habitId: 'habit-2', startsOn: '2026-08-03')],
        records: const [],
      ),
      () => projector.project(
        habitId: 'habit-1',
        habitStartsOn: _date('2026-08-03'),
        from: _date('2026-08-03'),
        to: _date('2026-08-03'),
        scheduleVersions: [validSchedule],
        pauses: const [],
        records: [_record('2026-08-03', habitId: 'habit-2')],
      ),
    ];

    for (final call in calls) {
      expect(call, throwsArgumentError);
    }
  });

  test('does not reorder or mutate any input list', () {
    final scheduleVersions = <HabitScheduleVersion>[
      _weekdaysSchedule(
        id: 'schedule-new',
        effectiveFrom: '2026-08-05',
        weekdaysMask: 0x7f,
      ),
      _weekdaysSchedule(
        id: 'schedule-old',
        effectiveUntil: '2026-08-05',
        weekdaysMask: 0x7f,
      ),
    ];
    final pauses = <HabitPause>[
      _pause(startsOn: '2026-08-05', endsOn: '2026-08-05'),
      _pause(startsOn: '2026-08-03', endsOn: '2026-08-03', id: 'pause-2'),
    ];
    final records = <HabitRecord>[_record('2026-08-05'), _record('2026-08-03')];
    final scheduleSnapshot = List<HabitScheduleVersion>.of(scheduleVersions);
    final pauseSnapshot = List<HabitPause>.of(pauses);
    final recordSnapshot = List<HabitRecord>.of(records);

    final result = projector.project(
      habitId: 'habit-1',
      habitStartsOn: _date('2026-08-03'),
      from: _date('2026-08-03'),
      to: _date('2026-08-05'),
      scheduleVersions: scheduleVersions,
      pauses: pauses,
      records: records,
    );

    expect(result, hasLength(3));
    expect(scheduleVersions, scheduleSnapshot);
    expect(pauses, pauseSnapshot);
    expect(records, recordSnapshot);
  });
}

BusinessDate _date(String value) => BusinessDate.parse(value);

HabitScheduleVersion _weekdaysSchedule({
  String id = 'schedule-1',
  String habitId = 'habit-1',
  String effectiveFrom = '2026-08-03',
  String? effectiveUntil,
  int weekdaysMask = 0x1f,
  int dailyTargetValueMilli = 10000,
}) {
  return HabitScheduleVersion(
    id: id,
    habitId: habitId,
    kind: ScheduleKind.weekdays,
    weekdaysMask: weekdaysMask,
    weeklyTargetDays: _setBitCount(weekdaysMask),
    dailyTargetValueMilli: dailyTargetValueMilli,
    effectiveFrom: _date(effectiveFrom),
    effectiveUntil: effectiveUntil == null ? null : _date(effectiveUntil),
    createdAtUtc: DateTime.utc(2026, 8, 1),
  );
}

HabitScheduleVersion _quotaSchedule({
  String id = 'quota-1',
  String habitId = 'habit-1',
  String effectiveFrom = '2026-08-03',
  int weeklyTargetDays = 4,
  int dailyTargetValueMilli = 10000,
}) {
  return HabitScheduleVersion(
    id: id,
    habitId: habitId,
    kind: ScheduleKind.weeklyQuota,
    weekdaysMask: 0,
    weeklyTargetDays: weeklyTargetDays,
    dailyTargetValueMilli: dailyTargetValueMilli,
    effectiveFrom: _date(effectiveFrom),
    createdAtUtc: DateTime.utc(2026, 8, 1),
  );
}

HabitPause _pause({
  String id = 'pause-1',
  String habitId = 'habit-1',
  required String startsOn,
  String? endsOn,
}) {
  return HabitPause(
    id: id,
    habitId: habitId,
    startsOn: _date(startsOn),
    endsOn: endsOn == null ? null : _date(endsOn),
    createdAtUtc: DateTime.utc(2026, 8, 1),
  );
}

HabitRecord _record(
  String businessDate, {
  String habitId = 'habit-1',
  bool isComplete = false,
}) {
  return HabitRecord(
    habitId: habitId,
    businessDate: _date(businessDate),
    valueMilli: isComplete ? 10000 : 1000,
    isComplete: isComplete,
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026, 8, 1),
    updatedAtUtc: DateTime.utc(2026, 8, 1),
    writeSource: WriteSource.app,
  );
}

int _setBitCount(int value) {
  var remaining = value;
  var count = 0;
  while (remaining != 0) {
    count += remaining & 1;
    remaining >>= 1;
  }
  return count;
}

DailyRequirement _requirement({
  String habitId = 'habit-1',
  BusinessDate? businessDate,
  ScheduleKind scheduleKind = ScheduleKind.weekdays,
  required bool eligibleForProgress,
  required bool required,
  required DailyRequirementSource source,
  HabitRecord? record,
}) {
  return DailyRequirement(
    habitId: habitId,
    businessDate: businessDate ?? _date('2026-08-03'),
    scheduleId: 'schedule-1',
    scheduleKind: scheduleKind,
    weeklyTargetDays: scheduleKind == ScheduleKind.weeklyQuota ? 4 : 1,
    dailyTargetValueMilli: 10000,
    eligibleForProgress: eligibleForProgress,
    required: required,
    source: source,
    record: record,
  );
}
