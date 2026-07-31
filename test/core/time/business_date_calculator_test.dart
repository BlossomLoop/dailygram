import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimezoneDataInitializer', () {
    test('runs its injected initializer at most once', () {
      var callCount = 0;
      final initializer = TimezoneDataInitializer(
        initialize: () => callCount += 1,
      );

      initializer.ensureInitialized();
      initializer.ensureInitialized();

      expect(callCount, 1);
    });
  });

  group('BusinessDateCalculator', () {
    const calculator = BusinessDateCalculator();

    test('initializes bundled IANA data without caller setup', () {
      expect(
        const BusinessDateCalculator().fromUtc(
          utc: DateTime.utc(2026, 7, 31, 16),
          timezoneId: 'Asia/Shanghai',
          rolloverMinute: 0,
        ),
        BusinessDate.parse('2026-08-01'),
      );
    });

    test('uses an injected initializer idempotently', () {
      var callCount = 0;
      final initializer = TimezoneDataInitializer(
        initialize: () {
          callCount += 1;
          initializeTimezoneData();
        },
      );
      final injectedCalculator = BusinessDateCalculator(
        timezoneDataInitializer: initializer,
      );

      for (var index = 0; index < 2; index += 1) {
        injectedCalculator.fromUtc(
          utc: DateTime.utc(2026, 7, 31, 16),
          timezoneId: 'Asia/Shanghai',
          rolloverMinute: 0,
        );
      }

      expect(callCount, 1);
    });

    test('uses the local calendar date for a midnight rollover', () {
      final result = calculator.fromUtc(
        utc: DateTime.utc(2026, 7, 31, 16),
        timezoneId: 'Asia/Shanghai',
        rolloverMinute: 0,
      );

      expect(result, BusinessDate.parse('2026-08-01'));
    });

    test('changes business date before, at, and after a 04:00 rollover', () {
      final inputs = {
        DateTime.utc(2026, 7, 31, 19, 59): '2026-07-31',
        DateTime.utc(2026, 7, 31, 20): '2026-08-01',
        DateTime.utc(2026, 7, 31, 20, 1): '2026-08-01',
      };

      for (final entry in inputs.entries) {
        expect(
          calculator.fromUtc(
            utc: entry.key,
            timezoneId: 'Asia/Shanghai',
            rolloverMinute: 240,
          ),
          BusinessDate.parse(entry.value),
          reason: entry.key.toIso8601String(),
        );
      }
    });

    test(
      'handles New York spring-forward without inventing a UTC fallback',
      () {
        expect(
          calculator.fromUtc(
            utc: DateTime.utc(2026, 3, 8, 6, 59),
            timezoneId: 'America/New_York',
            rolloverMinute: 240,
          ),
          BusinessDate.parse('2026-03-07'),
        );
        expect(
          calculator.fromUtc(
            utc: DateTime.utc(2026, 3, 8, 8),
            timezoneId: 'America/New_York',
            rolloverMinute: 240,
          ),
          BusinessDate.parse('2026-03-08'),
        );
      },
    );

    test('handles both repeated New York fall-back hours consistently', () {
      for (final utc in [
        DateTime.utc(2026, 11, 1, 5, 30),
        DateTime.utc(2026, 11, 1, 6, 30),
      ]) {
        expect(
          calculator.fromUtc(
            utc: utc,
            timezoneId: 'America/New_York',
            rolloverMinute: 240,
          ),
          BusinessDate.parse('2026-10-31'),
        );
      }
      expect(
        calculator.fromUtc(
          utc: DateTime.utc(2026, 11, 1, 9),
          timezoneId: 'America/New_York',
          rolloverMinute: 240,
        ),
        BusinessDate.parse('2026-11-01'),
      );
    });

    test('recomputes the business date when the timezone changes', () {
      final utc = DateTime.utc(2026, 8, 2, 16, 30);

      expect(
        calculator.fromUtc(
          utc: utc,
          timezoneId: 'Asia/Shanghai',
          rolloverMinute: 0,
        ),
        BusinessDate.parse('2026-08-03'),
      );
      expect(
        calculator.fromUtc(
          utc: utc,
          timezoneId: 'America/Los_Angeles',
          rolloverMinute: 0,
        ),
        BusinessDate.parse('2026-08-02'),
      );
    });

    test('moves from Sunday to Monday exactly at the rollover', () {
      expect(
        calculator.fromUtc(
          utc: DateTime.utc(2026, 8, 2, 19, 59),
          timezoneId: 'Asia/Shanghai',
          rolloverMinute: 240,
        ),
        BusinessDate.parse('2026-08-02'),
      );
      final monday = calculator.fromUtc(
        utc: DateTime.utc(2026, 8, 2, 20),
        timezoneId: 'Asia/Shanghai',
        rolloverMinute: 240,
      );
      expect(monday, BusinessDate.parse('2026-08-03'));
      expect(monday.weekday, DateTime.monday);
    });

    test('rejects invalid rollover minutes', () {
      for (final minute in [-1, 1440]) {
        expect(
          () => calculator.fromUtc(
            utc: DateTime.utc(2026, 8),
            timezoneId: 'Asia/Shanghai',
            rolloverMinute: minute,
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects a non-UTC DateTime', () {
      expect(
        () => calculator.fromUtc(
          utc: DateTime(2026, 8),
          timezoneId: 'Asia/Shanghai',
          rolloverMinute: 0,
        ),
        throwsArgumentError,
      );
    });

    test('fails explicitly for an unknown IANA timezone', () {
      expect(
        () => calculator.fromUtc(
          utc: DateTime.utc(2026, 8),
          timezoneId: 'Mars/Olympus_Mons',
          rolloverMinute: 0,
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.invalidValue,
            'invalidValue',
            'Mars/Olympus_Mons',
          ),
        ),
      );
    });
  });
}
