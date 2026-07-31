/// An immutable calendar date used as the application's business-day key.
final class BusinessDate implements Comparable<BusinessDate> {
  factory BusinessDate(int year, int month, int day) {
    if (!_isValid(year, month, day)) {
      throw ArgumentError.value(
        '$year-$month-$day',
        'date',
        'Must be a valid calendar date between 0001-01-01 and 9999-12-31.',
      );
    }
    return BusinessDate._(year, month, day);
  }

  const BusinessDate._(this.year, this.month, this.day);

  factory BusinessDate.parse(String value) {
    final match = _datePattern.firstMatch(value);
    if (match == null) {
      throw FormatException('Business date must use strict YYYY-MM-DD format.');
    }

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (!_isValid(year, month, day)) {
      throw FormatException('Business date is not a valid calendar date.');
    }
    return BusinessDate._(year, month, day);
  }

  static final RegExp _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final int year;
  final int month;
  final int day;

  int get weekday => DateTime.utc(year, month, day).weekday;

  BusinessDate addDays(int days) {
    final result = DateTime.utc(year, month, day).add(Duration(days: days));
    return BusinessDate(result.year, result.month, result.day);
  }

  bool operator <(BusinessDate other) => compareTo(other) < 0;

  bool operator <=(BusinessDate other) => compareTo(other) <= 0;

  bool operator >(BusinessDate other) => compareTo(other) > 0;

  bool operator >=(BusinessDate other) => compareTo(other) >= 0;

  @override
  int compareTo(BusinessDate other) {
    final yearComparison = year.compareTo(other.year);
    if (yearComparison != 0) {
      return yearComparison;
    }
    final monthComparison = month.compareTo(other.month);
    if (monthComparison != 0) {
      return monthComparison;
    }
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BusinessDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() {
    final paddedYear = year.toString().padLeft(4, '0');
    final paddedMonth = month.toString().padLeft(2, '0');
    final paddedDay = day.toString().padLeft(2, '0');
    return '$paddedYear-$paddedMonth-$paddedDay';
  }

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
