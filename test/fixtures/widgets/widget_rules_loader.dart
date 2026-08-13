import 'dart:convert';

final class WidgetRulesFixture {
  const WidgetRulesFixture({
    required this.version,
    required this.businessDateCases,
    required this.projectionCases,
  });

  final int version;
  final List<Map<String, Object?>> businessDateCases;
  final List<Map<String, Object?>> projectionCases;
}

abstract final class WidgetRulesLoader {
  static WidgetRulesFixture load(String source) {
    _DuplicateKeyScanner(source).scan();
    final decoded = jsonDecode(source);
    final root = _object(decoded, 'root');
    _exactKeys(root, {
      'schema_version',
      'business_date_cases',
      'projection_cases',
    }, 'root');
    final version = _int64(root['schema_version'], 'schema_version');
    if (version != 1) throw const FormatException('Unsupported version.');

    final businessDateCases = _objects(
      root['business_date_cases'],
      'business_date_cases',
    );
    final businessIds = <String>{};
    for (final value in businessDateCases) {
      _exactKeys(value, {
        'id',
        'timezone_id',
        'now_utc_millis',
        'rollover_minute',
        'boundary',
        'expected_business_date',
      }, 'business_date_case');
      _uniqueId(value, businessIds, 'business_date_case');
      _string(value['timezone_id'], 'timezone_id');
      _int64(value['now_utc_millis'], 'now_utc_millis');
      final rollover = _int64(value['rollover_minute'], 'rollover_minute');
      if (rollover < 0 || rollover > 1439) {
        throw const FormatException('Invalid rollover_minute.');
      }
      _enumValue(value['boundary'], const {
        'before_rollover',
        'at_rollover',
        'dst_gap_before',
        'dst_gap_after',
        'dst_overlap_first',
        'dst_overlap_second',
      }, 'boundary');
      _date(value['expected_business_date'], 'expected_business_date');
    }

    final projectionCases = _objects(
      root['projection_cases'],
      'projection_cases',
    );
    final projectionIds = <String>{};
    for (final value in projectionCases) {
      _validateProjectionCase(value, projectionIds);
    }
    return WidgetRulesFixture(
      version: version,
      businessDateCases: businessDateCases,
      projectionCases: projectionCases,
    );
  }

  static void _validateProjectionCase(
    Map<String, Object?> value,
    Set<String> ids,
  ) {
    _exactKeys(value, {
      'id',
      'size_class',
      'kind',
      'business_date',
      'week_start',
      'week_end',
      'capacity',
      'habits',
      'schedule_versions',
      'pauses',
      'records',
      'expected',
    }, 'projection_case');
    _uniqueId(value, ids, 'projection_case');
    final sizeClass = value['size_class'];
    _enumValue(sizeClass, const {'small', 'medium', 'large'}, 'size_class');
    _enumValue(value['kind'], const {'today', 'habit'}, 'kind');
    _date(value['business_date'], 'business_date');
    _date(value['week_start'], 'week_start');
    _date(value['week_end'], 'week_end');
    const capacities = <Object?, int>{'small': 0, 'medium': 3, 'large': 50};
    if (_int64(value['capacity'], 'capacity') != capacities[sizeClass]) {
      throw const FormatException('Invalid capacity.');
    }

    final habitIds = <String>{};
    for (final habit in _objects(value['habits'], 'habits')) {
      _exactKeys(habit, {
        'id',
        'name',
        'record_type',
        'target_value_milli',
        'widget_step_milli',
        'sort_order',
      }, 'habit');
      _uniqueId(habit, habitIds, 'habit');
      _string(habit['name'], 'name');
      _enumValue(habit['record_type'], const {
        'boolean',
        'count',
        'duration',
        'number',
      }, 'record_type');
      _int64(habit['target_value_milli'], 'target_value_milli');
      _int64(habit['widget_step_milli'], 'widget_step_milli');
      _int64(habit['sort_order'], 'sort_order');
    }

    final scheduleIds = <String>{};
    for (final schedule in _objects(
      value['schedule_versions'],
      'schedule_versions',
    )) {
      _exactKeys(schedule, {
        'id',
        'habit_id',
        'kind',
        'weekdays_mask',
        'weekly_target_days',
        'daily_target_value_milli',
        'effective_from',
        'effective_until',
      }, 'schedule');
      _uniqueId(schedule, scheduleIds, 'schedule');
      _string(schedule['habit_id'], 'habit_id');
      _enumValue(schedule['kind'], const {
        'weekdays',
        'weekly_quota',
      }, 'schedule.kind');
      _int64(schedule['weekdays_mask'], 'weekdays_mask');
      _int64(schedule['weekly_target_days'], 'weekly_target_days');
      _int64(schedule['daily_target_value_milli'], 'daily_target_value_milli');
      _date(schedule['effective_from'], 'effective_from');
      if (schedule['effective_until'] != null) {
        _date(schedule['effective_until'], 'effective_until');
      }
    }

    final pauseIds = <String>{};
    for (final pause in _objects(value['pauses'], 'pauses')) {
      _exactKeys(pause, {'id', 'habit_id', 'starts_on', 'ends_on'}, 'pause');
      _uniqueId(pause, pauseIds, 'pause');
      _string(pause['habit_id'], 'habit_id');
      _date(pause['starts_on'], 'starts_on');
      if (pause['ends_on'] != null) _date(pause['ends_on'], 'ends_on');
    }

    for (final record in _objects(value['records'], 'records')) {
      _exactKeys(record, {
        'habit_id',
        'business_date',
        'value_milli',
        'is_complete',
      }, 'record');
      _string(record['habit_id'], 'habit_id');
      _date(record['business_date'], 'business_date');
      _int64(record['value_milli'], 'value_milli');
      final complete = _int64(record['is_complete'], 'is_complete');
      if (complete != 0 && complete != 1) {
        throw const FormatException('Invalid is_complete.');
      }
    }

    final expected = _object(value['expected'], 'expected');
    _exactKeys(expected, {
      'visible_habit_ids',
      'overflow_count',
      'completed_habit_ids',
      'paused_habit_ids',
      'today_order',
      'weekly_completed_days',
    }, 'expected');
    for (final key in const {
      'visible_habit_ids',
      'completed_habit_ids',
      'paused_habit_ids',
      'today_order',
    }) {
      _strings(expected[key], 'expected.$key');
    }
    _int64(expected['overflow_count'], 'overflow_count');
    _int64(expected['weekly_completed_days'], 'weekly_completed_days');
  }

