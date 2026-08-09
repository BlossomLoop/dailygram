import 'dart:convert';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const planner = ReminderPlanner();

  test('plans at most three primary times and follows only the last one', () {
    final result = planner.plan(
      _planning(
        nowUtc: DateTime.utc(2026, 8, 2, 23),
        habits: [
          _habitSnapshot(
            minutes: [480, 720, 1080],
            followUpCount: 2,
            followUpInterval: 30,
          ),
        ],
      ),
    );
    final monday = result.candidates
        .where((plan) => plan.businessDate == _date('2026-08-03'))
        .toList();

    expect(
      monday.where((plan) => plan.kind == ReminderKind.primary),
      hasLength(3),
    );
    expect(
      monday
          .where((plan) => plan.kind == ReminderKind.followUp)
          .map((plan) => plan.fireAtUtc),
      [DateTime.utc(2026, 8, 3, 10, 30), DateTime.utc(2026, 8, 3, 11)],
    );
  });

  test(
    'maps rollover wall times and excludes a follow-up crossing the business day',
    () {
      final result = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3, 12),
          rolloverMinute: 240,
          habits: [
            _habitSnapshot(
              minutes: [180],
              followUpCount: 2,
              followUpInterval: 60,
            ),
          ],
        ),
      );
      final monday = result.candidates
          .where((plan) => plan.businessDate == _date('2026-08-03'))
          .toList();

      expect(monday.map((plan) => plan.fireAtUtc), [
        DateTime.utc(2026, 8, 3, 19),
      ]);
    },
  );

  test(
    'uses first valid instant for a DST gap and earlier instant for overlap',
    () {
      final spring = planner.plan(
        _planning(
          timezoneId: 'America/New_York',
          nowUtc: DateTime.utc(2026, 3, 7),
          habits: [
            _habitSnapshot(minutes: [150]),
          ],
        ),
      );
      final fall = planner.plan(
        _planning(
          timezoneId: 'America/New_York',
          nowUtc: DateTime.utc(2026, 10, 31),
          habits: [
            _habitSnapshot(minutes: [90]),
          ],
        ),
      );

      expect(
        spring.candidates
            .firstWhere((p) => p.businessDate == _date('2026-03-08'))
            .fireAtUtc,
        DateTime.utc(2026, 3, 8, 7),
      );
      expect(
        fall.candidates
            .firstWhere((p) => p.businessDate == _date('2026-11-01'))
            .fireAtUtc,
        DateTime.utc(2026, 11, 1, 5, 30),
      );
    },
  );

  test(
    'replans the same wall time in a new IANA timezone without backfill',
    () {
      final shanghai = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 2, 20),
          habits: [
            _habitSnapshot(minutes: [480]),
          ],
        ),
      );
      final newYork = planner.plan(
        _planning(
          timezoneId: 'America/New_York',
          nowUtc: DateTime.utc(2026, 8, 2, 20),
          habits: [
            _habitSnapshot(minutes: [480]),
          ],
        ),
      );

      expect(shanghai.candidates.first.fireAtUtc, DateTime.utc(2026, 8, 3));
      expect(newYork.candidates.first.fireAtUtc, DateTime.utc(2026, 8, 3, 12));
      expect(
        shanghai.candidates.every(
          (plan) => plan.fireAtUtc.isAfter(DateTime.utc(2026, 8, 2, 20)),
        ),
        isTrue,
      );
    },
  );

  test('keeps multiple gap wall times that resolve to the same instant', () {
    final result = planner.plan(
      _planning(
        timezoneId: 'America/New_York',
        nowUtc: DateTime.utc(2026, 3, 7),
        habits: [
          _habitSnapshot(minutes: [135, 150]),
        ],
      ),
    );
    final gapPlans = result.candidates
        .where((plan) => plan.businessDate == _date('2026-03-08'))
        .toList();

    expect(gapPlans, hasLength(2));
    expect(gapPlans.map((plan) => plan.fireAtUtc).toSet(), {
      DateTime.utc(2026, 3, 8, 7),
    });
    expect(gapPlans.map((plan) => plan.expiresAtUtc).toSet(), hasLength(1));
    expect(
      gapPlans.every((plan) => plan.expiresAtUtc.isAfter(plan.fireAtUtc)),
      isTrue,
    );
  });

  test('skips a DST-shifted candidate with no positive display window', () {
    final result = planner.plan(
      _planning(
        timezoneId: 'America/New_York',
        nowUtc: DateTime.utc(2026, 3, 7),
        rolloverMinute: 150,
        habits: [
          _habitSnapshot(id: 'gap', minutes: [135]),
          _habitSnapshot(id: 'healthy', minutes: [600]),
        ],
      ),
    );

    expect(
      result.candidates.any(
        (plan) =>
            plan.habitId == 'gap' && plan.businessDate == _date('2026-03-07'),
      ),
      isFalse,
    );
    expect(result.candidates.any((plan) => plan.habitId == 'healthy'), isTrue);
  });

  test('follow-ups derive from the actual last primary across rollover', () {
    final result = planner.plan(
      _planning(
        nowUtc: DateTime.utc(2026, 8, 3),
        rolloverMinute: 240,
        habits: [
          _habitSnapshot(
            minutes: [180, 1080],
            followUpCount: 1,
            followUpInterval: 30,
          ),
        ],
      ),
    );
    final mondayFollowUp = result.candidates.singleWhere(
      (plan) =>
          plan.businessDate == _date('2026-08-03') &&
          plan.kind == ReminderKind.followUp,
    );

    expect(mondayFollowUp.fireAtUtc, DateTime.utc(2026, 8, 3, 19, 30));
    expect(mondayFollowUp.sourceTimeId, 'habit-1-time-0');
  });

  test(
    'plans seven local natural dates and uses next-week schedule on Monday',
    () {
      final result = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 7, 23),
          habits: [
            _habitSnapshot(
              minutes: [480],
              schedules: [
                _weekdays('old', '2026-08-03', 0x7f, until: '2026-08-10'),
                _weekdays('new', '2026-08-10', 1),
              ],
            ),
          ],
        ),
      );

      expect(result.candidates.map((plan) => plan.businessDate).toSet(), {
        _date('2026-08-08'),
        _date('2026-08-09'),
        _date('2026-08-10'),
      });
    },
  );

  test(
    'completion removes the day and undoing completion restores future items',
    () {
      final complete = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3),
          habits: [
            _habitSnapshot(minutes: [1080], records: [_record('2026-08-03')]),
          ],
        ),
      );
      final undone = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3),
          habits: [
            _habitSnapshot(minutes: [1080]),
          ],
        ),
      );

      expect(
        complete.candidates.any((p) => p.businessDate == _date('2026-08-03')),
        isFalse,
      );
      expect(
        undone.candidates.any((p) => p.businessDate == _date('2026-08-03')),
        isTrue,
      );
    },
  );

  test('window is seven device-local natural dates despite rollover', () {
    final result = planner.plan(
      _planning(
        nowUtc: DateTime.utc(2026, 8, 2, 17),
        rolloverMinute: 240,
        habits: [
          _habitSnapshot(minutes: [1200]),
        ],
      ),
    );
    final dates = result.candidates.map((plan) => plan.businessDate).toSet();

    expect(dates, contains(_date('2026-08-09')));
    expect(dates, isNot(contains(_date('2026-08-10'))));
    expect(dates, hasLength(7));
  });

  test('a reminder exactly at capture time is not planned', () {
    final result = planner.plan(
      _planning(
        nowUtc: DateTime.utc(2026, 8, 3),
        habits: [
          _habitSnapshot(minutes: [480]),
        ],
      ),
    );

    expect(
      result.candidates.any(
        (plan) => plan.fireAtUtc == DateTime.utc(2026, 8, 3),
      ),
      isFalse,
    );
  });

  test(
    'expiry is the earliest of next item, 120 minutes, and business-day end',
    () {
      final result = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3),
          rolloverMinute: 240,
          habits: [
            _habitSnapshot(minutes: [1080, 1140]),
          ],
        ),
      );
      final monday = result.candidates
          .where((p) => p.businessDate == _date('2026-08-03'))
          .toList();

      expect(monday[0].expiresAtUtc, monday[1].fireAtUtc);
      expect(monday[1].expiresAtUtc, DateTime.utc(2026, 8, 3, 13));
    },
  );

  test(
    'capacity gives each habit its nearest item before globally filling',
    () {
      final result = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3),
          capacity: 3,
          habits: [
            _habitSnapshot(id: 'a', minutes: [540, 600]),
            _habitSnapshot(id: 'b', minutes: [720, 780]),
          ],
        ),
      );

      expect(result.withinCapacity, hasLength(3));
      expect(result.withinCapacity.map((plan) => plan.habitId).toSet(), {
        'a',
        'b',
      });
      expect(result.deferredCount, result.candidates.length - 3);
      expect(
        result.candidates.map((plan) => plan.id).toList(),
        orderedEquals([...result.candidates.map((p) => p.id)]..sort()),
      );
    },
  );

  test(
    'when habits exceed capacity selection is deterministic by fire then id',
    () {
      final result = planner.plan(
        _planning(
          nowUtc: DateTime.utc(2026, 8, 3),
          capacity: 1,
          habits: [
            _habitSnapshot(id: 'b'),
            _habitSnapshot(id: 'a'),
          ],
        ),
      );

      expect(result.withinCapacity.single.habitId, 'a');
    },
  );

  test(
    'payload is minimal, revisioned, bounded, and anonymous when requested',
    () {
      final visible = planner
          .plan(
            _planning(
              nowUtc: DateTime.utc(2026, 8, 3),
              habits: [_habitSnapshot()],
            ),
          )
          .candidates
          .first;
      final anonymous = planner
          .plan(
            _planning(
              nowUtc: DateTime.utc(2026, 8, 3),
              habits: [_habitSnapshot(anonymous: true, revision: 7)],
            ),
          )
          .candidates
          .first;

      expect(jsonDecode(visible.payloadJson), {
        'id': visible.id,
        'habit_id': 'habit-1',
        'habit_name': 'Exercise',
        'kind': 'primary',
        'business_date': visible.businessDate.toString(),
        'payload_version': 1,
        'schedule_revision': 1,
      });
      expect(jsonDecode(anonymous.payloadJson)['habit_name'], isNull);
      expect(anonymous.scheduleRevision, 7);
      expect(
        utf8.encode(anonymous.payloadJson).length,
        lessThanOrEqualTo(1024),
      );
    },
  );

  test('timezone database is authoritative and accepts the UTC IANA alias', () {
    final utc = planner.plan(
      _planning(
        timezoneId: 'UTC',
        nowUtc: DateTime.utc(2026, 8, 3),
        habits: [
          _habitSnapshot(minutes: [60]),
        ],
      ),
    );
    expect(utc.candidates.first.fireAtUtc, DateTime.utc(2026, 8, 3, 1));

    expect(
      () => planner.plan(
        _planning(timezoneId: 'GMT+8', habits: [_habitSnapshot()]),
      ),
      throwsArgumentError,
    );
  });

  test('snapshot rejects source/config mismatches', () {
    expect(
      () => planner.plan(
        _planning(
          habits: [
            _habitSnapshot(minutes: [480], sourceMinutes: [481]),
          ],
        ),
      ),
      throwsStateError,
    );
  });

  test('planning snapshots defensively copy caller-owned lists', () {
    final habit = _habitSnapshot();
    final habits = [habit];
    final snapshot = ReminderPlanningSnapshot(
      capturedAtUtc: DateTime.utc(2026, 8, 3),
      timezoneId: 'Asia/Shanghai',
      rolloverMinute: 0,
      platformCapacity: 128,
      habits: habits,
    );

    habits.clear();

    expect(snapshot.habits, hasLength(1));
    expect(() => snapshot.habits.clear(), throwsUnsupportedError);
  });
}

