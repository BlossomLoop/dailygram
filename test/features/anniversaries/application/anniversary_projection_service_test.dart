import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = AnniversaryProjectionService(
    AnniversaryOccurrenceService(lunarCalendar: _UnusedLunarCalendar()),
  );
  final today = LocalDate(2026, 8, 13);

  test('today selects at most three active items by next date and order', () {
    final result = service.today([
      _anniversary('later', month: 8, day: 20, sortOrder: 0),
      _anniversary('third', month: 8, day: 16, sortOrder: 3),
      _anniversary('first-b', month: 8, day: 14, sortOrder: 2),
      _anniversary('first-a', month: 8, day: 14, sortOrder: 1),
      _anniversary(
        'archived',
        month: 8,
        day: 13,
        sortOrder: 0,
        status: AnniversaryStatus.archived,
      ),
    ], today: today);

    expect(result.map((value) => value.anniversary.id), [
      'first-a',
      'first-b',
      'third',
    ]);
    expect(result.first.daysLabel, AnniversaryDaysLabel.upcoming);
    expect(result.first.daysValue, 1);
  });

  test('list keeps active and archived groups and exposes closed labels', () {
    final result = service.list([
      _anniversary(
        'archived',
        month: 8,
        day: 12,
        sortOrder: 0,
        status: AnniversaryStatus.archived,
      ),
      _anniversary('today', month: 8, day: 13, sortOrder: 0),
    ], today: today);

    expect(result.map((value) => value.anniversary.id), ['today', 'archived']);
    expect(result.first.daysLabel, AnniversaryDaysLabel.today);
    expect(result.last.daysLabel, AnniversaryDaysLabel.upcoming);
  });

  test('yearly lunar support exhaustion is not presented as elapsed', () {
    final result =
        AnniversaryProjectionService(
          AnniversaryOccurrenceService(lunarCalendar: _BoundaryLunarCalendar()),
        ).list([
          Anniversary(
            id: 'boundary',
            name: 'boundary',
            dateSpec: AnniversaryDateSpec.lunar(
              year: 2000,
              month: 1,
              day: 1,
              leapMonth: false,
              recurrence: AnniversaryRecurrence.yearly,
            ),
            colorToken: 'rose',
            sortOrder: 0,
            status: AnniversaryStatus.active,
            reminders: const [],
          ),
        ], today: LocalDate(2100, 12, 31));

    expect(result.single.daysLabel, AnniversaryDaysLabel.unsupported);
    expect(result.single.daysValue, isNull);
  });
}

Anniversary _anniversary(
  String id, {
  required int month,
  required int day,
  required int sortOrder,
  AnniversaryStatus status = AnniversaryStatus.active,
}) => Anniversary(
  id: id,
  name: id,
  dateSpec: AnniversaryDateSpec.gregorian(
    month: month,
    day: day,
    recurrence: AnniversaryRecurrence.yearly,
  ),
  colorToken: 'rose',
  sortOrder: sortOrder,
  status: status,
  reminders: const [],
);

final class _UnusedLunarCalendar implements LunarCalendarPort {
  const _UnusedLunarCalendar();

  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) =>
      throw UnimplementedError();

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) => throw UnimplementedError();
}

final class _BoundaryLunarCalendar implements LunarCalendarPort {
  @override
  int monthLength(int lunarYear, int month, {required bool leapMonth}) => 30;

  @override
  LocalDate resolveLunarDate({
    required int lunarYear,
    required int month,
    required int day,
    required bool leapMonth,
  }) => LocalDate(lunarYear, month, day);
}
