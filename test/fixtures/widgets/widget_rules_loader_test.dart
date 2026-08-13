import 'dart:convert';
import 'dart:io';

import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_rules_loader.dart';

void main() {
  late String source;

  setUpAll(() {
    source = File(
      'test/fixtures/widgets/widget_rules_v1.json',
    ).readAsStringSync();
  });

  test('shared widget rules fixture closes required M5 coverage', () {
    final fixture = WidgetRulesLoader.load(source);

    expect(fixture.version, 1);
    expect(
      fixture.businessDateCases.map((value) => value['timezone_id']).toSet(),
      containsAll(<String>{'UTC', 'Asia/Shanghai', 'America/New_York'}),
    );
    expect(
      fixture.businessDateCases.map((value) => value['boundary']).toSet(),
      containsAll(<String>{
        'before_rollover',
        'at_rollover',
        'dst_gap_before',
        'dst_gap_after',
        'dst_overlap_first',
        'dst_overlap_second',
      }),
    );
    expect(
      fixture.projectionCases.map((value) => value['size_class']).toSet(),
      <String>{'small', 'medium', 'large'},
    );
    expect(
      fixture.projectionCases
          .expand((value) => value['habits']! as List<Object?>)
          .map((value) => (value! as Map<String, Object?>)['record_type'])
          .toSet(),
      RecordType.values.map((value) => value.databaseCode).toSet(),
    );
    final schedules = fixture.projectionCases
        .expand((value) => value['schedule_versions']! as List<Object?>)
        .map((value) => (value! as Map<String, Object?>)['kind'])
        .toSet();
    expect(
      schedules,
      ScheduleKind.values.map((value) => value.databaseCode).toSet(),
    );
    expect(
      fixture.projectionCases.any(
        (value) => (value['pauses']! as List<Object?>).isNotEmpty,
      ),
      isTrue,
    );
    expect(
      fixture.projectionCases.every(
        (value) =>
            ((value['expected']! as Map<String, Object?>)['overflow_count']
                as int) ==
            0,
      ),
      isTrue,
    );
  });

  test('projection capacities match production size classes exactly', () {
    final fixture = WidgetRulesLoader.load(source);

    expect(
      <String, int>{
        for (final value in fixture.projectionCases)
          value['size_class']! as String: value['capacity']! as int,
      },
      <String, int>{'small': 0, 'medium': 3, 'large': 50},
    );
  });

  test(
    'loader rejects projection capacity that differs from its size class',
    () {
      expect(
        () => WidgetRulesLoader.load(
          source.replaceFirst('"capacity": 0', '"capacity": 1'),
        ),
        throwsFormatException,
      );
    },
  );

  test('loader rejects unknown fields at every closed level', () {
    final decoded = jsonDecode(source) as Map<String, Object?>;
    decoded['unknown'] = true;
    expect(
      () => WidgetRulesLoader.load(jsonEncode(decoded)),
      throwsFormatException,
    );

    final nested = jsonDecode(source) as Map<String, Object?>;
    final businessCase =
        (nested['business_date_cases']! as List<Object?>).first
            as Map<String, Object?>;
    businessCase['unknown'] = true;
    expect(
      () => WidgetRulesLoader.load(jsonEncode(nested)),
      throwsFormatException,
    );
  });

  test('loader rejects duplicate keys', () {
    expect(
      () => WidgetRulesLoader.load(
        source.replaceFirst('{', '{"schema_version":1,'),
      ),
      throwsFormatException,
    );
  });

  test('loader rejects integers outside signed Int64', () {
    final overflowing = source.replaceFirst(
      '1786420799000',
      '9223372036854775808',
    );
    expect(() => WidgetRulesLoader.load(overflowing), throwsFormatException);
  });

  test('loader rejects unknown enums', () {
    expect(
      () => WidgetRulesLoader.load(
        source.replaceFirst(
          '"record_type": "boolean"',
          '"record_type": "mood"',
        ),
      ),
      throwsFormatException,
    );
    expect(
      () => WidgetRulesLoader.load(
        source.replaceFirst('"size_class": "small"', '"size_class": "huge"'),
      ),
      throwsFormatException,
    );
    expect(
      () => WidgetRulesLoader.load(
        source.replaceFirst('"kind": "weekdays"', '"kind": "daily"'),
      ),
      throwsFormatException,
    );
  });
}
