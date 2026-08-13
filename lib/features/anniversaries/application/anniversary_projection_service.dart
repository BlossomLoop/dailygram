import 'package:dailygram/features/anniversaries/application/anniversary_occurrence_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary_occurrence.dart';

enum AnniversaryDaysLabel { today, upcoming, elapsed, unsupported }

final class AnniversaryProjection {
  const AnniversaryProjection({
    required this.anniversary,
    required this.previousDate,
    required this.nextDate,
    required this.daysLabel,
    required this.daysValue,
  });

  final Anniversary anniversary;
  final LocalDate? previousDate;
  final LocalDate? nextDate;
  final AnniversaryDaysLabel daysLabel;
  final int? daysValue;
}

final class AnniversaryProjectionService {
  const AnniversaryProjectionService(this._occurrences);

  final AnniversaryOccurrenceService _occurrences;

  List<AnniversaryProjection> list(
    List<Anniversary> anniversaries, {
    required LocalDate today,
  }) {
    final result = anniversaries
        .map((value) => _project(value, today))
        .toList(growable: false);
    result.sort((left, right) {
      final status = left.anniversary.status.index.compareTo(
        right.anniversary.status.index,
      );
      if (status != 0) return status;
      final order = left.anniversary.sortOrder.compareTo(
        right.anniversary.sortOrder,
      );
      return order != 0
          ? order
          : left.anniversary.id.compareTo(right.anniversary.id);
    });
    return List.unmodifiable(result);
  }

  List<AnniversaryProjection> today(
    List<Anniversary> anniversaries, {
    required LocalDate today,
  }) {
    final result = anniversaries
        .where((value) => value.status == AnniversaryStatus.active)
        .map((value) => _project(value, today))
        .where((value) => value.nextDate != null)
        .toList(growable: false);
    result.sort((left, right) {
      final date = left.nextDate!.compareTo(right.nextDate!);
      if (date != 0) return date;
      final order = left.anniversary.sortOrder.compareTo(
        right.anniversary.sortOrder,
      );
      return order != 0
          ? order
          : left.anniversary.id.compareTo(right.anniversary.id);
    });
    return List.unmodifiable(result.take(3));
  }

  AnniversaryProjection _project(Anniversary value, LocalDate today) {
    try {
      final occurrence = _occurrences.project(
        spec: value.dateSpec,
        today: today,
      );
      final daysUntil = occurrence.daysUntilNext;
      if (occurrence.supportWindowExhausted) {
        return AnniversaryProjection(
          anniversary: value,
          previousDate: occurrence.previous?.localDate,
          nextDate: null,
          daysLabel: AnniversaryDaysLabel.unsupported,
          daysValue: null,
        );
      }
      if (daysUntil == 0) {
        return AnniversaryProjection(
          anniversary: value,
          previousDate: occurrence.previous?.localDate,
          nextDate: occurrence.next?.localDate,
          daysLabel: AnniversaryDaysLabel.today,
          daysValue: 0,
        );
      }
      if (daysUntil != null) {
        return AnniversaryProjection(
          anniversary: value,
          previousDate: occurrence.previous?.localDate,
          nextDate: occurrence.next?.localDate,
          daysLabel: AnniversaryDaysLabel.upcoming,
          daysValue: daysUntil,
        );
      }
      return AnniversaryProjection(
        anniversary: value,
        previousDate: occurrence.previous?.localDate,
        nextDate: null,
        daysLabel: AnniversaryDaysLabel.elapsed,
        daysValue: occurrence.daysSincePrevious,
      );
    } on UnsupportedLunarDateException {
      return AnniversaryProjection(
        anniversary: value,
        previousDate: null,
        nextDate: null,
        daysLabel: AnniversaryDaysLabel.unsupported,
        daysValue: null,
      );
    }
  }
}
