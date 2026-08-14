import 'package:dailygram/core/time/business_date.dart';
import 'package:dailygram/features/habits/domain/habit.dart';
import 'package:dailygram/features/statistics/domain/statistics_projection.dart';
import 'package:dailygram/features/statistics/presentation/widgets/statistics_point_list.dart';
import 'package:dailygram/features/statistics/presentation/widgets/statistics_trend_chart.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('exposes chart summary and exact over-target point semantics', (
    tester,
  ) async {
    final points = [
      _point('2026-08-05', raw: 12000, target: 10000, complete: true),
    ];
    await tester.pumpWidget(
      _app(recordType: RecordType.count, unit: '次', points: points),
    );

    expect(find.byType(CustomPaint), findsWidgets);
    final chart = tester.widget<Semantics>(
      find.byKey(const ValueKey('statistics-trend-chart')),
    );
    expect(chart.properties.label, '趋势图，1 个数据点，1 个已达标');
    final point = tester.widget<Semantics>(
      find.byKey(const ValueKey('trend-point-2026-08-05')),
    );
    expect(point.properties.label, '8月5日，实际 12 次，目标 10 次，已达标');
  });

  testWidgets('formats boolean, number and duration without precision loss', (
    tester,
  ) async {
    final cases = [
      (
        type: RecordType.boolean,
        unit: '次',
        point: _point('2026-08-05', raw: 1000, target: 1000, complete: true),
        label: '8月5日，已达标',
      ),
      (
        type: RecordType.number,
        unit: '升',
        point: _point('2026-08-06', raw: 1234, target: 1235),
        label: '8月6日，实际 1.234 升，目标 1.235 升，未达标',
      ),
      (
        type: RecordType.duration,
        unit: '分钟',
        point: _point('2026-08-07', raw: 90000, target: 120000),
        label: '8月7日，实际 1.5 分钟，目标 2 分钟，未达标',
      ),
    ];

    for (final value in cases) {
      await tester.pumpWidget(
        _app(recordType: value.type, unit: value.unit, points: [value.point]),
      );
      final semantics = tester.widget<Semantics>(
        find.byKey(ValueKey('trend-point-${value.point.businessDate}')),
      );
      expect(semantics.properties.label, value.label);
    }
  });

  testWidgets('keeps each point effective target after a target change', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        recordType: RecordType.count,
        unit: '次',
        points: [
          _point('2026-08-05', raw: 12000, target: 10000, complete: true),
          _point('2026-08-06', raw: 12000, target: 20000),
        ],
      ),
    );

    expect(
      tester
          .widget<Semantics>(
            find.byKey(const ValueKey('trend-point-2026-08-05')),
          )
          .properties
          .label,
      '8月5日，实际 12 次，目标 10 次，已达标',
    );
    expect(
      tester
          .widget<Semantics>(
            find.byKey(const ValueKey('trend-point-2026-08-06')),
          )
          .properties
          .label,
      '8月6日，实际 12 次，目标 20 次，未达标',
    );
  });

  testWidgets('announces future points without a false missed status', (
    tester,
  ) async {
    final future = _point(
      '2026-08-08',
      raw: null,
      target: null,
      eligible: false,
      future: true,
    );
    await tester.pumpWidget(
      _app(recordType: RecordType.count, unit: '次', points: [future]),
    );

    final semantics = tester.widget<Semantics>(
      find.byKey(const ValueKey('trend-point-2026-08-08')),
    );
    expect(semantics.properties.label, '8月8日，未来日期');
    expect(find.byIcon(Icons.schedule_outlined), findsOneWidget);
    expect(find.byIcon(Icons.cancel_outlined), findsNothing);
  });

  test('painter hides ineligible raw values and uses outlined misses', () {
    final complete = _point(
      '2026-08-05',
      raw: 1000,
      target: 1000,
      complete: true,
    );
    final missed = _point('2026-08-06', raw: 500, target: 1000);
    final ineligible = _point(
      '2026-08-07',
      raw: 999999,
      target: null,
      eligible: false,
    );
    final painter = StatisticsTrendPainter(
      recordType: RecordType.count,
      points: [complete, missed, ineligible],
      barColor: Colors.blue,
      incompleteColor: Colors.grey,
      targetColor: Colors.red,
    );

    expect(painter.maximumVisibleValue, 1000);
    expect(painter.visibleBarCount, 2);
    expect(painter.barStyle(complete), StatisticsTrendBarStyle.filled);
    expect(painter.barStyle(missed), StatisticsTrendBarStyle.outlined);
    expect(painter.barStyle(ineligible), StatisticsTrendBarStyle.hidden);
  });

  test('boolean painter draws categorical bars without target lines', () {
    final complete = _point(
      '2026-08-05',
      raw: 1000,
      target: 1000,
      complete: true,
    );
    final missed = _point('2026-08-06', raw: null, target: 1000);
    final painter = StatisticsTrendPainter(
      recordType: RecordType.boolean,
      points: [complete, missed],
      barColor: Colors.blue,
      incompleteColor: Colors.grey,
      targetColor: Colors.red,
    );

    expect(painter.visibleBarCount, 2);
    expect(painter.barStyle(complete), StatisticsTrendBarStyle.filled);
    expect(painter.barStyle(missed), StatisticsTrendBarStyle.outlined);
    expect(painter.visibleTargetCount, 0);
  });
}

Widget _app({
  required RecordType recordType,
  required String unit,
  required List<TrendPoint> points,
}) {
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ListView(
        children: [
          StatisticsTrendChart(
            recordType: recordType,
            unit: unit,
            points: points,
          ),
          StatisticsPointList(
            recordType: recordType,
            unit: unit,
            points: points,
          ),
        ],
      ),
    ),
  );
}

TrendPoint _point(
  String date, {
  required int? raw,
  required int? target,
  bool eligible = true,
  bool complete = false,
  bool future = false,
}) => TrendPoint(
  businessDate: BusinessDate.parse(date),
  rawValueMilli: raw,
  effectiveTargetValueMilli: target,
  eligible: eligible,
  complete: complete,
  future: future,
);
