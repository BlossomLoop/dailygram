import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';
import 'package:dailygram/l10n/app_localizations.dart';

String anniversaryDaysText(
  AppLocalizations l10n,
  AnniversaryProjection value,
) => switch (value.daysLabel) {
  AnniversaryDaysLabel.today => l10n.anniversaryToday,
  AnniversaryDaysLabel.upcoming => l10n.anniversaryUpcomingDays(
    value.daysValue!,
  ),
  AnniversaryDaysLabel.elapsed => l10n.anniversaryElapsedDays(value.daysValue!),
  AnniversaryDaysLabel.unsupported => l10n.anniversaryUnsupportedLunar,
};

String anniversaryRuleText(AppLocalizations l10n, AnniversaryDateSpec spec) =>
    switch ((spec.calendarType, spec.recurrence)) {
      (AnniversaryCalendarType.gregorian, AnniversaryRecurrence.yearly) =>
        l10n.anniversaryRuleGregorianYearly,
      (AnniversaryCalendarType.gregorian, AnniversaryRecurrence.once) =>
        l10n.anniversaryRuleGregorianOnce,
      (AnniversaryCalendarType.lunar, AnniversaryRecurrence.yearly) =>
        l10n.anniversaryRuleLunarYearly,
      (AnniversaryCalendarType.lunar, AnniversaryRecurrence.once) =>
        l10n.anniversaryRuleLunarOnce,
    };

String anniversaryDateText(AnniversaryDateSpec spec) {
  final date =
      '${spec.month.toString().padLeft(2, '0')}-'
      '${spec.day.toString().padLeft(2, '0')}';
  final year = spec.year == null ? '' : '${spec.year}-';
  final leap = spec.leapMonth ? '闰' : '';
  return spec.calendarType == AnniversaryCalendarType.gregorian
      ? '$year$date'
      : '$year$leap${spec.month}月${spec.day}日';
}

String localDateText(LocalDate value) => value.toIso8601String();

String minuteOfDayText(int value) =>
    '${(value ~/ 60).toString().padLeft(2, '0')}:'
    '${(value % 60).toString().padLeft(2, '0')}';
