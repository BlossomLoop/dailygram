import 'package:lunar/lunar.dart';

import '../domain/anniversary_occurrence.dart';

/// Isolates the third-party lunar representation from DailyGram domain code.
final class LunarCalendarAdapter implements LunarCalendarPort {
  const LunarCalendarAdapter();

  static const int minimumYear = 1900;
  static const int maximumYear = 2100;

  bool isLeapMonthAvailable(int? lunarYear, int month) {
    if (lunarYear == null) return false;
    try {
      monthLength(lunarYear, month, leapMonth: true);
      return true;
    } on UnsupportedLunarDateException {
      return false;
    }
  }

  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) {
    final lunarMonth = _month(lunarYear, month, leapMonth: leapMonth);
    return lunarMonth.getDayCount();
  }

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) {
    final lunarMonth = _month(lunarYear, month, leapMonth: leapMonth);
    final clampedDay = day.clamp(1, lunarMonth.getDayCount());
    try {
      final solar = Lunar.fromYmd(
        lunarYear,
        lunarMonth.getMonth(),
        clampedDay,
      ).getSolar();
      return LocalDate(solar.getYear(), solar.getMonth(), solar.getDay());
    } on Object {
      throw const UnsupportedLunarDateException();
    }
  }

  LunarMonth _month(int lunarYear, int month, {required bool leapMonth}) {
    if (lunarYear < minimumYear ||
        lunarYear > maximumYear ||
        month < 1 ||
        month > 12) {
      throw const UnsupportedLunarDateException();
    }
    final signedMonth = leapMonth ? -month : month;
    try {
      final lunarMonth = LunarMonth.fromYm(lunarYear, signedMonth);
      if (lunarMonth == null) {
        throw const UnsupportedLunarDateException();
      }
      return lunarMonth;
    } on UnsupportedLunarDateException {
      rethrow;
    } on Object {
      throw const UnsupportedLunarDateException();
    }
  }
}
