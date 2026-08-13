import 'dart:convert';

final class AnniversaryFixtureDocument {
  const AnniversaryFixtureDocument({
    required this.schemaVersion,
    required this.cases,
  });

  final int schemaVersion;
  final List<AnniversaryFixtureCase> cases;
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

abstract final class AnniversaryCasesLoader {
  static AnniversaryFixtureDocument load(String source) {
    final decoded = jsonDecode(source);
    final root = _object(decoded, 'root');
    _exactKeys(root, const {'schema_version', 'cases'}, 'root');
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
    return AnniversaryFixtureDocument(
      schemaVersion: schemaVersion,
      cases: List.unmodifiable(cases),
    );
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