ReminderPlanningSnapshot _planning({
  DateTime? nowUtc,
  String timezoneId = 'Asia/Shanghai',
  int rolloverMinute = 0,
  int capacity = 128,
  required List<HabitReminderPlanningSnapshot> habits,
}) => ReminderPlanningSnapshot(
  capturedAtUtc: nowUtc ?? DateTime.utc(2026, 8, 3),
  timezoneId: timezoneId,
  rolloverMinute: rolloverMinute,
  platformCapacity: capacity,
  habits: habits,
);

HabitReminderPlanningSnapshot _habitSnapshot({
  String id = 'habit-1',
  List<int> minutes = const [480],
  List<int>? sourceMinutes,
  int followUpCount = 0,
  int followUpInterval = 30,
  List<HabitScheduleVersion>? schedules,
  List<HabitPause> pauses = const [],
  List<HabitRecord> records = const [],
  bool anonymous = false,
  int revision = 1,
}) {
  final config =
      ReminderConfig.create(
            habitId: id,
            enabled: true,
            minuteOfDays: minutes,
            followUpCount: followUpCount,
            followUpIntervalMinutes: followUpInterval,
          )
          as ReminderConfigSuccess;
  final resolvedSourceMinutes = sourceMinutes ?? minutes;
  return HabitReminderPlanningSnapshot(
    habit: _habit(id),
    config: config.value,
    sourceTimes: [
      for (var index = 0; index < resolvedSourceMinutes.length; index++)
        ReminderSourceTime(
          id: '$id-time-$index',
          minuteOfDay: resolvedSourceMinutes[index],
        ),
    ],
    scheduleVersions:
        schedules ?? [_weekdays('$id-daily', '2026-01-01', 0x7f, habitId: id)],
    pauses: pauses,
    records: records,
    scheduleRevision: revision,
    anonymousSnapshot: anonymous,
  );
}

