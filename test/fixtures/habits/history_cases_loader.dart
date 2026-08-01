import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit_pause.dart';
import 'package:dailygram/features/habits/domain/habit_record.dart';
import 'package:dailygram/features/habits/domain/habit_schedule_version.dart';

const _supportedVersion = 1;
const _supportedTimezoneIds = {
  'Asia/Shanghai',
  'America/New_York',
  'America/Los_Angeles',
};
final _ianaTimezonePattern = RegExp(
  r'^[A-Za-z0-9._+-]+(?:/[A-Za-z0-9._+-]+)+$',
);
final _decimalMillisPattern = RegExp(r'^\d+$');

typedef PackageUriResolver = Future<Uri?> Function(Uri packageUri);

final class HistoryCasesDocument {
  const HistoryCasesDocument({required this.version, required this.cases});

  final int version;
  final List<HistoryFixtureCase> cases;

  HistoryFixtureCase caseNamed(String name) {
    for (final fixtureCase in cases) {
      if (fixtureCase.name == name) {
        return fixtureCase;
      }
    }
    throw StateError('Unknown history fixture case: $name');
  }
}

final class HistoryFixtureCase {
  const HistoryFixtureCase({
    required this.name,
    required this.rolloverMinute,
    required this.schedules,
    required this.pauses,
    required this.records,
    required this.inputs,
  });

  final String name;
  final int rolloverMinute;
  final List<HabitScheduleVersion> schedules;
  final List<HabitPause> pauses;
  final List<HabitRecord> records;
  final List<HistoryFixtureInput> inputs;
}

final class HistoryFixtureInput {
  const HistoryFixtureInput({
    required this.occurredAtUtc,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.businessDate,
    required this.valueMilli,
    required this.writeSource,
  });

  final DateTime occurredAtUtc;
  final String timezoneId;
  final int utcOffsetMinutes;
  final BusinessDate businessDate;
  final int valueMilli;
  final WriteSource writeSource;
}

Future<HistoryCasesDocument> loadHistoryCasesFixture({
  PackageUriResolver? packageUriResolver,
}) async {
  final fixtureUri = await _resolveDefaultFixtureUri(
    packageUriResolver ?? Isolate.resolvePackageUri,
  );
  try {
    return await loadHistoryCasesFromFile(File.fromUri(fixtureUri));
  } on FileSystemException catch (error) {
    throw FormatException('Unable to read the history fixture.', error);
  }
}

Future<Uri> _resolveDefaultFixtureUri(PackageUriResolver resolver) async {
  final Uri? packageUri;
  try {
    packageUri = await resolver(Uri.parse('package:dailygram/main.dart'));
  } on UnsupportedError catch (error) {
    throw FormatException(
      'Unable to resolve the dailygram package URI.',
      error,
    );
  }

  if (packageUri == null) {
    throw const FormatException('Unable to resolve the dailygram package URI.');
  }
  if (packageUri.scheme != 'file') {
    throw FormatException(
      'The dailygram package URI must resolve to a local file URI.',
      packageUri,
    );
  }
  return packageUri.resolve('../test/fixtures/habits/history_cases_v1.json');
}

Future<HistoryCasesDocument> loadHistoryCasesFromFile(File file) async {
  return loadHistoryCasesFromJson(await file.readAsString());
}

HistoryCasesDocument loadHistoryCasesFromJson(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    rethrow;
  }
  if (decoded is! Map) {
    throw const FormatException('History fixture root must be an object.');
  }
  return loadHistoryCasesFromMap(decoded.cast<String, Object?>());
}

