import 'dart:convert';
import 'dart:io';

import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter_test/flutter_test.dart';

import 'history_cases_loader.dart';

final _packageMainUri = File('lib/main.dart').absolute.uri;

void main() {
  group('history fixture v1', () {
    late HistoryCasesDocument document;

    setUpAll(() async {
      document = await loadHistoryCasesFixture(
        packageUriResolver: (_) async => _packageMainUri,
      );
    });

    test('loads the five named cases from a package-relative fixture', () {
      expect(document.version, 1);
      expect(document.cases.map((fixtureCase) => fixtureCase.name), [
        'shanghai_midnight_rollover',
        'shanghai_0400_rollover',
        'new_york_dst',
        'manual_timezone_change',
        'sunday_to_monday',
      ]);
    });

    test('maps Shanghai midnight and repeated business-date inputs', () {
      final fixtureCase = document.caseNamed('shanghai_midnight_rollover');

      expect(fixtureCase.rolloverMinute, 0);
      expect(fixtureCase.schedules.single.kind, ScheduleKind.weekdays);
      expect(fixtureCase.records.single, isA<HabitRecord>());
      expect(fixtureCase.inputs.map((input) => input.businessDate.toString()), [
        '2026-03-01',
        '2026-03-02',
        '2026-03-02',
      ]);
      expect(
        fixtureCase.inputs.map((input) => input.utcOffsetMinutes).toSet(),
        {480},
      );
    });

    test('maps Shanghai 04:00 rollover without calculating projections', () {
      final fixtureCase = document.caseNamed('shanghai_0400_rollover');

      expect(fixtureCase.rolloverMinute, 240);
      expect(fixtureCase.inputs.first.businessDate.toString(), '2026-03-01');
      expect(fixtureCase.inputs.last.businessDate.toString(), '2026-03-02');
      expect(fixtureCase.records.single.valueMilli, 3000);
    });

    test('preserves New York DST offsets and quota schedule', () {
      final fixtureCase = document.caseNamed('new_york_dst');

      expect(fixtureCase.schedules.single.kind, ScheduleKind.weeklyQuota);
      expect(fixtureCase.schedules.single.weeklyTargetDays, 4);
      expect(fixtureCase.inputs.map((input) => input.utcOffsetMinutes), [
        -300,
        -240,
      ]);
      expect(
        fixtureCase.inputs.every(
          (input) => input.timezoneId == 'America/New_York',
        ),
        isTrue,
      );
    });

    test('preserves a manual IANA timezone change and closed pause', () {
      final fixtureCase = document.caseNamed('manual_timezone_change');

      expect(fixtureCase.inputs.map((input) => input.timezoneId), [
        'Asia/Shanghai',
        'America/Los_Angeles',
      ]);
      expect(fixtureCase.inputs.map((input) => input.utcOffsetMinutes), [
        480,
        -420,
      ]);
      expect(fixtureCase.pauses.single.endsOn, isNotNull);
      expect(fixtureCase.records.single.writeSource, WriteSource.import);
    });

    test('maps Sunday-to-Monday target version switch and open pause', () {
      final fixtureCase = document.caseNamed('sunday_to_monday');

      expect(fixtureCase.inputs.map((input) => input.businessDate.toString()), [
        '2026-08-02',
        '2026-08-03',
      ]);
      expect(
        fixtureCase.schedules.map((schedule) => schedule.dailyTargetValueMilli),
        [1000, 2000],
      );
      expect(
        fixtureCase.schedules.first.effectiveUntil,
        fixtureCase.schedules.last.effectiveFrom,
      );
      expect(fixtureCase.pauses.single.endsOn, isNull);
    });

    test('maps every decimal UTC millisecond string to UTC DateTime', () {
      for (final fixtureCase in document.cases) {
        expect(
          fixtureCase.inputs.every((input) => input.occurredAtUtc.isUtc),
          isTrue,
          reason: fixtureCase.name,
        );
        expect(
          fixtureCase.schedules.every(
            (schedule) => schedule.createdAtUtc.isUtc,
          ),
          isTrue,
          reason: fixtureCase.name,
        );
        expect(
          fixtureCase.pauses.every((pause) => pause.createdAtUtc.isUtc),
          isTrue,
          reason: fixtureCase.name,
        );
        expect(
          fixtureCase.records.every(
            (record) => record.createdAtUtc.isUtc && record.updatedAtUtc.isUtc,
          ),
          isTrue,
          reason: fixtureCase.name,
        );
      }
    });

    test('loads an explicitly supplied fixture file', () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'dailygram-history-fixture-',
      );
      final fixtureFile = File('${temporaryDirectory.path}/fixture.json');
      try {
        await fixtureFile.writeAsString(_minimalValidJson);

        final loaded = await loadHistoryCasesFromFile(fixtureFile);

        expect(loaded.version, 1);
        expect(loaded.cases.single.name, 'minimal');
      } finally {
        if (temporaryDirectory.existsSync()) {
          await temporaryDirectory.delete(recursive: true);
        }
      }
    });

    test(
      'loads the default fixture independently of the current directory',
      () async {
        final originalDirectory = Directory.current;
        final temporaryDirectory = await Directory.systemTemp.createTemp(
          'dailygram-history-fixture-cwd-',
        );
        try {
          Directory.current = temporaryDirectory;

          final loaded = await loadHistoryCasesFixture(
            packageUriResolver: (_) async => _packageMainUri,
          );

          expect(loaded.version, 1);
          expect(loaded.cases, hasLength(5));
        } finally {
          Directory.current = originalDirectory;
          if (temporaryDirectory.existsSync()) {
            await temporaryDirectory.delete(recursive: true);
          }
        }
      },
    );

    test('rejects an unresolved package URI explicitly', () async {
      await expectLater(
        loadHistoryCasesFixture(packageUriResolver: (_) async => null),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a non-file package URI explicitly', () async {
      await expectLater(
        loadHistoryCasesFixture(
          packageUriResolver: (_) async => Uri.parse('https://example.test/'),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('history fixture validation', () {
    test('accepts explicit JSON and map input', () {
      final fromJson = loadHistoryCasesFromJson(_minimalValidJson);
      final fromMap = loadHistoryCasesFromMap(_minimalValidMap());

      expect(fromJson.cases.single.name, 'minimal');
      expect(fromMap.cases.single.name, 'minimal');
    });

    test('rejects malformed JSON and a non-object root', () {
      expect(
        () => loadHistoryCasesFromJson('{'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => loadHistoryCasesFromJson('[]'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects missing, zero, future, and wrongly typed versions', () {
      for (final version in <Object?>[null, 0, 2, '1']) {
        final map = _minimalValidMap();
        if (version == null) {
          map.remove('version');
        } else {
          map['version'] = version;
        }

        expect(
          () => loadHistoryCasesFromMap(map),
          throwsA(isA<FormatException>()),
          reason: 'version=$version',
        );
      }
    });

    test('rejects missing fields and wrong field types', () {
      final cases = <Map<String, Object?>>[
        _mutatedCase((fixtureCase) => fixtureCase.remove('name')),
        _mutatedCase((fixtureCase) => fixtureCase['rolloverMinute'] = '0'),
        _mutatedCase((fixtureCase) => fixtureCase['inputs'] = <Object?>{}),
        _mutatedCase((fixtureCase) {
          final input = (fixtureCase['inputs']! as List<Object?>).single;
          (input as Map<String, Object?>)['valueMilli'] = 1.5;
        }),
      ];

      for (final map in cases) {
        expect(
          () => loadHistoryCasesFromMap(map),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('rejects invalid IANA IDs, offsets, millis strings, and enums', () {
      final cases = <Map<String, Object?>>[
        _mutatedCase((fixtureCase) {
          _input(fixtureCase)['timezoneId'] = 'not-an-iana-zone';
        }),
        _mutatedCase((fixtureCase) {
          _input(fixtureCase)['utcOffsetMinutes'] = 841;
        }),
        _mutatedCase((fixtureCase) {
          _input(fixtureCase)['occurredAtUtcMillis'] = 1772380800000;
        }),
        _mutatedCase((fixtureCase) {
          _input(fixtureCase)['occurredAtUtcMillis'] = '1.5';
        }),
        _mutatedCase((fixtureCase) {
          _input(fixtureCase)['writeSource'] = 'unknown';
        }),
        _mutatedCase((fixtureCase) {
          _schedule(fixtureCase)['kind'] = 'daily';
        }),
      ];

      for (final map in cases) {
        expect(
          () => loadHistoryCasesFromMap(map),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('rejects a syntactically valid but unsupported timezone ID', () {
      final map = _mutatedCase((fixtureCase) {
        _input(fixtureCase)['timezoneId'] = 'Mars/Olympus';
      });

      expect(
        () => loadHistoryCasesFromMap(map),
        throwsA(isA<FormatException>()),
      );
    });

    test('normalizes an out-of-range UTC millisecond to FormatException', () {
      final map = _mutatedCase((fixtureCase) {
        _input(fixtureCase)['occurredAtUtcMillis'] = '9223372036854775807';
      });

      expect(
        () => loadHistoryCasesFromMap(map),
        throwsA(isA<FormatException>()),
      );
    });

    test('normalizes invalid domain objects to FormatException', () {
      final cases = <Map<String, Object?>>[
        _mutatedCase((fixtureCase) {
          _schedule(fixtureCase)
            ..['weekdaysMask'] = 0
            ..['weeklyTargetDays'] = 0;
        }),
        _mutatedCase((fixtureCase) {
          final record = _record(fixtureCase);
          record['updatedAtUtcMillis'] = '1772380799999';
        }),
        _mutatedCase((fixtureCase) {
          final pause = _pause(fixtureCase);
          pause['endsOn'] = '2026-02-28';
        }),
      ];

      for (final map in cases) {
        expect(
          () => loadHistoryCasesFromMap(map),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('rejects duplicate case names', () {
      final map = _minimalValidMap();
      final fixtureCase = map['cases']! as List<Object?>;
      fixtureCase.add(jsonDecode(jsonEncode(fixtureCase.single)));

      expect(
        () => loadHistoryCasesFromMap(map),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

Map<String, Object?> _minimalValidMap() {
  return (jsonDecode(_minimalValidJson) as Map).cast<String, Object?>();
}

Map<String, Object?> _mutatedCase(
  void Function(Map<String, Object?> fixtureCase) mutate,
) {
  final map = _minimalValidMap();
  final fixtureCase = (map['cases']! as List<Object?>).single;
  mutate((fixtureCase as Map).cast<String, Object?>());
  return map;
}

Map<String, Object?> _input(Map<String, Object?> fixtureCase) {
  return ((fixtureCase['inputs']! as List<Object?>).single as Map)
      .cast<String, Object?>();
}

Map<String, Object?> _schedule(Map<String, Object?> fixtureCase) {
  return ((fixtureCase['schedules']! as List<Object?>).single as Map)
      .cast<String, Object?>();
}

Map<String, Object?> _record(Map<String, Object?> fixtureCase) {
  return ((fixtureCase['records']! as List<Object?>).single as Map)
      .cast<String, Object?>();
}

Map<String, Object?> _pause(Map<String, Object?> fixtureCase) {
  fixtureCase['pauses'] = <Object?>[
    <String, Object?>{
      'id': 'pause-minimal',
      'habitId': 'habit-minimal',
      'startsOn': '2026-03-02',
      'endsOn': '2026-03-03',
      'createdAtUtcMillis': '1772380800000',
    },
  ];
  return ((fixtureCase['pauses']! as List<Object?>).single as Map)
      .cast<String, Object?>();
}

const _minimalValidJson = '''
{
  "version": 1,
  "cases": [
    {
      "name": "minimal",
      "rolloverMinute": 0,
      "schedules": [
        {
          "id": "schedule-minimal",
          "habitId": "habit-minimal",
          "kind": "weekdays",
          "weekdaysMask": 1,
          "weeklyTargetDays": 1,
          "dailyTargetValueMilli": 1000,
          "effectiveFrom": "2026-03-02",
          "effectiveUntil": null,
          "createdAtUtcMillis": "1772380800000"
        }
      ],
      "pauses": [],
      "records": [
        {
          "habitId": "habit-minimal",
          "businessDate": "2026-03-02",
          "valueMilli": 1000,
          "isComplete": true,
          "timezoneId": "Asia/Shanghai",
          "utcOffsetMinutes": 480,
          "createdAtUtcMillis": "1772380800000",
          "updatedAtUtcMillis": "1772380800000",
          "writeSource": "app"
        }
      ],
      "inputs": [
        {
          "occurredAtUtcMillis": "1772380800000",
          "timezoneId": "Asia/Shanghai",
          "utcOffsetMinutes": 480,
          "businessDate": "2026-03-02",
          "valueMilli": 1000,
          "writeSource": "app"
        }
      ]
    }
  ]
}
''';
