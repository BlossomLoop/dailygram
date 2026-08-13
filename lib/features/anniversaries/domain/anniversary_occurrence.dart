/// A validated, timezone-free calendar date used by anniversary rules.
final class LocalDate implements Comparable<LocalDate> {
  factory LocalDate(int year, int month, int day) {
    if (!_isValid(year, month, day)) {
      throw ArgumentError.value(
        '$year-$month-$day',
        'date',
        'Must be a valid calendar date between 0001-01-01 and 9999-12-31.',
      );
    }
    return LocalDate._(year, month, day);
  }

  const LocalDate._(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  LocalDate addDays(int days) {
    final result = DateTime.utc(year, month, day).add(Duration(days: days));
    return LocalDate(result.year, result.month, result.day);
  }

  int daysUntil(LocalDate other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;

  String toIso8601String() => toString();

  @override
  int compareTo(LocalDate other) {
    final yearComparison = year.compareTo(other.year);
    if (yearComparison != 0) return yearComparison;
    final monthComparison = month.compareTo(other.month);
    if (monthComparison != 0) return monthComparison;
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  static bool _isValid(int year, int month, int day) {
    if (year < 1 || year > 9999 || month < 1 || month > 12 || day < 1) {
      return false;
    }
    final candidate = DateTime.utc(year, month, day);
    return candidate.year == year &&
        candidate.month == month &&
        candidate.day == day;
  }
}

/// Closed calendar port consumed by the recurrence service.
abstract interface class LunarCalendarPort {
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  });

  int monthLength(int lunarYear, int month, {required bool leapMonth});
}

final class UnsupportedLunarDateException implements Exception {
  const UnsupportedLunarDateException();

  @override
  String toString() => 'Unsupported lunar calendar date.';
}

enum AnniversaryAdjustment {
  none,
  gregorianMonthEnd,
  regularMonthFallback,
  lunarMonthEnd,
  regularMonthFallbackAndMonthEnd,
}

final class AnniversaryOccurrence {
  const AnniversaryOccurrence({
    required this.localDate,
    required this.lunarYear,
    required this.adjustment,
  });

  final LocalDate localDate;
  final int? lunarYear;
  final AnniversaryAdjustment adjustment;
}

final class AnniversaryOccurrenceProjection {
  const AnniversaryOccurrenceProjection({
    required this.previous,
    required this.next,
    required this.daysSincePrevious,
    required this.daysUntilNext,
    required this.accumulatedDays,
    required this.supportWindowExhausted,
  });

  final AnniversaryOccurrence? previous;
  final AnniversaryOccurrence? next;
  final int? daysSincePrevious;
  final int? daysUntilNext;
  final int? accumulatedDays;
  final bool supportWindowExhausted;
}
