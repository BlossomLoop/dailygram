import 'dart:convert';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/features/reminders/domain/reminder_plan.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const planner = ReminderPlanner(
    anniversaryOccurrenceService: AnniversaryOccurrenceService(
      lunarCalendar: _UnusedLunarCalendar(),
    ),
  );

  test('plans an anniversary offset with closed v2 owner payload', () {
    final result = planner.plan(
      _snapshot(
        capturedAtUtc: DateTime.utc(2026, 8, 13),
        anniversaries: [
          _anniversarySnapshot(
            id: 'birthday',
            name: '生日',
            month: 8,
            day: 15,
            reminders: [
              AnniversaryReminderSource(
                id: 'reminder-1',
                spec: AnniversaryReminderSpec(
                  daysBefore: 1,
                  minuteOfDay: 9 * 60,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final plan = result.candidates.single;
    expect(plan.owner, const ReminderOwner.anniversary('birthday'));
    expect(plan.kind, ReminderKind.anniversary);
    expect(plan.sourceTimeId, isNull);
    expect(plan.businessDate, BusinessDate.parse('2026-08-15'));
    expect(plan.fireAtUtc, DateTime.utc(2026, 8, 14, 9));
    expect(plan.scheduleRevision, 4);
    expect(plan.payloadVersion, 2);
    expect(jsonDecode(plan.payloadJson), {
      'ownerType': 'anniversary',
      'ownerId': 'birthday',
      'name': '生日',
      'occurrenceDate': '2026-08-15',
      'payloadVersion': 2,
      'scheduleRevision': 4,
    });
    expect(plan.id, contains('birthday'));
    expect(plan.id, contains('reminder-1'));
  });

  test('does not schedule a yearly anniversary before its start year', () {
    final result = planner.plan(
      _snapshot(
        capturedAtUtc: DateTime.utc(2026, 8, 13),
        anniversaries: [
          _anniversarySnapshot(
            id: 'future-start',
            name: 'Future start',
            year: 2030,
            month: 8,
            day: 15,
            reminders: [
              AnniversaryReminderSource(
                id: 'future-reminder',
                spec: AnniversaryReminderSpec(
                  daysBefore: 0,
                  minuteOfDay: 9 * 60,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    expect(result.candidates, isEmpty);
  });

  test('uses the shared first-valid DST policy for anniversary wall time', () {
    final result = planner.plan(
      _snapshot(
        timezoneId: 'America/New_York',
        capturedAtUtc: DateTime.utc(2026, 3, 7),
        anniversaries: [
          _anniversarySnapshot(
            id: 'spring',
            name: 'Spring',
            month: 3,
            day: 8,
            reminders: [
              AnniversaryReminderSource(
                id: 'gap',
                spec: AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 150),
              ),
            ],
          ),
        ],
      ),
    );

    expect(result.candidates.single.fireAtUtc, DateTime.utc(2026, 3, 8, 7));
  });

  test('shares capacity fairly across habit and anniversary owners', () {
    final result = planner.plan(
      _snapshot(
        capturedAtUtc: DateTime.utc(2026, 8, 13),
        capacity: 2,
        habits: [_habitSnapshot()],
        anniversaries: [
          _anniversarySnapshot(
            id: 'birthday',
            name: 'Birthday',
            month: 8,
            day: 14,
            reminders: [
              AnniversaryReminderSource(
                id: 'ann-reminder',
                spec: AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 600),
              ),
            ],
          ),
        ],
      ),
    );

    expect(result.withinCapacity.map((value) => value.owner).toSet(), {
      const ReminderOwner.habit('habit-1'),
      const ReminderOwner.anniversary('birthday'),
    });
  });

  test('rejects owner kind and source-time union mismatches', () {
    ReminderPlan build({
      required ReminderOwner owner,
      required ReminderKind kind,
      required String? sourceTimeId,
    }) => ReminderPlan(
      id: 'invalid-owner-union',
      owner: owner,
      sourceTimeId: sourceTimeId,
      businessDate: BusinessDate.parse('2026-08-15'),
      fireAtUtc: DateTime.utc(2026, 8, 15, 9),
      expiresAtUtc: DateTime.utc(2026, 8, 15, 11),
      kind: kind,
      sequence: 0,
      scheduleRevision: 1,
      payloadVersion: 1,
      payloadJson: '{}',
    );

    expect(
      () => build(
        owner: const ReminderOwner.anniversary('anniversary'),
        kind: ReminderKind.primary,
        sourceTimeId: null,
      ),
      throwsArgumentError,
    );
    expect(
      () => build(
        owner: const ReminderOwner.habit('habit'),
        kind: ReminderKind.anniversary,
        sourceTimeId: 'time',
      ),
      throwsArgumentError,
    );
  });

  test('skips archived owners and keeps every candidate within 366 days', () {
    final captured = DateTime.utc(2026, 8, 13);
    final result = planner.plan(
      _snapshot(
        capturedAtUtc: captured,
        anniversaries: [
          _anniversarySnapshot(
            id: 'archived',
            name: 'Archived',
            month: 8,
            day: 14,
            status: AnniversaryStatus.archived,
            reminders: [
              AnniversaryReminderSource(
                id: 'archived-reminder',
                spec: AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 600),
              ),
            ],
          ),
          _anniversarySnapshot(
            id: 'active',
            name: 'Active',
            month: 8,
            day: 14,
            reminders: [
              AnniversaryReminderSource(
                id: 'active-reminder',
                spec: AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 600),
              ),
            ],
          ),
        ],
      ),
    );

    expect(
      result.candidates.every(
        (value) => value.owner != const ReminderOwner.anniversary('archived'),
      ),
      isTrue,
    );
    expect(
      result.candidates.every(
        (value) =>
            value.fireAtUtc.isBefore(captured.add(const Duration(days: 367))),
      ),
      isTrue,
    );
  });
}

ReminderPlanningSnapshot _snapshot({
  required DateTime capturedAtUtc,
  String timezoneId = 'UTC',
  int capacity = 128,
  List<HabitReminderPlanningSnapshot> habits = const [],
  List<AnniversaryReminderPlanningSnapshot> anniversaries = const [],
}) => ReminderPlanningSnapshot(
  capturedAtUtc: capturedAtUtc,
  timezoneId: timezoneId,
  rolloverMinute: 0,
  platformCapacity: capacity,
  habits: habits,
  anniversaries: anniversaries,
);

AnniversaryReminderPlanningSnapshot _anniversarySnapshot({
  required String id,
  required String name,
  required int month,
  required int day,
  required List<AnniversaryReminderSource> reminders,
  int? year,
  AnniversaryStatus status = AnniversaryStatus.active,
}) => AnniversaryReminderPlanningSnapshot(
  anniversary: Anniversary(
    id: id,
    name: name,
    dateSpec: AnniversaryDateSpec.gregorian(
      year: year,
      month: month,
      day: day,
      recurrence: AnniversaryRecurrence.yearly,
    ),
    colorToken: 'rose',
    sortOrder: 0,
    status: status,
    reminders: reminders.map((value) => value.spec).toList(),
  ),
  reminders: reminders,
  scheduleRevision: 4,
  anonymousSnapshot: false,
);

HabitReminderPlanningSnapshot _habitSnapshot() {
  final habit = Habit(
    id: 'habit-1',
    name: 'Habit',
    recordType: RecordType.count,
    unit: '次',
    targetValueMilli: 1000,
    widgetStepMilli: 1000,
    colorToken: 'blue',
    sortOrder: 0,
    status: HabitStatus.active,
    startsOn: BusinessDate.parse('2026-01-01'),
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
  return HabitReminderPlanningSnapshot(
    habit: habit,
    config: ReminderConfig.create(
      habitId: habit.id,
      enabled: true,
      minuteOfDays: const [480],
      followUpCount: 0,
      followUpIntervalMinutes: 30,
    ).valueOrThrow(),
    sourceTimes: [ReminderSourceTime(id: 'habit-time', minuteOfDay: 480)],
    scheduleVersions: [
      HabitScheduleVersion(
        id: 'schedule',
        habitId: habit.id,
        kind: ScheduleKind.weekdays,
        weekdaysMask: 0x7f,
        weeklyTargetDays: 7,
        dailyTargetValueMilli: 1000,
        effectiveFrom: BusinessDate.parse('2026-01-01'),
        createdAtUtc: DateTime.utc(2026),
      ),
    ],
    pauses: const [],
    records: const [],
    scheduleRevision: 1,
    anonymousSnapshot: false,
  );
}

extension on ReminderConfigResult {
  ReminderConfig valueOrThrow() => switch (this) {
    ReminderConfigSuccess(:final value) => value,
    ReminderConfigFailure() => throw StateError('invalid test config'),
  };
}

final class _UnusedLunarCalendar implements LunarCalendarPort {
  const _UnusedLunarCalendar();

  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) =>
      throw UnimplementedError();

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) => throw UnimplementedError();
}
