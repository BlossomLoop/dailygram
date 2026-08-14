import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';

final class StatisticsFixtureExpected {
  const StatisticsFixtureExpected({
    required this.period,
    required this.anchor,
    required this.completedUnits,
    required this.targetUnits,
    required this.eligibleHabitCount,
    required this.provisional,
    required this.cumulativeAchievedHabitDays,
  });

  final StatisticsPeriod period;
  final BusinessDate anchor;
  final int completedUnits;
  final int targetUnits;
  final int eligibleHabitCount;
  final bool provisional;
  final int cumulativeAchievedHabitDays;
}

final class StatisticsFixtureCase {
  const StatisticsFixtureCase({
    required this.id,
    required this.asOf,
    required this.snapshot,
    required this.expected,
  });

  final String id;
  final BusinessDate asOf;
  final StatisticsSnapshot snapshot;
  final StatisticsFixtureExpected expected;
}

List<StatisticsFixtureCase> loadStatisticsCases(String path) =>
    parseStatisticsCases(File(path).readAsStringSync());

List<StatisticsFixtureCase> parseStatisticsCases(String source) {
  final root = _object(jsonDecode(source), 'root');
  _expectKeys(root, const {'version', 'cases'}, 'root');
  if (_integer(root['version'], 'version') != 1) {
    throw const FormatException('Statistics fixture version must be 1.');
  }
  final values = _array(root['cases'], 'cases');
  final ids = <String>{};
  final result = <StatisticsFixtureCase>[];
  for (var index = 0; index < values.length; index++) {
    final value = _parseCase(_object(values[index], 'cases[$index]'));
    if (!ids.add(value.id)) {
      throw FormatException('Duplicate statistics case id ${value.id}.');
    }
    result.add(value);
  }
  return List<StatisticsFixtureCase>.unmodifiable(result);
}

StatisticsFixtureCase _parseCase(Map<String, Object?> value) {
  _expectKeys(value, const {
    'id',
    'asOf',
    'habits',
    'schedules',
    'pauses',
    'records',
    'expected',
  }, 'case');
  final habits = _array(value['habits'], 'habits')
      .map((entry) => _parseHabit(_object(entry, 'habit')))
      .toList(growable: false);
  final schedules = _array(value['schedules'], 'schedules')
      .map((entry) => _parseSchedule(_object(entry, 'schedule')))
      .toList(growable: false);
  final pauses = _array(value['pauses'], 'pauses')
      .map((entry) => _parsePause(_object(entry, 'pause')))
      .toList(growable: false);
  final records = _array(value['records'], 'records')
      .map((entry) => _parseRecord(_object(entry, 'record')))
      .toList(growable: false);
  final recordKeys = <String>{};
  for (final record in records) {
    if (!recordKeys.add('${record.habitId}:${record.businessDate}')) {
      throw FormatException(
        'Duplicate record date ${record.habitId}:${record.businessDate}.',
      );
    }
  }
  final asOf = _date(value['asOf'], 'asOf');
  final expected = _parseExpected(_object(value['expected'], 'expected'));
  late final StatisticsPeriodKey periodKey;
  try {
    periodKey = StatisticsPeriodKey(
      period: expected.period,
      anchorBusinessDate: expected.anchor,
    );
  } on ArgumentError catch (error) {
    throw FormatException(error.message?.toString() ?? 'Invalid period key.');
  }
  var coveredFrom = periodKey.projectionFromInclusive;
  for (final habit in habits) {
    if (habit.startsOn < coveredFrom) coveredFrom = habit.startsOn;
  }
  final coveredTo = periodKey.projectionToInclusive > asOf
      ? periodKey.projectionToInclusive
      : asOf;
  late final StatisticsSnapshot snapshot;
  try {
    snapshot = StatisticsSnapshot(
      coveredFromInclusive: coveredFrom,
      coveredToInclusive: coveredTo,
      habits: habits,
      schedules: schedules,
      pauses: pauses,
      records: records,
    );
  } on StateError catch (error) {
    throw FormatException(error.message);
  }
  return StatisticsFixtureCase(
    id: _string(value['id'], 'id'),
    asOf: asOf,
    snapshot: snapshot,
    expected: expected,
  );
}

Habit _parseHabit(Map<String, Object?> value) {
  _expectKeys(value, const {
    'id',
    'name',
    'recordType',
    'unit',
    'targetValueMilli',
    'widgetStepMilli',
    'colorToken',
    'sortOrder',
    'status',
    'startsOn',
  }, 'habit');
  return Habit(
    id: _string(value['id'], 'habit.id'),
    name: _string(value['name'], 'habit.name'),
    recordType: RecordType.fromDatabaseCode(
      _string(value['recordType'], 'habit.recordType'),
    ),
    unit: _string(value['unit'], 'habit.unit'),
    targetValueMilli: _integer(
      value['targetValueMilli'],
      'habit.targetValueMilli',
    ),
    widgetStepMilli: _integer(
      value['widgetStepMilli'],
      'habit.widgetStepMilli',
    ),
    colorToken: _string(value['colorToken'], 'habit.colorToken'),
    sortOrder: _integer(value['sortOrder'], 'habit.sortOrder'),
    status: HabitStatus.fromDatabaseCode(
      _string(value['status'], 'habit.status'),
    ),
    startsOn: _date(value['startsOn'], 'habit.startsOn'),
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
  );
}

