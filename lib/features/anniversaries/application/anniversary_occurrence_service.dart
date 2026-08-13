import '../domain/anniversary.dart';
import '../domain/anniversary_occurrence.dart';

final class AnniversaryOccurrenceService {
  const AnniversaryOccurrenceService({required this.lunarCalendar});

  final LunarCalendarPort lunarCalendar;

  AnniversaryOccurrenceProjection project({
    required AnniversaryDateSpec spec,
    required LocalDate today,
  }) {
    final candidates = spec.recurrence == AnniversaryRecurrence.once
        ? [_resolve(spec, spec.year!)]
        : _yearlyCandidates(spec, today);
    candidates.sort((left, right) => left.localDate.compareTo(right.localDate));

    AnniversaryOccurrence? previous;
    AnniversaryOccurrence? next;
    for (final candidate in candidates) {
      final comparison = candidate.localDate.compareTo(today);
      if (comparison <= 0) previous = candidate;
      if (comparison >= 0 && next == null) next = candidate;
    }

    int? accumulatedDays;
    if (spec.year != null) {
      final original = _resolve(spec, spec.year!);
      if (original.localDate.compareTo(today) <= 0) {
        accumulatedDays = original.localDate.daysUntil(today);
      }
    }
    return AnniversaryOccurrenceProjection(
      previous: previous,
      next: next,
      daysSincePrevious: previous?.localDate.daysUntil(today),
      daysUntilNext: next == null ? null : today.daysUntil(next.localDate),
      accumulatedDays: accumulatedDays,
      supportWindowExhausted:
          spec.calendarType == AnniversaryCalendarType.lunar &&
          spec.recurrence == AnniversaryRecurrence.yearly &&
          next == null &&
          (today.year > 2100 ||
              candidates.any((candidate) => candidate.lunarYear == 2100)),
    );
  }

  List<AnniversaryOccurrence> _yearlyCandidates(
    AnniversaryDateSpec spec,
    LocalDate today,
  ) {
    final naturalFirstYear = today.year - 1;
    final naturalLastYear = spec.calendarType == AnniversaryCalendarType.lunar
        ? today.year + 2
        : today.year + 1;
    final startYear = spec.year;
    final firstYear = startYear == null || startYear < naturalFirstYear
        ? naturalFirstYear
        : startYear;
    final lastYear = startYear == null || startYear < naturalLastYear
        ? naturalLastYear
        : startYear;
    final byDate = <LocalDate, AnniversaryOccurrence>{};
    for (var year = firstYear; year <= lastYear; year += 1) {
      if (spec.calendarType == AnniversaryCalendarType.lunar &&
          (year < 1900 || year > 2100)) {
        continue;
      }
      if (spec.calendarType == AnniversaryCalendarType.gregorian &&
          (year < 1 || year > 9999)) {
        continue;
      }
      final occurrence = _resolve(spec, year);
      byDate[occurrence.localDate] = occurrence;
    }
    return byDate.values.toList(growable: false);
  }

  AnniversaryOccurrence _resolve(AnniversaryDateSpec spec, int year) {
    return switch (spec.calendarType) {
      AnniversaryCalendarType.gregorian => _resolveGregorian(spec, year),
      AnniversaryCalendarType.lunar => _resolveLunar(spec, year),
    };
  }

  AnniversaryOccurrence _resolveGregorian(AnniversaryDateSpec spec, int year) {
    final lastDay = DateTime.utc(year, spec.month + 1, 0).day;
    final resolvedDay = spec.day.clamp(1, lastDay);
    return AnniversaryOccurrence(
      localDate: LocalDate(year, spec.month, resolvedDay),
      lunarYear: null,
      adjustment: resolvedDay == spec.day
          ? AnniversaryAdjustment.none
          : AnniversaryAdjustment.gregorianMonthEnd,
    );
  }

  AnniversaryOccurrence _resolveLunar(AnniversaryDateSpec spec, int lunarYear) {
    var leapMonth = spec.leapMonth;
    var usedRegularFallback = false;
    int monthLength;
    try {
      monthLength = lunarCalendar.monthLength(
        lunarYear,
        spec.month,
        leapMonth: leapMonth,
      );
    } on UnsupportedLunarDateException {
      if (!leapMonth) rethrow;
      leapMonth = false;
      usedRegularFallback = true;
      monthLength = lunarCalendar.monthLength(
        lunarYear,
        spec.month,
        leapMonth: false,
      );
    }
    final resolvedDay = spec.day.clamp(1, monthLength);
    final usedMonthEnd = resolvedDay != spec.day;
    final localDate = lunarCalendar.resolveLunarDate(
      lunarYear: lunarYear,
      month: spec.month,
      day: resolvedDay,
      leapMonth: leapMonth,
    );
    return AnniversaryOccurrence(
      localDate: localDate,
      lunarYear: lunarYear,
      adjustment: switch ((usedRegularFallback, usedMonthEnd)) {
        (true, true) => AnniversaryAdjustment.regularMonthFallbackAndMonthEnd,
        (true, false) => AnniversaryAdjustment.regularMonthFallback,
        (false, true) => AnniversaryAdjustment.lunarMonthEnd,
        (false, false) => AnniversaryAdjustment.none,
      },
    );
  }
}
