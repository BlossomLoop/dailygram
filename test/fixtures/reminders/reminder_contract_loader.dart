import 'dart:convert';

import 'package:dailygram/core/time/business_date.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

final class ReminderContractFixture {
  const ReminderContractFixture({
    required this.wallClockCases,
    required this.elapsedCases,
    required this.weekCases,
    required this.stableIdCases,
    required this.payloadCases,
  });

  final List<Map<String, Object?>> wallClockCases;
  final List<Map<String, Object?>> elapsedCases;
  final List<Map<String, Object?>> weekCases;
  final List<Map<String, Object?>> stableIdCases;
  final List<Map<String, Object?>> payloadCases;
}

final class ReminderContractLoader {
  const ReminderContractLoader();

  static const _rootFields = {
    'contract_version',
    'wall_clock_cases',
    'elapsed_cases',
    'week_cases',
    'stable_id_cases',
    'payload_cases',
  };

  ReminderContractFixture loadString(String source) {
    timezone_data.initializeTimeZones();
    final root = _object(jsonDecode(source), 'root');
    _exactFields(root, _rootFields, 'root');
    if (root['contract_version'] != 1) {
      throw const FormatException('Unsupported reminder contract version.');
    }

    final wall = _cases(root['wall_clock_cases'], 'wall_clock_cases', const {
      'id',
      'timezone_id',
      'business_date',
      'rollover_minute',
      'minute_of_day',
      'expected_fire_at_utc',
    });
    for (final value in wall) {
      final timezoneId = _requiredString(
        value['timezone_id'],
        'wall_clock_cases.timezone_id',
      );
      _iana(timezoneId, 'wall_clock_cases.timezone_id');
      BusinessDate.parse(
        _requiredString(value['business_date'], 'business_date'),
      );
      _minute(
        _requiredInt(value['rollover_minute'], 'rollover_minute'),
        'rollover_minute',
      );
      _minute(
        _requiredInt(value['minute_of_day'], 'minute_of_day'),
        'minute_of_day',
      );
      _utc(value['expected_fire_at_utc'], 'expected_fire_at_utc');
    }

    final elapsed = _cases(root['elapsed_cases'], 'elapsed_cases', const {
      'id',
      'timezone_id',
      'rollover_minute',
      'business_date',
      'start_at_utc',
      'elapsed_minutes',
      'expected_at_utc',
      'expected_same_business_date',
    });
    for (final value in elapsed) {
      final timezoneId = _requiredString(
        value['timezone_id'],
        'elapsed_cases.timezone_id',
      );
      _iana(timezoneId, 'elapsed_cases.timezone_id');
      final rolloverMinute = _requiredInt(
        value['rollover_minute'],
        'rollover_minute',
      );
      _minute(rolloverMinute, 'rollover_minute');
      BusinessDate.parse(
        _requiredString(value['business_date'], 'business_date'),
      );
      _utc(value['start_at_utc'], 'start_at_utc');
      _requiredInt(value['elapsed_minutes'], 'elapsed_minutes');
      _utc(value['expected_at_utc'], 'expected_at_utc');
      _requiredBool(
        value['expected_same_business_date'],
        'expected_same_business_date',
      );
    }

    final weeks = _cases(root['week_cases'], 'week_cases', const {
      'id',
      'business_date',
      'expected_week_start',
      'next_business_date',
      'expected_next_week_start',
    });
    for (final value in weeks) {
      for (final field in const [
        'business_date',
        'expected_week_start',
        'next_business_date',
        'expected_next_week_start',
      ]) {
        BusinessDate.parse(_requiredString(value[field], field));
      }
    }

    final stable = _cases(root['stable_id_cases'], 'stable_id_cases', const {
      'id',
      'owner_type',
      'owner_id',
      'source_time_id',
      'business_date',
      'kind',
      'sequence',
      'expected_stable_id',
    });
    for (final value in stable) {
      final ownerType = _requiredString(value['owner_type'], 'owner_type');
      final kind = _requiredString(value['kind'], 'kind');
      if (ownerType != 'habit' ||
          !const {'primary', 'follow_up'}.contains(kind)) {
        throw const FormatException('Unknown stable ID enum.');
      }
      _requiredString(value['owner_id'], 'owner_id');
      _requiredString(value['source_time_id'], 'source_time_id');
      BusinessDate.parse(
        _requiredString(value['business_date'], 'business_date'),
      );
      _requiredInt(value['sequence'], 'sequence');
      _requiredString(value['expected_stable_id'], 'expected_stable_id');
    }

    final payloads = _cases(root['payload_cases'], 'payload_cases', null);
    for (final value in payloads) {
      final valid = _requiredBool(value['valid'], 'payload_cases.valid');
      _exactFields(
        value,
        valid
            ? const {'id', 'valid', 'expected_revision', 'payload'}
            : const {'id', 'valid', 'reason', 'expected_revision', 'payload'},
        'payload_cases',
      );
      _requiredInt(
        value['expected_revision'],
        'payload_cases.expected_revision',
      );
      if (!valid) {
        _requiredString(value['reason'], 'payload_cases.reason');
      }
      _object(value['payload'], 'payload');
    }

    final allCaseIds = <String>{};
    for (final value in [
      ...wall,
      ...elapsed,
      ...weeks,
      ...stable,
      ...payloads,
    ]) {
      final id = _requiredString(value['id'], 'case.id');
      if (!allCaseIds.add(id)) {
        throw const FormatException(
          'Fixture case IDs must be globally unique.',
        );
      }
    }

    return ReminderContractFixture(
      wallClockCases: wall,
      elapsedCases: elapsed,
      weekCases: weeks,
      stableIdCases: stable,
      payloadCases: payloads,
    );
  }

