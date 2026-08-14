import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'statistics_cases_loader.dart';

void main() {
  final fixture = File(
    'test/fixtures/statistics/statistics_cases_v1.json',
  ).readAsStringSync();

  test('loads the closed v1 fixture with every required case family', () {
    final cases = parseStatisticsCases(fixture);

    expect(cases, hasLength(10));
    expect(cases.map((value) => value.id).toSet(), {
      'weekdays_all_record_types',
      'quota_achieved_week',
      'start_midweek',
      'archived_pause',
      'mixed_legacy_week',
      'cross_month_monday_ownership',
      'quota_provisional',
      'quota_skipped',
      'month_starts_sunday',
      'cross_year_monday_ownership',
    });
    expect(
      cases.first.snapshot.habits.map((habit) => habit.recordType.name),
      containsAll(['boolean', 'count', 'number', 'duration']),
    );
    expect(() => cases.clear(), throwsUnsupportedError);
  });

  test('rejects root, case, and nested shape drift', () {
    final root = jsonDecode(fixture) as Map<String, Object?>;
    final first =
        (root['cases']! as List<Object?>).first as Map<String, Object?>;
    final mutations = <Map<String, Object?>>[
      {...root, 'extra': true},
      {
        ...root,
        'cases': [
          {...first, 'route': '/statistics'},
        ],
      },
      {
        ...root,
        'cases': [
          {
            ...first,
            'habits': [
              {...(first['habits']! as List).first as Map, 'extra': true},
            ],
          },
        ],
      },
    ];

    for (final mutation in mutations) {
      expect(
        () => parseStatisticsCases(jsonEncode(mutation)),
        throwsFormatException,
      );
    }
  });

  test(
    'rejects version, enum, duplicate record date, and duplicate case id',
    () {
      final root = jsonDecode(fixture) as Map<String, Object?>;
      final cases = root['cases']! as List<Object?>;
      final first = cases.first as Map<String, Object?>;
      final firstRecord = (first['records']! as List).first as Map;
      final mutations = <Map<String, Object?>>[
        {...root, 'version': 2},
        {
          ...root,
          'cases': [
            {
              ...first,
              'habits': [
                {
                  ...(first['habits']! as List).first as Map,
                  'recordType': 'future',
                },
              ],
            },
          ],
        },
        {
          ...root,
          'cases': [
            {
              ...first,
              'records': [firstRecord, firstRecord],
            },
          ],
        },
        {
          ...root,
          'cases': [first, first],
        },
      ];

      for (final mutation in mutations) {
        expect(
          () => parseStatisticsCases(jsonEncode(mutation)),
          throwsFormatException,
        );
      }
    },
  );

  test('rejects extra and missing keys in every nested object family', () {
    Map<String, Object?> mutate(
      String family,
      void Function(Map<String, Object?> value) change,
    ) {
      final root = jsonDecode(fixture) as Map<String, Object?>;
      final cases = root['cases']! as List<Object?>;
      final target = family == 'pause'
          ? cases[3] as Map<String, Object?>
          : cases.first as Map<String, Object?>;
      final value = family == 'expected'
          ? target['expected']! as Map<String, Object?>
          : (target['${family}s']! as List<Object?>).first
                as Map<String, Object?>;
      change(value);
      return root;
    }

    final mutations = <Map<String, Object?>>[];
    for (final entry in const {
      'schedule': 'id',
      'pause': 'id',
      'record': 'habitId',
      'expected': 'period',
    }.entries) {
      mutations
        ..add(mutate(entry.key, (value) => value['extra'] = true))
        ..add(mutate(entry.key, (value) => value.remove(entry.value)));
    }

    for (final mutation in mutations) {
      expect(
        () => parseStatisticsCases(jsonEncode(mutation)),
        throwsFormatException,
      );
    }
  });

  test('rejects every closed enum family', () {
    Map<String, Object?> mutate(int caseIndex, String family, String field) {
      final root = jsonDecode(fixture) as Map<String, Object?>;
      final target =
          (root['cases']! as List<Object?>)[caseIndex] as Map<String, Object?>;
      final value = family == 'expected'
          ? target['expected']! as Map<String, Object?>
          : (target['${family}s']! as List<Object?>).first
                as Map<String, Object?>;
      value[field] = 'future';
      return root;
    }

    for (final mutation in [
      mutate(0, 'habit', 'recordType'),
      mutate(0, 'habit', 'status'),
      mutate(0, 'schedule', 'kind'),
      mutate(0, 'record', 'writeSource'),
      mutate(0, 'expected', 'period'),
    ]) {
      expect(
        () => parseStatisticsCases(jsonEncode(mutation)),
        throwsFormatException,
      );
    }
  });

  test('rejects duplicate identities and orphan nested rows', () {
    Map<String, Object?> root() => jsonDecode(fixture) as Map<String, Object?>;

    final duplicateHabit = root();
    final duplicateCase =
        (duplicateHabit['cases']! as List<Object?>).first
            as Map<String, Object?>;
    final habits = duplicateCase['habits']! as List<Object?>;
    habits.add(habits.first);

    final orphanSchedule = root();
    final orphanCase =
        (orphanSchedule['cases']! as List<Object?>).first
            as Map<String, Object?>;
    final schedule =
        (orphanCase['schedules']! as List<Object?>).first
            as Map<String, Object?>;
    schedule['habitId'] = 'missing';

    for (final mutation in [duplicateHabit, orphanSchedule]) {
      expect(
        () => parseStatisticsCases(jsonEncode(mutation)),
        throwsFormatException,
      );
    }
  });
}
