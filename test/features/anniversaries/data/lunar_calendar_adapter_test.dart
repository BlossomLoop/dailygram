import 'dart:convert';
import 'dart:io';

import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../fixtures/anniversaries/anniversary_cases_loader.dart';

void main() {
  late String fixtureSource;

  setUpAll(() {
    fixtureSource = File(
      'test/fixtures/anniversaries/anniversary_cases_v1.json',
    ).readAsStringSync();
  });

  test('fixture loader keeps the anniversary calendar contract closed', () {
    final document = AnniversaryCasesLoader.load(fixtureSource);

    expect(document.schemaVersion, 1);
    expect(
      document.cases.map((value) => value.id).toSet(),
      containsAll({
        'regular-fourth-month-2020',
        'leap-fourth-month-2020',
        'new-year-2024',
        'twelfth-month-crosses-solar-year',
        'lower-bound-new-year-1900',
        'upper-bound-new-year-2100',
      }),
    );
    expect(document.unsupportedCases, hasLength(3));
    expect(document.occurrenceCases, hasLength(6));

    final extraRoot = jsonDecode(fixtureSource) as Map<String, Object?>;
    extraRoot['unknown'] = true;
    expect(
      () => AnniversaryCasesLoader.load(jsonEncode(extraRoot)),
      throwsFormatException,
    );

    final extraLunar = jsonDecode(fixtureSource) as Map<String, Object?>;
    final firstCase =
        (extraLunar['cases']! as List<Object?>).first as Map<String, Object?>;
    (firstCase['lunar']! as Map<String, Object?>)['unknown'] = true;
    expect(
      () => AnniversaryCasesLoader.load(jsonEncode(extraLunar)),
      throwsFormatException,
    );
  });

  test('adapter matches fixed regular and leap lunar fixtures', () {
    const adapter = LunarCalendarAdapter();
    final document = AnniversaryCasesLoader.load(fixtureSource);

    for (final fixture in document.cases) {
      expect(
        adapter
            .resolveLunarDate(
              lunarYear: fixture.lunarYear,
              month: fixture.lunarMonth,
              day: fixture.lunarDay,
              leapMonth: fixture.leapMonth,
            )
            .toIso8601String(),
        fixture.expectedSolar,
        reason: fixture.id,
      );
      expect(
        adapter.monthLength(
          fixture.lunarYear,
          fixture.lunarMonth,
          leapMonth: fixture.leapMonth,
        ),
        fixture.expectedMonthLength,
        reason: fixture.id,
      );
    }
  });

  test('adapter rejects unsupported years and absent leap months', () {
    const adapter = LunarCalendarAdapter();
    final document = AnniversaryCasesLoader.load(fixtureSource);

    for (final fixture in document.unsupportedCases) {
      expect(
        () => adapter.resolveLunarDate(
          lunarYear: fixture.lunarYear,
          month: fixture.lunarMonth,
          day: fixture.lunarDay,
          leapMonth: fixture.leapMonth,
        ),
        throwsA(isA<UnsupportedLunarDateException>()),
        reason: fixture.id,
      );
    }
  });

  test('occurrence service matches the shared boundary fixture', () {
    const service = AnniversaryOccurrenceService(
      lunarCalendar: LunarCalendarAdapter(),
    );
    final document = AnniversaryCasesLoader.load(fixtureSource);

    for (final fixture in document.occurrenceCases) {
      final spec = fixture.calendarType == 'gregorian'
          ? AnniversaryDateSpec.gregorian(
              year: fixture.year,
              month: fixture.month,
              day: fixture.day,
              recurrence: AnniversaryRecurrence.values.byName(
                fixture.recurrence,
              ),
            )
          : AnniversaryDateSpec.lunar(
              year: fixture.year,
              month: fixture.month,
              day: fixture.day,
              leapMonth: fixture.leapMonth,
              recurrence: AnniversaryRecurrence.values.byName(
                fixture.recurrence,
              ),
            );
      final result = service.project(
        spec: spec,
        today: _localDate(fixture.today),
      );
      expect(
        result.previous?.localDate.toIso8601String(),
        fixture.expectedPrevious,
        reason: fixture.id,
      );
      expect(
        result.next?.localDate.toIso8601String(),
        fixture.expectedNext,
        reason: fixture.id,
      );
      expect(
        result.supportWindowExhausted,
        fixture.supportWindowExhausted,
        reason: fixture.id,
      );
    }
  });

  test('LocalDate validates and formats exact calendar dates', () {
    expect(LocalDate(2024, 2, 29).toIso8601String(), '2024-02-29');
    expect(() => LocalDate(2023, 2, 29), throwsArgumentError);
  });
}

LocalDate _localDate(String value) {
  final parts = value.split('-').map(int.parse).toList(growable: false);
  return LocalDate(parts[0], parts[1], parts[2]);
}