HistoryCasesDocument loadHistoryCasesFromMap(Map<String, Object?> map) {
  final version = _requiredInt(map, 'version');
  if (version != _supportedVersion) {
    throw FormatException('Unsupported history fixture version: $version');
  }

  final caseValues = _requiredList(map, 'cases');
  final cases = caseValues
      .map((value) => _parseCase(_requiredObject(value, 'case')))
      .toList(growable: false);
  final names = <String>{};
  for (final fixtureCase in cases) {
    if (!names.add(fixtureCase.name)) {
      throw FormatException(
        'Duplicate history fixture case: ${fixtureCase.name}',
      );
    }
  }
  return HistoryCasesDocument(
    version: version,
    cases: List.unmodifiable(cases),
  );
}

HistoryFixtureCase _parseCase(Map<String, Object?> map) {
  final rolloverMinute = _requiredInt(map, 'rolloverMinute');
  if (rolloverMinute < 0 || rolloverMinute >= 24 * 60) {
    throw FormatException('Invalid rolloverMinute: $rolloverMinute');
  }
  return HistoryFixtureCase(
    name: _requiredNonBlankString(map, 'name'),
    rolloverMinute: rolloverMinute,
    schedules: List.unmodifiable(
      _requiredList(
        map,
        'schedules',
      ).map((value) => _parseSchedule(_requiredObject(value, 'schedule'))),
    ),
    pauses: List.unmodifiable(
      _requiredList(
        map,
        'pauses',
      ).map((value) => _parsePause(_requiredObject(value, 'pause'))),
    ),
    records: List.unmodifiable(
      _requiredList(
        map,
        'records',
      ).map((value) => _parseRecord(_requiredObject(value, 'record'))),
    ),
    inputs: List.unmodifiable(
      _requiredList(
        map,
        'inputs',
      ).map((value) => _parseInput(_requiredObject(value, 'input'))),
    ),
  );
}

HabitScheduleVersion _parseSchedule(Map<String, Object?> map) {
  return _domainObject(
    () => HabitScheduleVersion(
      id: _requiredNonBlankString(map, 'id'),
      habitId: _requiredNonBlankString(map, 'habitId'),
      kind: ScheduleKind.fromDatabaseCode(_requiredString(map, 'kind')),
      weekdaysMask: _requiredInt(map, 'weekdaysMask'),
      weeklyTargetDays: _requiredInt(map, 'weeklyTargetDays'),
      dailyTargetValueMilli: _requiredInt(map, 'dailyTargetValueMilli'),
      effectiveFrom: BusinessDate.parse(_requiredString(map, 'effectiveFrom')),
      effectiveUntil: _optionalDate(map, 'effectiveUntil'),
      createdAtUtc: _requiredUtcMillis(map, 'createdAtUtcMillis'),
    ),
  );
}

HabitPause _parsePause(Map<String, Object?> map) {
  return _domainObject(
    () => HabitPause(
      id: _requiredNonBlankString(map, 'id'),
      habitId: _requiredNonBlankString(map, 'habitId'),
      startsOn: BusinessDate.parse(_requiredString(map, 'startsOn')),
      endsOn: _optionalDate(map, 'endsOn'),
      createdAtUtc: _requiredUtcMillis(map, 'createdAtUtcMillis'),
    ),
  );
}

HabitRecord _parseRecord(Map<String, Object?> map) {
  final timezoneId = _requiredTimezoneId(map, 'timezoneId');
  final utcOffsetMinutes = _requiredUtcOffset(map, 'utcOffsetMinutes');
  return _domainObject(
    () => HabitRecord(
      habitId: _requiredNonBlankString(map, 'habitId'),
      businessDate: BusinessDate.parse(_requiredString(map, 'businessDate')),
      valueMilli: _requiredInt(map, 'valueMilli'),
      isComplete: _requiredBool(map, 'isComplete'),
      timezoneId: timezoneId,
      utcOffsetMinutes: utcOffsetMinutes,
      createdAtUtc: _requiredUtcMillis(map, 'createdAtUtcMillis'),
      updatedAtUtc: _requiredUtcMillis(map, 'updatedAtUtcMillis'),
      writeSource: WriteSource.fromDatabaseCode(
        _requiredString(map, 'writeSource'),
      ),
    ),
  );
}

