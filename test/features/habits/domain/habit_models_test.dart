import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 7, 31, 1);
  final updatedAt = DateTime.utc(2026, 7, 31, 2);

  Habit buildHabit({
    String id = 'habit-1',
    String name = 'Read',
    RecordType recordType = RecordType.duration,
    String unit = 'minute',
    int targetValueMilli = 1800000,
    int widgetStepMilli = 300000,
    String colorToken = 'sage',
    int sortOrder = 0,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return Habit(
      id: id,
      name: name,
      recordType: recordType,
      unit: unit,
      targetValueMilli: targetValueMilli,
      widgetStepMilli: widgetStepMilli,
      colorToken: colorToken,
      sortOrder: sortOrder,
      status: HabitStatus.active,
      startsOn: BusinessDate.parse('2026-07-31'),
      createdAtUtc: createdAtUtc ?? createdAt,
      updatedAtUtc: updatedAtUtc ?? updatedAt,
    );
  }

  group('stable database codes', () {
    test('record types use explicit stable codes', () {
      expect(RecordType.values.map((value) => value.databaseCode), [
        'boolean',
        'count',
        'number',
        'duration',
      ]);
      for (final value in RecordType.values) {
        expect(RecordType.fromDatabaseCode(value.databaseCode), value);
      }
      expect(
        () => RecordType.fromDatabaseCode('unknown'),
        throwsFormatException,
      );
    });

    test('habit statuses use explicit stable codes', () {
      expect(HabitStatus.values.map((value) => value.databaseCode), [
        'active',
        'paused',
        'archived',
      ]);
      for (final value in HabitStatus.values) {
        expect(HabitStatus.fromDatabaseCode(value.databaseCode), value);
      }
    });

    test('schedule kinds use explicit stable codes', () {
      expect(ScheduleKind.values.map((value) => value.databaseCode), [
        'weekdays',
        'weekly_quota',
      ]);
      for (final value in ScheduleKind.values) {
        expect(ScheduleKind.fromDatabaseCode(value.databaseCode), value);
      }
    });

    test('write sources use explicit stable codes', () {
      expect(WriteSource.values.map((value) => value.databaseCode), [
        'app',
        'widget',
        'import',
      ]);
      for (final value in WriteSource.values) {
        expect(WriteSource.fromDatabaseCode(value.databaseCode), value);
      }
    });
  });

  group('Habit', () {
    test('normalizes and requires non-blank persistence identifiers', () {
      final habit = buildHabit(
        id: ' habit-1 ',
        unit: ' minute ',
        colorToken: ' sage ',
      );

      expect(habit.id, 'habit-1');
      expect(habit.unit, 'minute');
      expect(habit.colorToken, 'sage');
      expect(() => buildHabit(id: '  '), throwsArgumentError);
      expect(() => buildHabit(unit: '  '), throwsArgumentError);
      expect(() => buildHabit(colorToken: '  '), throwsArgumentError);
    });

    test('accepts names from one through sixty characters and trims them', () {
      expect(buildHabit(name: ' A ').name, 'A');
      expect(buildHabit(name: 'x' * 60).name, 'x' * 60);
    });

    test('rejects empty and overlong names', () {
      expect(() => buildHabit(name: '  '), throwsArgumentError);
      expect(() => buildHabit(name: 'x' * 61), throwsArgumentError);
    });

    test('requires non-negative sort order and positive target and step', () {
      expect(() => buildHabit(sortOrder: -1), throwsArgumentError);
      expect(() => buildHabit(targetValueMilli: 0), throwsArgumentError);
      expect(() => buildHabit(widgetStepMilli: 0), throwsArgumentError);
    });

    test('requires boolean habits to use the fixed 1000 target', () {
      expect(
        () => buildHabit(recordType: RecordType.boolean, targetValueMilli: 999),
        throwsArgumentError,
      );
      expect(
        buildHabit(
          recordType: RecordType.boolean,
          targetValueMilli: 1000,
        ).targetValueMilli,
        1000,
      );
    });

    test('supports immutable updates and value equality', () {
      final original = buildHabit();
      final unchanged = buildHabit();
      final updated = original.copyWith(
        name: 'Write',
        status: HabitStatus.paused,
        updatedAtUtc: DateTime.utc(2026, 8),
      );

      expect(original, unchanged);
      expect(original.hashCode, unchanged.hashCode);
      expect(original.name, 'Read');
      expect(original.status, HabitStatus.active);
      expect(updated.name, 'Write');
      expect(updated.status, HabitStatus.paused);
      expect(updated.id, original.id);
    });

    test('requires UTC timestamps in chronological order', () {
      expect(
        () => buildHabit(createdAtUtc: DateTime(2026, 7, 31)),
        throwsArgumentError,
      );
      expect(
        () => buildHabit(updatedAtUtc: DateTime(2026, 7, 31)),
        throwsArgumentError,
      );
      expect(
        () => buildHabit(
          createdAtUtc: DateTime.utc(2026, 8, 1),
          updatedAtUtc: DateTime.utc(2026, 7, 31),
        ),
        throwsArgumentError,
      );
    });
  });

  group('HabitScheduleVersion', () {
    test('normalizes and requires non-blank identifiers', () {
      final version = HabitScheduleVersion(
        id: ' schedule-1 ',
        habitId: ' habit-1 ',
        kind: ScheduleKind.weekdays,
        weekdaysMask: 1,
        weeklyTargetDays: 1,
        dailyTargetValueMilli: 1000,
        effectiveFrom: BusinessDate.parse('2026-08-03'),
        createdAtUtc: createdAt,
      );

      expect(version.id, 'schedule-1');
      expect(version.habitId, 'habit-1');
      expect(() => version.copyWith(id: '  '), throwsArgumentError);
      expect(() => version.copyWith(habitId: '  '), throwsArgumentError);
    });

    test('accepts a weekdays schedule on any effective date', () {
      final version = HabitScheduleVersion(
        id: 'schedule-1',
        habitId: 'habit-1',
        kind: ScheduleKind.weekdays,
        weekdaysMask: 0x15,
        weeklyTargetDays: 3,
        dailyTargetValueMilli: 1000,
        effectiveFrom: BusinessDate.parse('2026-08-02'),
        effectiveUntil: BusinessDate.parse('2026-09-01'),
        createdAtUtc: createdAt,
      );

      expect(version.weekdaysMask, 0x15);
      expect(version.weeklyTargetDays, 3);
    });

    test('rejects invalid weekday masks and derived target counts', () {
      for (final mask in [0, 128]) {
        expect(
          () => HabitScheduleVersion(
            id: 'schedule-1',
            habitId: 'habit-1',
            kind: ScheduleKind.weekdays,
            weekdaysMask: mask,
            weeklyTargetDays: 1,
            dailyTargetValueMilli: 1000,
            effectiveFrom: BusinessDate.parse('2026-08-02'),
            createdAtUtc: createdAt,
          ),
          throwsArgumentError,
        );
      }
      expect(
        () => HabitScheduleVersion(
          id: 'schedule-1',
          habitId: 'habit-1',
          kind: ScheduleKind.weekdays,
          weekdaysMask: 0x03,
          weeklyTargetDays: 1,
          dailyTargetValueMilli: 1000,
          effectiveFrom: BusinessDate.parse('2026-08-02'),
          createdAtUtc: createdAt,
        ),
        throwsArgumentError,
      );
    });

    test('requires weekly quota schedules to start on Monday', () {
      expect(
        () => HabitScheduleVersion(
          id: 'schedule-1',
          habitId: 'habit-1',
          kind: ScheduleKind.weeklyQuota,
          weekdaysMask: 0,
          weeklyTargetDays: 3,
          dailyTargetValueMilli: 1000,
          effectiveFrom: BusinessDate.parse('2026-08-02'),
          createdAtUtc: createdAt,
        ),
        throwsArgumentError,
      );

      final mondayVersion = HabitScheduleVersion(
        id: 'schedule-1',
        habitId: 'habit-1',
        kind: ScheduleKind.weeklyQuota,
        weekdaysMask: 0,
        weeklyTargetDays: 7,
        dailyTargetValueMilli: 1000,
        effectiveFrom: BusinessDate.parse('2026-08-03'),
        createdAtUtc: createdAt,
      );
      expect(mondayVersion.weeklyTargetDays, 7);
    });

    test('rejects invalid quota, target, and effective interval', () {
      for (final quota in [0, 8]) {
        expect(
          () => HabitScheduleVersion(
            id: 'schedule-1',
            habitId: 'habit-1',
            kind: ScheduleKind.weeklyQuota,
            weekdaysMask: 0,
            weeklyTargetDays: quota,
            dailyTargetValueMilli: 1000,
            effectiveFrom: BusinessDate.parse('2026-08-03'),
            createdAtUtc: createdAt,
          ),
          throwsArgumentError,
        );
      }
      expect(
        () => HabitScheduleVersion(
          id: 'schedule-1',
          habitId: 'habit-1',
          kind: ScheduleKind.weekdays,
          weekdaysMask: 1,
          weeklyTargetDays: 1,
          dailyTargetValueMilli: 0,
          effectiveFrom: BusinessDate.parse('2026-08-03'),
          createdAtUtc: createdAt,
        ),
        throwsArgumentError,
      );
      expect(
        () => HabitScheduleVersion(
          id: 'schedule-1',
          habitId: 'habit-1',
          kind: ScheduleKind.weekdays,
          weekdaysMask: 1,
          weeklyTargetDays: 1,
          dailyTargetValueMilli: 1000,
          effectiveFrom: BusinessDate.parse('2026-08-03'),
          effectiveUntil: BusinessDate.parse('2026-08-03'),
          createdAtUtc: createdAt,
        ),
        throwsArgumentError,
      );
    });

    test('supports immutable schedule updates', () {
      final original = HabitScheduleVersion(
        id: 'schedule-1',
        habitId: 'habit-1',
        kind: ScheduleKind.weekdays,
        weekdaysMask: 1,
        weeklyTargetDays: 1,
        dailyTargetValueMilli: 1000,
        effectiveFrom: BusinessDate.parse('2026-08-03'),
        effectiveUntil: BusinessDate.parse('2026-09-01'),
        createdAtUtc: createdAt,
      );

      final updated = original.copyWith(
        weekdaysMask: 0x03,
        weeklyTargetDays: 2,
        effectiveUntil: null,
      );

      expect(updated.weekdaysMask, 0x03);
      expect(updated.weeklyTargetDays, 2);
      expect(updated.effectiveUntil, isNull);
      expect(original.effectiveUntil, isNotNull);
    });

    test('requires a UTC creation timestamp', () {
      expect(
        () => HabitScheduleVersion(
          id: 'schedule-1',
          habitId: 'habit-1',
          kind: ScheduleKind.weekdays,
          weekdaysMask: 1,
          weeklyTargetDays: 1,
          dailyTargetValueMilli: 1000,
          effectiveFrom: BusinessDate.parse('2026-08-03'),
          createdAtUtc: DateTime(2026, 8, 3),
        ),
        throwsArgumentError,
      );
    });
  });

  group('HabitRecord', () {
    test('normalizes and requires a non-blank habit identifier', () {
      final record = HabitRecord(
        habitId: ' habit-1 ',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 0,
        isComplete: false,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.app,
      );

      expect(record.habitId, 'habit-1');
      expect(() => record.copyWith(habitId: '  '), throwsArgumentError);
    });

    test('accepts historical records regardless of schedule', () {
      final record = HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2020-01-01'),
        valueMilli: 0,
        isComplete: false,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.import,
      );

      expect(record.businessDate, BusinessDate.parse('2020-01-01'));
      expect(record.valueMilli, 0);
    });

    test('rejects negative values', () {
      expect(
        () => HabitRecord(
          habitId: 'habit-1',
          businessDate: BusinessDate.parse('2026-07-31'),
          valueMilli: -1,
          isComplete: false,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          createdAtUtc: createdAt,
          updatedAtUtc: updatedAt,
          writeSource: WriteSource.app,
        ),
        throwsArgumentError,
      );
    });

    test('supports immutable record updates and value equality', () {
      final original = HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 0,
        isComplete: false,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: 480,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.app,
      );
      final same = original.copyWith();
      final updated = original.copyWith(valueMilli: 1000, isComplete: true);

      expect(same, original);
      expect(updated.valueMilli, 1000);
      expect(updated.isComplete, isTrue);
      expect(original.valueMilli, 0);
    });

    test('trims a non-empty timezone ID', () {
      final record = HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 0,
        isComplete: false,
        timezoneId: ' Asia/Shanghai ',
        utcOffsetMinutes: 480,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.app,
      );

      expect(record.timezoneId, 'Asia/Shanghai');
      expect(() => record.copyWith(timezoneId: '  '), throwsArgumentError);
    });

    test('accepts UTC offsets from -840 through 840 minutes', () {
      final record = HabitRecord(
        habitId: 'habit-1',
        businessDate: BusinessDate.parse('2026-07-31'),
        valueMilli: 0,
        isComplete: false,
        timezoneId: 'Asia/Shanghai',
        utcOffsetMinutes: -840,
        createdAtUtc: createdAt,
        updatedAtUtc: updatedAt,
        writeSource: WriteSource.app,
      );

      expect(record.utcOffsetMinutes, -840);
      expect(record.copyWith(utcOffsetMinutes: 840).utcOffsetMinutes, 840);
      expect(
        () => record.copyWith(utcOffsetMinutes: -841),
        throwsArgumentError,
      );
      expect(() => record.copyWith(utcOffsetMinutes: 841), throwsArgumentError);
    });

    test('requires UTC timestamps in chronological order', () {
      HabitRecord buildRecord({
        required DateTime created,
        required DateTime updated,
      }) {
        return HabitRecord(
          habitId: 'habit-1',
          businessDate: BusinessDate.parse('2026-07-31'),
          valueMilli: 0,
          isComplete: false,
          timezoneId: 'Asia/Shanghai',
          utcOffsetMinutes: 480,
          createdAtUtc: created,
          updatedAtUtc: updated,
          writeSource: WriteSource.app,
        );
      }

      expect(
        () => buildRecord(created: DateTime(2026), updated: updatedAt),
        throwsArgumentError,
      );
      expect(
        () => buildRecord(created: createdAt, updated: DateTime(2026)),
        throwsArgumentError,
      );
      expect(
        () => buildRecord(
          created: DateTime.utc(2026, 8),
          updated: DateTime.utc(2026, 7),
        ),
        throwsArgumentError,
      );
    });
  });

  group('HabitPause', () {
    test('normalizes and requires non-blank identifiers', () {
      final pause = HabitPause(
        id: ' pause-1 ',
        habitId: ' habit-1 ',
        startsOn: BusinessDate.parse('2026-08-01'),
        createdAtUtc: createdAt,
      );

      expect(pause.id, 'pause-1');
      expect(pause.habitId, 'habit-1');
      expect(() => pause.copyWith(id: '  '), throwsArgumentError);
      expect(() => pause.copyWith(habitId: '  '), throwsArgumentError);
    });

    test('accepts open-ended and inclusive single-day intervals', () {
      final openEnded = HabitPause(
        id: 'pause-1',
        habitId: 'habit-1',
        startsOn: BusinessDate.parse('2026-08-01'),
        createdAtUtc: createdAt,
      );
      final singleDay = openEnded.copyWith(
        endsOn: BusinessDate.parse('2026-08-01'),
      );

      expect(openEnded.endsOn, isNull);
      expect(singleDay.endsOn, singleDay.startsOn);
    });

    test('rejects an end before the start', () {
      expect(
        () => HabitPause(
          id: 'pause-1',
          habitId: 'habit-1',
          startsOn: BusinessDate.parse('2026-08-02'),
          endsOn: BusinessDate.parse('2026-08-01'),
          createdAtUtc: createdAt,
        ),
        throwsArgumentError,
      );
    });

    test('has value equality', () {
      final first = HabitPause(
        id: 'pause-1',
        habitId: 'habit-1',
        startsOn: BusinessDate.parse('2026-08-01'),
        createdAtUtc: createdAt,
      );
      final second = HabitPause(
        id: 'pause-1',
        habitId: 'habit-1',
        startsOn: BusinessDate.parse('2026-08-01'),
        createdAtUtc: createdAt,
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('requires a UTC creation timestamp', () {
      expect(
        () => HabitPause(
          id: 'pause-1',
          habitId: 'habit-1',
          startsOn: BusinessDate.parse('2026-08-01'),
          createdAtUtc: DateTime(2026, 8),
        ),
        throwsArgumentError,
      );
    });
  });
}
