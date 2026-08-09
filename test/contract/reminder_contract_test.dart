import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/core/time/business_date_calculator.dart';
import 'package:dailygram/features/reminders/domain/reminder_planner.dart';
import 'package:dailygram/features/reminders/domain/stable_reminder_id.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/reminders/reminder_contract_loader.dart';

void main() {
  const loader = ReminderContractLoader();
  late String source;
  late ReminderContractFixture fixture;

  setUpAll(() {
    source = File(
      'test/fixtures/reminders/reminder_contract_v1.json',
    ).readAsStringSync();
    fixture = loader.loadString(source);
  });

  test('wall-clock expected UTC values are manually frozen', () {
    const planner = ReminderPlanner();
    for (final value in fixture.wallClockCases) {
      final actual = planner.resolveWallTime(
        businessDate: BusinessDate.parse(value['business_date']! as String),
        rolloverMinute: value['rollover_minute']! as int,
        minuteOfDay: value['minute_of_day']! as int,
        timezoneId: value['timezone_id']! as String,
      );
      expect(
        actual.toIso8601String(),
        value['expected_fire_at_utc'],
        reason: value['id']! as String,
      );
    }
  });

  test(
    'loader accepts canonical expected UTC while contract detects semantic drift',
    () {
      final root = jsonDecode(source) as Map<String, Object?>;
      final first =
          (root['wall_clock_cases']! as List<Object?>).first!
              as Map<String, Object?>;
      first['expected_fire_at_utc'] = '2026-08-02T15:59:00.000Z';

      final drifted = loader.loadString(jsonEncode(root));
      final value = drifted.wallClockCases.first;
      final actual = const ReminderPlanner().resolveWallTime(
        businessDate: BusinessDate.parse(value['business_date']! as String),
        rolloverMinute: value['rollover_minute']! as int,
        minuteOfDay: value['minute_of_day']! as int,
        timezoneId: value['timezone_id']! as String,
      );

      expect(actual.toIso8601String(), isNot(value['expected_fire_at_utc']));
    },
  );

  test(
    'loader accepts canonical elapsed expectations while contract detects semantic drift',
    () {
      final utcDriftRoot = jsonDecode(source) as Map<String, Object?>;
      final utcDriftCase =
          (utcDriftRoot['elapsed_cases']! as List<Object?>).first!
              as Map<String, Object?>;
      utcDriftCase['expected_at_utc'] = '2026-08-03T20:01:00.000Z';

      final utcDrifted = loader.loadString(jsonEncode(utcDriftRoot));
      final utcValue = utcDrifted.elapsedCases.first;
      final actualAtUtc = DateTime.parse(
        utcValue['start_at_utc']! as String,
      ).add(Duration(minutes: utcValue['elapsed_minutes']! as int));
      expect(actualAtUtc.toIso8601String(), isNot(utcValue['expected_at_utc']));

      final membershipDriftRoot = jsonDecode(source) as Map<String, Object?>;
      final membershipDriftCase =
          (membershipDriftRoot['elapsed_cases']! as List<Object?>).first!
              as Map<String, Object?>;
      membershipDriftCase['expected_same_business_date'] =
          !(membershipDriftCase['expected_same_business_date']! as bool);

      final membershipDrifted = loader.loadString(
        jsonEncode(membershipDriftRoot),
      );
      final membershipValue = membershipDrifted.elapsedCases.first;
      final expectedAtUtc = DateTime.parse(
        membershipValue['expected_at_utc']! as String,
      );
      final actualSameBusinessDate =
          const BusinessDateCalculator().fromUtc(
            utc: expectedAtUtc,
            timezoneId: membershipValue['timezone_id']! as String,
            rolloverMinute: membershipValue['rollover_minute']! as int,
          ) ==
          BusinessDate.parse(membershipValue['business_date']! as String);
      expect(
        actualSameBusinessDate,
        isNot(membershipValue['expected_same_business_date']),
      );
    },
  );

  test('elapsed and week boundary expected values are manually frozen', () {
    const calculator = BusinessDateCalculator();
    for (final value in fixture.elapsedCases) {
      final actual = DateTime.parse(
        value['start_at_utc']! as String,
      ).add(Duration(minutes: value['elapsed_minutes']! as int));
      expect(actual.toIso8601String(), value['expected_at_utc']);
      expect(
        calculator.fromUtc(
              utc: actual,
              timezoneId: value['timezone_id']! as String,
              rolloverMinute: value['rollover_minute']! as int,
            ) ==
            BusinessDate.parse(value['business_date']! as String),
        value['expected_same_business_date'],
      );
    }
    for (final value in fixture.weekCases) {
      final date = BusinessDate.parse(value['business_date']! as String);
      final next = BusinessDate.parse(value['next_business_date']! as String);
      expect(
        date.addDays(1 - date.weekday).toString(),
        value['expected_week_start'],
      );
      expect(
        next.addDays(1 - next.weekday).toString(),
        value['expected_next_week_start'],
      );
    }
  });

  test('stable ID contract matches every frozen case', () {
    for (final value in fixture.stableIdCases) {
      final actual = buildStableReminderId(
        ownerType: value['owner_type']! as String,
        ownerId: value['owner_id']! as String,
        sourceTimeId: value['source_time_id']! as String,
        businessDate: BusinessDate.parse(value['business_date']! as String),
        kindCode: value['kind']! as String,
        sequence: value['sequence']! as int,
      );
      expect(
        actual,
        value['expected_stable_id'],
        reason: value['id']! as String,
      );
    }
  });

  test('payload cases accept only the frozen valid payload', () {
    for (final value in fixture.payloadCases) {
      void action() => loader.validatePayload(
        value['payload']! as Map<String, Object?>,
        expectedRevision: value['expected_revision']! as int,
      );
      if (value['valid'] == true) {
        expect(action, returnsNormally, reason: value['id']! as String);
      } else {
        expect(action, throwsFormatException, reason: value['id']! as String);
      }
    }
  });

  test(
    'loader rejects unknown fields, duplicate IDs, non-IANA and noncanonical UTC',
    () {
      final root = jsonDecode(source) as Map<String, Object?>;
      expect(
        () => loader.loadString(jsonEncode({...root, 'evil': true})),
        throwsFormatException,
      );

      final duplicate = jsonDecode(source) as Map<String, Object?>;
      final walls = duplicate['wall_clock_cases']! as List<Object?>;
      walls.add(
        Map<String, Object?>.from(walls.first! as Map<String, Object?>),
      );
      expect(
        () => loader.loadString(jsonEncode(duplicate)),
        throwsFormatException,
      );

      for (final replacement in ['GMT+8', 'Mars/Olympus_Mons']) {
        final invalidZone = jsonDecode(source) as Map<String, Object?>;
        final first =
            (invalidZone['wall_clock_cases']! as List<Object?>).first!
                as Map<String, Object?>;
        first['timezone_id'] = replacement;
        expect(
          () => loader.loadString(jsonEncode(invalidZone)),
          throwsFormatException,
        );
      }

      final invalidUtc = jsonDecode(source) as Map<String, Object?>;
      final first =
          (invalidUtc['wall_clock_cases']! as List<Object?>).first!
              as Map<String, Object?>;
      first['expected_fire_at_utc'] = '2026-08-03T00:00:00+08:00';
      expect(
        () => loader.loadString(jsonEncode(invalidUtc)),
        throwsFormatException,
      );

      final duplicateAcrossSections =
          jsonDecode(source) as Map<String, Object?>;
      final payloadFirst =
          (duplicateAcrossSections['payload_cases']! as List<Object?>).first!
              as Map<String, Object?>;
      payloadFirst['id'] = 'shanghai_midnight';
      expect(
        () => loader.loadString(jsonEncode(duplicateAcrossSections)),
        throwsFormatException,
      );
    },
  );

  test('malicious scalar types fail as FormatException in every section', () {
    final cases = <({String section, String field, Object? invalid})>[
      (section: 'wall_clock_cases', field: 'business_date', invalid: 123),
      (section: 'wall_clock_cases', field: 'timezone_id', invalid: 123),
      (section: 'wall_clock_cases', field: 'rollover_minute', invalid: '0'),
      (section: 'wall_clock_cases', field: 'minute_of_day', invalid: false),
      (section: 'elapsed_cases', field: 'elapsed_minutes', invalid: '60'),
      (section: 'week_cases', field: 'business_date', invalid: 123),
      (section: 'stable_id_cases', field: 'sequence', invalid: '0'),
      (section: 'payload_cases', field: 'expected_revision', invalid: '1'),
    ];
    for (final testCase in cases) {
      final root = jsonDecode(source) as Map<String, Object?>;
      final first =
          (root[testCase.section]! as List<Object?>).first!
              as Map<String, Object?>;
      first[testCase.field] = testCase.invalid;

      expect(
        () => loader.loadString(jsonEncode(root)),
        throwsA(isA<FormatException>()),
        reason: '${testCase.section}.${testCase.field}',
      );
    }

    final payload = Map<String, Object?>.from(
      fixture.payloadCases.first['payload']! as Map<String, Object?>,
    )..['business_date'] = 123;
    expect(
      () => loader.validatePayload(payload, expectedRevision: 1),
      throwsA(isA<FormatException>()),
      reason: 'payload.business_date',
    );
  });

  test('payload validator rejects over 1 KiB independent of field limits', () {
    final payload = {
      'id': 'x' * 900,
      'habit_id': 'h' * 200,
      'habit_name': null,
      'kind': 'primary',
      'business_date': '2026-08-03',
      'payload_version': 1,
      'schedule_revision': 1,
    };
    expect(
      () => loader.validatePayload(payload, expectedRevision: 1),
      throwsFormatException,
    );
  });
}