  static Map<String, Object?> _object(Object? value, String context) {
    if (value is! Map<String, Object?>) {
      throw FormatException('$context must be an object.');
    }
    return value;
  }

  static List<Map<String, Object?>> _objects(Object? value, String context) {
    if (value is! List<Object?>) {
      throw FormatException('$context must be a list.');
    }
    return value.map((item) => _object(item, context)).toList(growable: false);
  }

  static List<String> _strings(Object? value, String context) {
    if (value is! List<Object?> || value.any((item) => item is! String)) {
      throw FormatException('$context must be a string list.');
    }
    return value.cast<String>();
  }

  static void _exactKeys(
    Map<String, Object?> value,
    Set<String> expected,
    String context,
  ) {
    if (value.length != expected.length ||
        !value.keys.toSet().containsAll(expected)) {
      throw FormatException('$context has unknown or missing fields.');
    }
  }

  static String _string(Object? value, String context) {
    if (value is! String || value.isEmpty) {
      throw FormatException('$context must be a non-empty string.');
    }
    return value;
  }

  static int _int64(Object? value, String context) {
    if (value is! int ||
        value < -9223372036854775808 ||
        value > 9223372036854775807) {
      throw FormatException('$context must be a signed Int64.');
    }
    return value;
  }

  static void _enumValue(Object? value, Set<String> allowed, String context) {
    if (value is! String || !allowed.contains(value)) {
      throw FormatException('$context has an unknown enum value.');
    }
  }

  static void _date(Object? value, String context) {
    final text = _string(value, context);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      throw FormatException('$context must use YYYY-MM-DD.');
    }
  }

  static void _uniqueId(
    Map<String, Object?> value,
    Set<String> seen,
    String context,
  ) {
    final id = _string(value['id'], '$context.id');
    if (!seen.add(id)) throw FormatException('Duplicate $context id: $id');
  }
}

final class _DuplicateKeyScanner {
  _DuplicateKeyScanner(this.source);

  final String source;
  var _index = 0;

  void scan() {
    _skipWhitespace();
    _scanValue();
    _skipWhitespace();
    if (_index != source.length) {
      throw FormatException('Unexpected JSON content at $_index.');
    }
  }

  void _scanValue() {
    _skipWhitespace();
    if (_index >= source.length) throw const FormatException('Unexpected end.');
    switch (source[_index]) {
      case '{':
        _scanObject();
      case '[':
        _scanArray();
      case '"':
        _scanString();
      default:
        _scanPrimitive();
    }
  }

  void _scanObject() {
    _index++;
    _skipWhitespace();
    if (_consume('}')) return;
    final keys = <String>{};
    while (true) {
      _skipWhitespace();
      if (_index >= source.length || source[_index] != '"') {
        throw FormatException('Expected object key at $_index.');
      }
      final key = _scanString();
      if (!keys.add(key)) throw FormatException('Duplicate JSON key: $key');
      _skipWhitespace();
      if (!_consume(':')) throw FormatException('Expected colon at $_index.');
      _scanValue();
      _skipWhitespace();
      if (_consume('}')) return;
      if (!_consume(',')) throw FormatException('Expected comma at $_index.');
    }
  }

  void _scanArray() {
    _index++;
    _skipWhitespace();
    if (_consume(']')) return;
    while (true) {
      _scanValue();
      _skipWhitespace();
      if (_consume(']')) return;
      if (!_consume(',')) throw FormatException('Expected comma at $_index.');
    }
  }

  String _scanString() {
    final start = _index++;
    var escaped = false;
    while (_index < source.length) {
      final character = source[_index++];
      if (escaped) {
        escaped = false;
      } else if (character == r'\') {
        escaped = true;
      } else if (character == '"') {
        return jsonDecode(source.substring(start, _index)) as String;
      }
    }
    throw const FormatException('Unterminated JSON string.');
  }

  void _scanPrimitive() {
    final start = _index;
    while (_index < source.length &&
        !const {
          ' ',
          '\n',
          '\r',
          '\t',
          ',',
          ']',
          '}',
        }.contains(source[_index])) {
      _index++;
    }
    if (_index == start) throw FormatException('Expected value at $_index.');
  }

  bool _consume(String character) {
    if (_index < source.length && source[_index] == character) {
      _index++;
      return true;
    }
    return false;
  }

  void _skipWhitespace() {
    while (_index < source.length &&
        const {' ', '\n', '\r', '\t'}.contains(source[_index])) {
      _index++;
    }
  }
}
