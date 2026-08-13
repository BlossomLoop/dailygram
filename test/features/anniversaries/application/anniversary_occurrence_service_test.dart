import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Gregorian occurrences', () {
    const service = AnniversaryOccurrenceService(
      lunarCalendar: LunarCalendarAdapter(),
    );

    test('clamps February 29 and selects previous and next dates', () {
      final result = service.project(
        spec: AnniversaryDateSpec.gregorian(
          year: 2000,
          month: 2,
          day: 29,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2023, 3, 1),
      );

      expect(result.previous!.localDate, LocalDate(2023, 2, 28));
      expect(
        result.previous!.adjustment,
        AnniversaryAdjustment.gregorianMonthEnd,
      );
      expect(result.next!.localDate, LocalDate(2024, 2, 29));
      expect(result.daysSincePrevious, 1);
      expect(result.daysUntilNext, 365);
      expect(result.accumulatedDays, 8401);
    });

    test('today is both previous and next', () {
      final today = LocalDate(2024, 8, 8);
      final result = service.project(
        spec: AnniversaryDateSpec.gregorian(
          month: 8,
          day: 8,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: today,
      );

      expect(result.previous!.localDate, today);
      expect(result.next!.localDate, today);
      expect(result.daysSincePrevious, 0);
      expect(result.daysUntilNext, 0);
      expect(result.accumulatedDays, isNull);
    });

    test('yearly occurrences never precede a persisted start year', () {
      final result = service.project(
        spec: AnniversaryDateSpec.gregorian(
          year: 2030,
          month: 8,
          day: 15,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2026, 8, 13),
      );

      expect(result.previous, isNull);
      expect(result.next!.localDate, LocalDate(2030, 8, 15));
      expect(result.daysUntilNext, 1463);
    });

    test('once emits only its saved occurrence', () {
      final future = service.project(
        spec: AnniversaryDateSpec.gregorian(
          year: 2025,
          month: 1,
          day: 1,
          recurrence: AnniversaryRecurrence.once,
        ),
        today: LocalDate(2024, 12, 31),
      );
      expect(future.previous, isNull);
      expect(future.next!.localDate, LocalDate(2025, 1, 1));
      expect(future.daysUntilNext, 1);

      final past = service.project(
        spec: AnniversaryDateSpec.gregorian(
          year: 2020,
          month: 1,
          day: 1,
          recurrence: AnniversaryRecurrence.once,
        ),
        today: LocalDate(2020, 1, 2),
      );
      expect(past.previous!.localDate, LocalDate(2020, 1, 1));
      expect(past.next, isNull);
      expect(past.accumulatedDays, 1);
    });
  });

  group('Lunar occurrences', () {
    test('falls back from an absent leap month', () {
      final calendar = _ScriptedLunarCalendar(absentLeapYears: const {2021});
      final service = AnniversaryOccurrenceService(lunarCalendar: calendar);
      final result = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 2020,
          month: 4,
          day: 1,
          leapMonth: true,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2021, 3, 1),
      );

      expect(result.next!.localDate, LocalDate(2021, 4, 1));
      expect(
        result.next!.adjustment,
        AnniversaryAdjustment.regularMonthFallback,
      );
    });

    test('clamps a missing lunar month-end day', () {
      final calendar = _ScriptedLunarCalendar(
        monthLengths: const {(2021, 4, false): 29},
      );
      final service = AnniversaryOccurrenceService(lunarCalendar: calendar);
      final result = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 2020,
          month: 4,
          day: 30,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2021, 3, 1),
      );

      expect(result.next!.localDate, LocalDate(2021, 4, 29));
      expect(result.next!.adjustment, AnniversaryAdjustment.lunarMonthEnd);
    });

    test('keeps the supported 1900 and 2100 boundaries finite', () {
      const service = AnniversaryOccurrenceService(
        lunarCalendar: LunarCalendarAdapter(),
      );
      final lower = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 1900,
          month: 1,
          day: 1,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.once,
        ),
        today: LocalDate(1900, 1, 1),
      );
      final upper = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 2100,
          month: 1,
          day: 1,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.once,
        ),
        today: LocalDate(2100, 12, 31),
      );

      expect(lower.next, isNotNull);
      expect(upper.previous, isNotNull);
      expect(upper.next, isNull);
    });

    test('lunar yearly occurrences never precede a persisted start year', () {
      final service = AnniversaryOccurrenceService(
        lunarCalendar: _ScriptedLunarCalendar(),
      );
      final result = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 2030,
          month: 4,
          day: 1,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2026, 8, 13),
      );

      expect(result.previous, isNull);
      expect(result.next!.localDate, LocalDate(2030, 4, 1));
    });

    test('marks an exhausted yearly lunar support window', () {
      final service = AnniversaryOccurrenceService(
        lunarCalendar: _ScriptedLunarCalendar(),
      );
      final result = service.project(
        spec: AnniversaryDateSpec.lunar(
          year: 2000,
          month: 1,
          day: 1,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        today: LocalDate(2100, 12, 31),
      );

      expect(result.next, isNull);
      expect(result.supportWindowExhausted, isTrue);
    });
  });
}

final class _ScriptedLunarCalendar implements LunarCalendarPort {
  _ScriptedLunarCalendar({
    this.absentLeapYears = const {},
    this.monthLengths = const {},
  });

  final Set<int> absentLeapYears;
  final Map<(int, int, bool), int> monthLengths;

  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) {
    if (leapMonth && absentLeapYears.contains(lunarYear)) {
      throw const UnsupportedLunarDateException();
    }
    return monthLengths[(lunarYear, month, leapMonth)] ?? 30;
  }

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) {
    if (leapMonth && absentLeapYears.contains(lunarYear)) {
      throw const UnsupportedLunarDateException();
    }
    return LocalDate(lunarYear, month, day);
  }
}
