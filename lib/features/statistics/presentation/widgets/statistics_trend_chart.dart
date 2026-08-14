import 'dart:math' as math;

import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

class StatisticsTrendChart extends StatelessWidget {
  StatisticsTrendChart({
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
    final completed = points.where((point) => point.complete).length;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      key: const ValueKey('statistics-trend-chart'),
      container: true,
      sortKey: OrdinalSortKey(0),
      label: l10n.statisticsTrendSummary(points.length, completed),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 180,
          width: double.infinity,
          child: CustomPaint(
            painter: StatisticsTrendPainter(
              recordType: recordType,
              points: points,
              barColor: colors.primary,
              incompleteColor: colors.outline,
              targetColor: colors.error,
            ),
          ),
        ),
      ),
    );
  }
}

enum StatisticsTrendBarStyle { hidden, filled, outlined }

class StatisticsTrendPainter extends CustomPainter {
  StatisticsTrendPainter({
    required this.recordType,
    required List<TrendPoint> points,
    required this.barColor,
    required this.incompleteColor,
    required this.targetColor,
  }) : points = List<TrendPoint>.unmodifiable(points);

  final RecordType recordType;
  final List<TrendPoint> points;
  final Color barColor;
  final Color incompleteColor;
  final Color targetColor;

  int get maximumVisibleValue {
    var maximum = 1;
    for (final point in points) {
      if (point.future || !point.eligible) continue;
      maximum = math.max(maximum, point.rawValueMilli ?? 0);
      maximum = math.max(maximum, point.effectiveTargetValueMilli ?? 0);
    }
    return maximum;
  }

  int get visibleBarCount => points
      .where((point) => barStyle(point) != StatisticsTrendBarStyle.hidden)
      .length;

  int get visibleTargetCount => points.where(_showsTarget).length;

  StatisticsTrendBarStyle barStyle(TrendPoint point) {
    if (point.future || !point.eligible) {
      return StatisticsTrendBarStyle.hidden;
    }
    if (recordType == RecordType.boolean && !point.complete) {
      return StatisticsTrendBarStyle.outlined;
    }
    if ((point.rawValueMilli ?? 0) <= 0) {
      return StatisticsTrendBarStyle.hidden;
    }
    return point.complete
        ? StatisticsTrendBarStyle.filled
        : StatisticsTrendBarStyle.outlined;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.isEmpty) return;
    final maximum = maximumVisibleValue;
    final slot = size.width / points.length;
    final barWidth = math.max(2.0, math.min(18.0, slot * 0.55));
    final targetPaint = Paint()
      ..color = targetColor
      ..strokeWidth = 2;
    for (var index = 0; index < points.length; index += 1) {
      final point = points[index];
      if (point.future || !point.eligible) continue;
      final centerX = slot * index + slot / 2;
      final style = barStyle(point);
      if (style != StatisticsTrendBarStyle.hidden) {
        final visibleValue = recordType == RecordType.boolean && !point.complete
            ? point.effectiveTargetValueMilli ?? maximum
            : point.rawValueMilli ?? 0;
        final barHeight = size.height * visibleValue / maximum;
        final barPaint = Paint()
          ..color = style == StatisticsTrendBarStyle.filled
              ? barColor
              : incompleteColor
          ..style = style == StatisticsTrendBarStyle.filled
              ? PaintingStyle.fill
              : PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              centerX - barWidth / 2,
              size.height - barHeight,
              barWidth,
              barHeight,
            ),
            const Radius.circular(3),
          ),
          barPaint,
        );
      }
      final target = point.effectiveTargetValueMilli;
      if (_showsTarget(point)) {
        final targetY = size.height - size.height * target! / maximum;
        canvas.drawLine(
          Offset(centerX - barWidth / 2, targetY),
          Offset(centerX + barWidth / 2, targetY),
          targetPaint,
        );
      }
    }
  }

  bool _showsTarget(TrendPoint point) =>
      recordType != RecordType.boolean &&
      !point.future &&
      point.eligible &&
      (point.effectiveTargetValueMilli ?? 0) > 0;

  @override
  bool shouldRepaint(covariant StatisticsTrendPainter oldDelegate) =>
      !listEquals(points, oldDelegate.points) ||
      recordType != oldDelegate.recordType ||
      barColor != oldDelegate.barColor ||
      incompleteColor != oldDelegate.incompleteColor ||
      targetColor != oldDelegate.targetColor;
}