HabitScheduleVersion _parseSchedule(Map<String, Object?> value) {
  _expectKeys(value, const {
    'id',
    'habitId',
    'kind',
    'effectiveFrom',
    'effectiveUntil',
    'weekdaysMask',
    'weeklyTargetDays',
    'dailyTargetValueMilli',
  }, 'schedule');
  return HabitScheduleVersion(
    id: _string(value['id'], 'schedule.id'),
    habitId: _string(value['habitId'], 'schedule.habitId'),
    kind: ScheduleKind.fromDatabaseCode(
      _string(value['kind'], 'schedule.kind'),
    ),
    effectiveFrom: _date(value['effectiveFrom'], 'schedule.effectiveFrom'),
    effectiveUntil: _nullableDate(
      value['effectiveUntil'],
      'schedule.effectiveUntil',
    ),
    weekdaysMask: _integer(value['weekdaysMask'], 'schedule.weekdaysMask'),
    weeklyTargetDays: _integer(
      value['weeklyTargetDays'],
      'schedule.weeklyTargetDays',
    ),
    dailyTargetValueMilli: _integer(
      value['dailyTargetValueMilli'],
      'schedule.dailyTargetValueMilli',
    ),
    createdAtUtc: DateTime.utc(2026),
  );
}

HabitPause _parsePause(Map<String, Object?> value) {
  _expectKeys(value, const {'id', 'habitId', 'startsOn', 'endsOn'}, 'pause');
  return HabitPause(
    id: _string(value['id'], 'pause.id'),
    habitId: _string(value['habitId'], 'pause.habitId'),
    startsOn: _date(value['startsOn'], 'pause.startsOn'),
    endsOn: _nullableDate(value['endsOn'], 'pause.endsOn'),
    createdAtUtc: DateTime.utc(2026),
  );
}

HabitRecord _parseRecord(Map<String, Object?> value) {
  _expectKeys(value, const {
    'habitId',
    'businessDate',
    'valueMilli',
    'isComplete',
    'writeSource',
  }, 'record');
  return HabitRecord(
    habitId: _string(value['habitId'], 'record.habitId'),
    businessDate: _date(value['businessDate'], 'record.businessDate'),
    valueMilli: _integer(value['valueMilli'], 'record.valueMilli'),
    isComplete: _boolean(value['isComplete'], 'record.isComplete'),
    timezoneId: 'Asia/Shanghai',
    utcOffsetMinutes: 480,
    createdAtUtc: DateTime.utc(2026),
    updatedAtUtc: DateTime.utc(2026),
    writeSource: WriteSource.fromDatabaseCode(
      _string(value['writeSource'], 'record.writeSource'),
    ),
  );
}

StatisticsFixtureExpected _parseExpected(Map<String, Object?> value) {
  _expectKeys(value, const {
    'period',
    'anchor',
    'completedUnits',
    'targetUnits',
    'eligibleHabitCount',
    'provisional',
    'cumulativeAchievedHabitDays',
  }, 'expected');
  final periodCode = _string(value['period'], 'expected.period');
  final period = switch (periodCode) {
    'week' => StatisticsPeriod.week,
    'month' => StatisticsPeriod.month,
    _ => throw FormatException('Unknown statistics period: $periodCode'),
  };
  return StatisticsFixtureExpected(
    period: period,
    anchor: _date(value['anchor'], 'expected.anchor'),
    completedUnits: _integer(
      value['completedUnits'],
      'expected.completedUnits',
    ),
    targetUnits: _integer(value['targetUnits'], 'expected.targetUnits'),
    eligibleHabitCount: _integer(
      value['eligibleHabitCount'],
      'expected.eligibleHabitCount',
    ),
    provisional: _boolean(value['provisional'], 'expected.provisional'),
    cumulativeAchievedHabitDays: _integer(
      value['cumulativeAchievedHabitDays'],
      'expected.cumulativeAchievedHabitDays',
    ),
  );
}

Map<String, Object?> _object(Object? value, String field) {
  if (value is! Map<String, Object?>) {
    throw FormatException('$field must be an object.');
  }
  return value;
}

List<Object?> _array(Object? value, String field) {
  if (value is! List<Object?>) {
    throw FormatException('$field must be an array.');
  }
  return value;
}

String _string(Object? value, String field) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('$field must be a non-empty string.');
  }
  return value;
}

int _integer(Object? value, String field) {
  if (value is! int) throw FormatException('$field must be an integer.');
  return value;
}

bool _boolean(Object? value, String field) {
  if (value is! bool) throw FormatException('$field must be a boolean.');
  return value;
}

BusinessDate _date(Object? value, String field) =>
    BusinessDate.parse(_string(value, field));

BusinessDate? _nullableDate(Object? value, String field) =>
    value == null ? null : _date(value, field);

void _expectKeys(
  Map<String, Object?> value,
  Set<String> expected,
  String field,
) {
  if (value.keys.toSet().length != expected.length ||
      !value.keys.toSet().containsAll(expected)) {
    throw FormatException('$field shape is not closed.');
  }
}