Habit _habit(String id) => Habit(
  id: id,
  name: 'Exercise',
  recordType: RecordType.boolean,
  unit: 'done',
  targetValueMilli: 1000,
  widgetStepMilli: 1000,
  colorToken: 'blue',
  sortOrder: 0,
  status: HabitStatus.active,
  startsOn: _date('2026-01-01'),
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
);

HabitScheduleVersion _weekdays(
  String id,
  String from,
  int mask, {
  String? until,
  String habitId = 'habit-1',
}) => HabitScheduleVersion(
  id: id,
  habitId: habitId,
  kind: ScheduleKind.weekdays,
  weekdaysMask: mask,
  weeklyTargetDays: mask.toRadixString(2).replaceAll('0', '').length,
  dailyTargetValueMilli: 1000,
  effectiveFrom: _date(from),
  effectiveUntil: until == null ? null : _date(until),
  createdAtUtc: DateTime.utc(2026),
);

HabitRecord _record(String value) => HabitRecord(
  habitId: 'habit-1',
  businessDate: _date(value),
  valueMilli: 1000,
  isComplete: true,
  timezoneId: 'Asia/Shanghai',
  utcOffsetMinutes: 480,
  createdAtUtc: DateTime.utc(2026),
  updatedAtUtc: DateTime.utc(2026),
  writeSource: WriteSource.app,
);

BusinessDate _date(String value) => BusinessDate.parse(value);
