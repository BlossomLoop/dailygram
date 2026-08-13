import 'dart:convert';

final class AnniversaryFixtureDocument {
  const AnniversaryFixtureDocument({
    required this.schemaVersion,
    required this.cases,
    required this.unsupportedCases,
    required this.occurrenceCases,
  });

  final int schemaVersion;
  final List<AnniversaryFixtureCase> cases;
  final List<UnsupportedAnniversaryFixtureCase> unsupportedCases;
  final List<AnniversaryOccurrenceFixtureCase> occurrenceCases;
}

final class AnniversaryFixtureCase {
  const AnniversaryFixtureCase({
    required this.id,
    required this.lunarYear,
    required this.lunarMonth,
    required this.lunarDay,
    required this.leapMonth,
    required this.expectedSolar,
    required this.expectedMonthLength,
  });

  final String id;
  final int lunarYear;
  final int lunarMonth;
  final int lunarDay;
  final bool leapMonth;
  final String expectedSolar;
  final int expectedMonthLength;
}

final class UnsupportedAnniversaryFixtureCase {
  const UnsupportedAnniversaryFixtureCase({
    required this.id,
    required this.lunarYear,
    required this.lunarMonth,
    required this.lunarDay,
    required this.leapMonth,
  });

  final String id;
  final int lunarYear;
  final int lunarMonth;
  final int lunarDay;
  final bool leapMonth;
}

final class AnniversaryOccurrenceFixtureCase {
  const AnniversaryOccurrenceFixtureCase({
    required this.id,
    required this.calendarType,
    required this.recurrence,
    required this.year,
    required this.month,
    required this.day,
    required this.leapMonth,
    required this.today,
    required this.expectedPrevious,
    required this.expectedNext,
    required this.supportWindowExhausted,
  });

  final String id;
  final String calendarType;
  final String recurrence;
  final int? year;
  final int month;
  final int day;
  final bool leapMonth;
  final String today;
  final String? expectedPrevious;
  final String? expectedNext;
  final bool supportWindowExhausted;
}

