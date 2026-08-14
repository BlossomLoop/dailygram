import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/statistics/domain/statistics_snapshot.dart';

abstract interface class StatisticsReadRepository {
  Future<StatisticsSnapshot> loadPeriod({
    required Set<String> habitIds,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });

  Future<StatisticsSnapshot> loadHabitHistory({
    required String habitId,
    required BusinessDate fromInclusive,
    required BusinessDate toInclusive,
  });
}