  void validatePayload(
    Map<String, Object?> payload, {
    required int expectedRevision,
  }) {
    const fields = {
      'id',
      'habit_id',
      'habit_name',
      'kind',
      'business_date',
      'payload_version',
      'schedule_revision',
    };
    _exactFields(payload, fields, 'payload');
    for (final field in const ['id', 'habit_id']) {
      _requiredString(payload[field], 'payload.$field');
    }
    final name = payload['habit_name'];
    if (name != null && (name is! String || name.runes.length > 60)) {
      throw const FormatException('Habit name exceeds 60 Unicode code points.');
    }
    final kind = _requiredString(payload['kind'], 'payload.kind');
    if (!const {'primary', 'follow_up'}.contains(kind)) {
      throw const FormatException('Unknown reminder kind.');
    }
    BusinessDate.parse(
      _requiredString(payload['business_date'], 'payload.business_date'),
    );
    final payloadVersion = _requiredInt(
      payload['payload_version'],
      'payload.payload_version',
    );
    if (payloadVersion != 1) {
      throw const FormatException('Unsupported payload version.');
    }
    final revision = _requiredInt(
      payload['schedule_revision'],
      'payload.schedule_revision',
    );
    if (revision < 1 || revision != expectedRevision) {
      throw const FormatException('Schedule revision mismatch.');
    }
    final encoded = utf8.encode(jsonEncode(payload));
    if (encoded.length > 1024) {
      throw const FormatException('Payload exceeds 1 KiB.');
    }
  }

  List<Map<String, Object?>> _cases(
    Object? value,
    String name,
    Set<String>? fields,
  ) {
    if (value is! List<Object?>) {
      throw FormatException('$name must be an array.');
    }
    final result = <Map<String, Object?>>[];
    final ids = <String>{};
    for (final item in value) {
      final object = _object(item, name);
      if (fields != null) {
        _exactFields(object, fields, name);
      }
      final id = _requiredString(object['id'], '$name.id');
      if (!ids.add(id)) {
        throw FormatException('$name contains a blank or duplicate ID.');
      }
      result.add(Map<String, Object?>.unmodifiable(object));
    }
    return List<Map<String, Object?>>.unmodifiable(result);
  }

  Map<String, Object?> _object(Object? value, String name) {
    if (value is! Map<String, Object?>) {
      throw FormatException('$name must be an object.');
    }
    return value;
  }

  void _exactFields(
    Map<String, Object?> value,
    Set<String> fields,
    String name,
  ) {
    if (value.keys.toSet().length != fields.length ||
        !value.keys.toSet().containsAll(fields)) {
      throw FormatException('$name contains unknown or missing fields.');
    }
  }

  void _iana(String value, String name) {
    try {
      timezone.getLocation(_timezoneDatabaseId(value));
    } on timezone.LocationNotFoundException {
      throw FormatException('$name must be a known IANA timezone ID.');
    }
  }

  void _minute(int value, String name) {
    if (value < 0 || value > 1439) {
      throw FormatException('$name must be between 0 and 1439.');
    }
  }

  String _requiredString(Object? value, String name) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$name must be a non-empty string.');
    }
    return value;
  }

  int _requiredInt(Object? value, String name) {
    if (value is! int) {
      throw FormatException('$name must be an integer.');
    }
    return value;
  }

  bool _requiredBool(Object? value, String name) {
    if (value is! bool) {
      throw FormatException('$name must be a boolean.');
    }
    return value;
  }

  DateTime _utc(Object? value, String name) {
    if (value is! String) {
      throw FormatException('$name must be a UTC timestamp.');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null || !parsed.isUtc || parsed.toIso8601String() != value) {
      throw FormatException('$name must be canonical UTC.');
    }
    return parsed;
  }

  String _timezoneDatabaseId(String timezoneId) =>
      timezoneId == 'UTC' ? 'Etc/UTC' : timezoneId;
}