abstract final class AnniversaryCasesLoader {
  static AnniversaryFixtureDocument load(String source) {
    final decoded = jsonDecode(source);
    final root = _object(decoded, 'root');
    _exactKeys(root, const {
      'schema_version',
      'cases',
      'unsupported_cases',
      'occurrence_cases',
    }, 'root');
    final schemaVersion = _integer(root['schema_version'], 'schema_version');
    if (schemaVersion != 1) {
      throw const FormatException('Unsupported anniversary fixture version.');
    }
    final rawCases = root['cases'];
    if (rawCases is! List<Object?> || rawCases.isEmpty) {
      throw const FormatException('cases must be a non-empty list.');
    }
    final ids = <String>{};
    final cases = rawCases
        .map((value) {
          final item = _object(value, 'case');
          _exactKeys(item, const {
            'id',
            'lunar',
            'expected_solar',
            'expected_month_length',
          }, 'case');
          final id = _nonBlankString(item['id'], 'id');
          if (!ids.add(id)) throw const FormatException('Duplicate case id.');
          final lunar = _object(item['lunar'], 'lunar');
          _exactKeys(lunar, const {
            'year',
            'month',
            'day',
            'leap_month',
          }, 'lunar');
          final leapMonth = lunar['leap_month'];
          if (leapMonth is! bool) {
            throw const FormatException('leap_month must be a boolean.');
          }
          final expectedSolar = _nonBlankString(
            item['expected_solar'],
            'expected_solar',
          );
          if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(expectedSolar)) {
            throw const FormatException('expected_solar must be an ISO date.');
          }
          return AnniversaryFixtureCase(
            id: id,
            lunarYear: _integer(lunar['year'], 'year'),
            lunarMonth: _integer(lunar['month'], 'month'),
            lunarDay: _integer(lunar['day'], 'day'),
            leapMonth: leapMonth,
            expectedSolar: expectedSolar,
            expectedMonthLength: _integer(
              item['expected_month_length'],
              'expected_month_length',
            ),
          );
        })
        .toList(growable: false);
    final unsupportedCases =
        _list(root['unsupported_cases'], 'unsupported_cases')
            .map((value) {
              final item = _object(value, 'unsupported_case');
              _exactKeys(item, const {'id', 'lunar'}, 'unsupported_case');
              final id = _uniqueId(item['id'], ids);
              final lunar = _lunar(item['lunar']);
              return UnsupportedAnniversaryFixtureCase(
                id: id,
                lunarYear: lunar.year,
                lunarMonth: lunar.month,
                lunarDay: lunar.day,
                leapMonth: lunar.leapMonth,
              );
            })
            .toList(growable: false);
    final occurrenceCases = _list(root['occurrence_cases'], 'occurrence_cases')
        .map((value) {
          final item = _object(value, 'occurrence_case');
          _exactKeys(item, const {
            'id',
            'calendar_type',
            'recurrence',
            'year',
            'month',
            'day',
            'leap_month',
            'today',
            'expected_previous',
            'expected_next',
            'support_window_exhausted',
          }, 'occurrence_case');
          final calendarType = _closedString(
            item['calendar_type'],
            'calendar_type',
            const {'gregorian', 'lunar'},
          );
          final recurrence = _closedString(
            item['recurrence'],
            'recurrence',
            const {'once', 'yearly'},
          );
          final leapMonth = item['leap_month'];
          final exhausted = item['support_window_exhausted'];
          if (leapMonth is! bool || exhausted is! bool) {
            throw const FormatException('Boolean fixture field is invalid.');
          }
          return AnniversaryOccurrenceFixtureCase(
            id: _uniqueId(item['id'], ids),
            calendarType: calendarType,
            recurrence: recurrence,
            year: _nullableInteger(item['year'], 'year'),
            month: _integer(item['month'], 'month'),
            day: _integer(item['day'], 'day'),
            leapMonth: leapMonth,
            today: _date(item['today'], 'today')!,
            expectedPrevious: _date(
              item['expected_previous'],
              'expected_previous',
            ),
            expectedNext: _date(item['expected_next'], 'expected_next'),
            supportWindowExhausted: exhausted,
          );
        })
        .toList(growable: false);
    return AnniversaryFixtureDocument(
      schemaVersion: schemaVersion,
      cases: List.unmodifiable(cases),
      unsupportedCases: List.unmodifiable(unsupportedCases),
      occurrenceCases: List.unmodifiable(occurrenceCases),
    );
  }

  static List<Object?> _list(Object? value, String context) {
    if (value is! List<Object?> || value.isEmpty) {
      throw FormatException('$context must be a non-empty list.');
    }
    return value;
  }

  static ({int year, int month, int day, bool leapMonth}) _lunar(
    Object? value,
  ) {
    final lunar = _object(value, 'lunar');
    _exactKeys(lunar, const {'year', 'month', 'day', 'leap_month'}, 'lunar');
    final leapMonth = lunar['leap_month'];
    if (leapMonth is! bool) {
      throw const FormatException('leap_month must be a boolean.');
    }
    return (
      year: _integer(lunar['year'], 'year'),
      month: _integer(lunar['month'], 'month'),
      day: _integer(lunar['day'], 'day'),
      leapMonth: leapMonth,
    );
  }

  static String _uniqueId(Object? value, Set<String> ids) {
    final id = _nonBlankString(value, 'id');
    if (!ids.add(id)) throw const FormatException('Duplicate case id.');
    return id;
  }

  static int? _nullableInteger(Object? value, String context) {
    if (value == null) return null;
    return _integer(value, context);
  }

  static String _closedString(
    Object? value,
    String context,
    Set<String> allowed,
  ) {
    final result = _nonBlankString(value, context);
    if (!allowed.contains(result)) {
      throw FormatException('$context is not supported.');
    }
    return result;
  }

  static String? _date(Object? value, String context) {
    if (value == null) return null;
    final result = _nonBlankString(value, context);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(result)) {
      throw FormatException('$context must be an ISO date.');
    }
    return result;
  }

  static Map<String, Object?> _object(Object? value, String context) {
    if (value is! Map<String, Object?>) {
      throw FormatException('$context must be an object.');
    }
    return value;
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

  static int _integer(Object? value, String context) {
    if (value is! int) throw FormatException('$context must be an integer.');
    return value;
  }

  static String _nonBlankString(Object? value, String context) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$context must be a non-blank string.');
    }
    return value;
  }
}
