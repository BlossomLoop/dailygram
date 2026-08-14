import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/habits/presentation/record_value_codec.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class StatisticsPointList extends StatelessWidget {
  StatisticsPointList({
    required this.recordType,
    required this.unit,
    required List<TrendPoint> points,
    super.key,
  }) : points = List<TrendPoint>.unmodifiable(points);

  final RecordType recordType;
  final String unit;
  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        for (final point in points)
          _StatisticsPointRow(
            point: point,
            label: statisticsPointLabel(
              l10n,
              point: point,
              recordType: recordType,
              unit: unit,
            ),
          ),
      ],
    );
  }
}

class _StatisticsPointRow extends StatelessWidget {
  const _StatisticsPointRow({required this.point, required this.label});

  final TrendPoint point;
  final String label;

  @override
  Widget build(BuildContext context) {
    final date = point.businessDate;
    return Semantics(
      key: ValueKey('trend-point-$date'),
      excludeSemantics: true,
      label: label,
      child: ListTile(
        leading: Icon(
          point.future
              ? Icons.schedule_outlined
              : !point.eligible
              ? Icons.remove_circle_outline
              : point.complete
              ? Icons.check_circle_outline
              : Icons.cancel_outlined,
        ),
        title: Text(label),
      ),
    );
  }
}

String statisticsPointLabel(
  AppLocalizations l10n, {
  required TrendPoint point,
  required RecordType recordType,
  required String unit,
}) {
  final date = point.businessDate;
  if (date == null) throw StateError('Trend points must have a business date.');
  if (point.future) {
    return l10n.statisticsPointFuture(date.month, date.day);
  }
  if (!point.eligible || point.effectiveTargetValueMilli == null) {
    return l10n.statisticsPointNotApplicable(date.month, date.day);
  }
  final status = point.complete
      ? l10n.statisticsAchieved
      : l10n.statisticsNotAchieved;
  if (recordType == RecordType.boolean) {
    return l10n.statisticsPointBoolean(date.month, date.day, status);
  }
  final target = _value(point.effectiveTargetValueMilli!, recordType, unit);
  final raw = point.rawValueMilli;
  if (raw == null) {
    return l10n.statisticsPointNoRecord(date.month, date.day, target, status);
  }
  return l10n.statisticsPointValue(
    date.month,
    date.day,
    _value(raw, recordType, unit),
    target,
    status,
  );
}

String _value(int milli, RecordType type, String unit) =>
    '${formatRecordValue(milli, type)} $unit';
