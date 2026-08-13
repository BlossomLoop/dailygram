import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AnniversaryDateSpec', () {
    test('keeps closed Gregorian and lunar date rules', () {
      final leapDay = AnniversaryDateSpec.gregorian(
        year: 2000,
        month: 2,
        day: 29,
        recurrence: AnniversaryRecurrence.yearly,
      );
      expect(leapDay.calendarType, AnniversaryCalendarType.gregorian);
      expect(leapDay.leapMonth, isFalse);

      final lunar = AnniversaryDateSpec.lunar(
        year: 2020,
        month: 4,
        day: 30,
        leapMonth: true,
        recurrence: AnniversaryRecurrence.yearly,
      );
      expect(lunar.calendarType, AnniversaryCalendarType.lunar);
      expect(lunar.leapMonth, isTrue);

      expect(
        () => AnniversaryDateSpec.gregorian(
          month: 2,
          day: 29,
          recurrence: AnniversaryRecurrence.once,
        ),
        throwsArgumentError,
      );
      expect(
        () => AnniversaryDateSpec.gregorian(
          year: 2024,
          month: 2,
          day: 29,
          leapMonth: true,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        throwsArgumentError,
      );
      expect(
        () => AnniversaryDateSpec.lunar(
          year: 1899,
          month: 12,
          day: 1,
          leapMonth: false,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Anniversary', () {
    test('normalizes its name and freezes reminder input', () {
      final reminders = [
        AnniversaryReminderSpec(daysBefore: 7, minuteOfDay: 480),
        AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 1200),
      ];
      final anniversary = Anniversary(
        id: 'anniversary-1',
        name: '  结婚纪念日  ',
        dateSpec: AnniversaryDateSpec.gregorian(
          month: 8,
          day: 8,
          recurrence: AnniversaryRecurrence.yearly,
        ),
        colorToken: 'rose',
        sortOrder: 0,
        status: AnniversaryStatus.active,
        reminders: reminders,
      );

      reminders.clear();
      expect(anniversary.name, '结婚纪念日');
      expect(anniversary.reminders, hasLength(2));
      expect(
        () => anniversary.reminders.add(
          AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 600),
        ),
        throwsUnsupportedError,
      );
    });

    test(
      'rejects invalid names, duplicate reminders, and a sixth enabled row',
      () {
        Anniversary build({
          required String name,
          required List<AnniversaryReminderSpec> reminders,
          String colorToken = 'rose',
        }) {
          return Anniversary(
            id: 'anniversary-1',
            name: name,
            dateSpec: AnniversaryDateSpec.gregorian(
              month: 8,
              day: 8,
              recurrence: AnniversaryRecurrence.yearly,
            ),
            colorToken: colorToken,
            sortOrder: 0,
            status: AnniversaryStatus.active,
            reminders: reminders,
          );
        }

        expect(
          () => build(name: '   ', reminders: const []),
          throwsArgumentError,
        );
        expect(
          () => build(name: ''.padRight(61, 'a'), reminders: const []),
          throwsArgumentError,
        );
        expect(
          () => build(
            name: '未知颜色',
            reminders: const [],
            colorToken: 'javascript:alert(1)',
          ),
          throwsArgumentError,
        );
        expect(
          () => build(
            name: '重复提醒',
            reminders: [
              AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 480),
              AnniversaryReminderSpec(daysBefore: 1, minuteOfDay: 480),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => build(
            name: '太多提醒',
            reminders: List.generate(
              6,
              (index) =>
                  AnniversaryReminderSpec(daysBefore: index, minuteOfDay: 480),
            ),
          ),
          throwsArgumentError,
        );
      },
    );

    test('validates reminder ranges independently of persistence', () {
      expect(
        () => AnniversaryReminderSpec(daysBefore: 366, minuteOfDay: 480),
        throwsArgumentError,
      );
      expect(
        () => AnniversaryReminderSpec(daysBefore: 0, minuteOfDay: 1440),
        throwsArgumentError,
      );
    });

    test('normalizes legacy v4 free-text colors to the stable fallback', () {
      expect(AnniversaryColorTokens.normalize('custom'), 'rose');
      expect(AnniversaryColorTokens.normalize('purple'), 'purple');
    });
  });

  test('LocalDate comparison stays timezone-free', () {
    final start = LocalDate(2024, 2, 28);
    expect(start.addDays(1), LocalDate(2024, 2, 29));
    expect(start.daysUntil(LocalDate(2024, 3, 1)), 2);
  });
}
