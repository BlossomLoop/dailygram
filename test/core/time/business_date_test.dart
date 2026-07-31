import 'package:dailygram/core/time/business_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BusinessDate', () {
    test('parses and serializes a strict YYYY-MM-DD value', () {
      final date = BusinessDate.parse('2026-07-31');

      expect(date.year, 2026);
      expect(date.month, 7);
      expect(date.day, 31);
      expect(date.toString(), '2026-07-31');
    });

    test('accepts a leap day in a leap year', () {
      expect(BusinessDate.parse('2024-02-29').toString(), '2024-02-29');
    });

    test('rejects malformed values and impossible calendar dates', () {
      for (final value in [
        '2026-7-31',
        '26-07-31',
        '2026/07/31',
        ' 2026-07-31',
        '2026-07-31 ',
        '2023-02-29',
        '2026-04-31',
        '0000-01-01',
      ]) {
        expect(
          () => BusinessDate.parse(value),
          throwsA(isA<FormatException>()),
          reason: value,
        );
      }
    });

    test('compares dates in calendar order', () {
      final earlier = BusinessDate.parse('2026-07-31');
      final later = BusinessDate.parse('2026-08-01');

      expect(earlier.compareTo(later), lessThan(0));
      expect(later.compareTo(earlier), greaterThan(0));
      expect(earlier < later, isTrue);
      expect(later > earlier, isTrue);
    });

    test('has value equality and a matching hash code', () {
      final first = BusinessDate.parse('2026-07-31');
      final second = BusinessDate(2026, 7, 31);

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect({first, second}, hasLength(1));
    });

    test('adds days across month, year, and leap-day boundaries', () {
      expect(
        BusinessDate.parse('2024-02-28').addDays(1),
        BusinessDate.parse('2024-02-29'),
      );
      expect(
        BusinessDate.parse('2024-02-29').addDays(1),
        BusinessDate.parse('2024-03-01'),
      );
      expect(
        BusinessDate.parse('2026-01-01').addDays(-1),
        BusinessDate.parse('2025-12-31'),
      );
    });
  });
}
