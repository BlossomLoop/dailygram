import 'dart:convert';
import 'dart:io';

import 'package:dailygram/features/anniversaries/data/lunar_calendar_adapter.dart';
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
    expect(document.cases.map((value) => value.id).toSet(), {
      'regular-fourth-month-2020',
      'leap-fourth-month-2020',
      'new-year-2024',
    });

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

    expect(
      () => adapter.resolveLunarDate(
        lunarYear: 1899,
        month: 12,
        day: 1,
        leapMonth: false,
      ),
      throwsA(isA<UnsupportedLunarDateException>()),
    );
    expect(
      () => adapter.resolveLunarDate(
        lunarYear: 2021,
        month: 4,
        day: 1,
        leapMonth: true,
      ),
      throwsA(isA<UnsupportedLunarDateException>()),
    );
  });

  test('LocalDate validates and formats exact calendar dates', () {
    expect(LocalDate(2024, 2, 29).toIso8601String(), '2024-02-29');
    expect(() => LocalDate(2023, 2, 29), throwsArgumentError);
  });
}
