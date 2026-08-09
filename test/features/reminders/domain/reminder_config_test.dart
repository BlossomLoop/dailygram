import 'package:dailygram/core/errors/app_failure.dart';
import 'package:dailygram/features/reminders/domain/reminder_config.dart';
import 'package:dailygram/core/settings/app_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReminderConfig.create', () {
    test('defaults to disabled with no ordinary reminder times', () {
      final config = _success(ReminderConfig.create(habitId: 'habit-1'));

      expect(config.enabled, isFalse);
      expect(config.minuteOfDays, isEmpty);
      expect(config.followUpCount, 2);
      expect(config.followUpIntervalMinutes, 30);
    });

    test('accepts one through three times and sorts them ascending', () {
      for (final times in <List<int>>[
        [720],
        [1080, 480],
        [1080, 720, 480],
      ]) {
        final config = _success(
          ReminderConfig.create(
            habitId: 'habit-1',
            enabled: true,
            minuteOfDays: times,
          ),
        );

        expect(config.minuteOfDays, orderedEquals([...times]..sort()));
      }
    });

    test('exposes an unmodifiable time list', () {
      final config = _success(
        ReminderConfig.create(
          habitId: 'habit-1',
          enabled: true,
          minuteOfDays: const [480],
        ),
      );

      expect(() => config.minuteOfDays.add(720), throwsUnsupportedError);
    });

    for (final testCase in <({String name, List<int> times})>[
      (name: 'enabled without a time', times: <int>[]),
      (name: 'duplicate time', times: <int>[480, 480]),
      (name: 'negative time', times: <int>[-1]),
      (name: 'time after end of day', times: <int>[1440]),
      (name: 'more than three times', times: <int>[1, 2, 3, 4]),
    ]) {
      test('rejects ${testCase.name} as a validation result', () {
        expect(
          ReminderConfig.create(
            habitId: 'habit-1',
            enabled: true,
            minuteOfDays: testCase.times,
          ),
          isA<ReminderConfigFailure>().having(
            (result) => result.failure,
            'failure',
            isA<ValidationFailure>(),
          ),
        );
      });
    }

    test('accepts follow-up counts zero through three', () {
      for (var count = 0; count <= 3; count++) {
        expect(
          ReminderConfig.create(habitId: 'habit-1', followUpCount: count),
          isA<ReminderConfigSuccess>(),
        );
      }
    });

    test('rejects follow-up counts outside zero through three', () {
      for (final count in [-1, 4]) {
        expect(
          ReminderConfig.create(habitId: 'habit-1', followUpCount: count),
          isA<ReminderConfigFailure>(),
        );
      }
    });

    test('accepts only the supported follow-up intervals', () {
      for (final interval in [10, 30, 60, 120]) {
        expect(
          ReminderConfig.create(
            habitId: 'habit-1',
            followUpIntervalMinutes: interval,
          ),
          isA<ReminderConfigSuccess>(),
        );
      }
      for (final interval in [0, 20, 121]) {
        expect(
          ReminderConfig.create(
            habitId: 'habit-1',
            followUpIntervalMinutes: interval,
          ),
          isA<ReminderConfigFailure>(),
        );
      }
    });
  });

  group('ReminderConfig.forNewHabit', () {
    test(
      'seeds enabled follow-ups while the habit reminder stays disabled',
      () {
        final config = _success(
          ReminderConfig.forNewHabit(
            habitId: 'habit-1',
            followUpDefault: const FollowUpDefault(
              enabled: true,
              intervalMinutes: 120,
              count: 3,
            ),
          ),
        );

        expect(config.enabled, isFalse);
        expect(config.minuteOfDays, isEmpty);
        expect(config.followUpCount, 3);
        expect(config.followUpIntervalMinutes, 120);
      },
    );

    test(
      'stores disabled follow-ups as zero while preserving the interval',
      () {
        final config = _success(
          ReminderConfig.forNewHabit(
            habitId: 'habit-1',
            followUpDefault: const FollowUpDefault(
              enabled: false,
              intervalMinutes: 60,
              count: 3,
            ),
          ),
        );

        expect(config.followUpCount, 0);
        expect(config.followUpIntervalMinutes, 60);
      },
    );
  });
}

ReminderConfig _success(ReminderConfigResult result) {
  expect(result, isA<ReminderConfigSuccess>());
  return (result as ReminderConfigSuccess).value;
}