HistoryFixtureInput _parseInput(Map<String, Object?> map) {
  final valueMilli = _requiredInt(map, 'valueMilli');
  if (valueMilli < 0) {
    throw FormatException('Invalid input valueMilli: $valueMilli');
  }
  return HistoryFixtureInput(
    occurredAtUtc: _requiredUtcMillis(map, 'occurredAtUtcMillis'),
    timezoneId: _requiredTimezoneId(map, 'timezoneId'),
    utcOffsetMinutes: _requiredUtcOffset(map, 'utcOffsetMinutes'),
    businessDate: BusinessDate.parse(_requiredString(map, 'businessDate')),
    valueMilli: valueMilli,
    writeSource: WriteSource.fromDatabaseCode(
      _requiredString(map, 'writeSource'),
    ),
  );
}

T _domainObject<T>(T Function() build) {
  try {
    return build();
  } on FormatException {
    rethrow;
  } on ArgumentError catch (error) {
    throw FormatException('Invalid history fixture domain value.', error);
  }
}

BusinessDate? _optionalDate(Map<String, Object?> map, String field) {
  if (!map.containsKey(field)) {
    throw FormatException('Missing required field: $field');
  }
  final value = map[field];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Field $field must be a string or null.');
  }
  return BusinessDate.parse(value);
}

DateTime _requiredUtcMillis(Map<String, Object?> map, String field) {
  final value = _requiredString(map, field);
  if (!_decimalMillisPattern.hasMatch(value)) {
    throw FormatException('Field $field must be a decimal millisecond string.');
  }
  final milliseconds = int.tryParse(value);
  if (milliseconds == null) {
    throw FormatException(
      'Field $field is outside the supported integer range.',
    );
  }
  try {
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  } on RangeError catch (error) {
    throw FormatException('Field $field is outside the DateTime range.', error);
  } on ArgumentError catch (error) {
    throw FormatException('Field $field is outside the DateTime range.', error);
  }
}

String _requiredTimezoneId(Map<String, Object?> map, String field) {
  final value = _requiredString(map, field);
  if (!_ianaTimezonePattern.hasMatch(value)) {
    throw FormatException('Field $field must be an IANA timezone ID.');
  }
  if (!_supportedTimezoneIds.contains(value)) {
    throw FormatException(
      'Field $field is not supported by fixture version 1.',
    );
  }
  return value;
}

int _requiredUtcOffset(Map<String, Object?> map, String field) {
  final value = _requiredInt(map, field);
  if (value < -840 || value > 840) {
    throw FormatException('Field $field must be between -840 and 840.');
  }
  return value;
}

Map<String, Object?> _requiredObject(Object? value, String field) {
  if (value is! Map) {
    throw FormatException('Field $field must be an object.');
  }
  try {
    return value.cast<String, Object?>();
  } on TypeError {
    throw FormatException('Field $field must use string keys.');
  }
}

List<Object?> _requiredList(Map<String, Object?> map, String field) {
  final value = map[field];
  if (value is! List) {
    throw FormatException('Field $field must be a list.');
  }
  return value.cast<Object?>();
}

String _requiredNonBlankString(Map<String, Object?> map, String field) {
  final value = _requiredString(map, field);
  if (value.trim().isEmpty) {
    throw FormatException('Field $field must not be blank.');
  }
  return value;
}

String _requiredString(Map<String, Object?> map, String field) {
  final value = map[field];
  if (value is! String) {
    throw FormatException('Field $field must be a string.');
  }
  return value;
}

int _requiredInt(Map<String, Object?> map, String field) {
  final value = map[field];
  if (value is! int) {
    throw FormatException('Field $field must be an integer.');
  }
  return value;
}

bool _requiredBool(Map<String, Object?> map, String field) {
  final value = map[field];
  if (value is! bool) {
    throw FormatException('Field $field must be a boolean.');
  }
  return value;
}
