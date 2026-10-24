import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kltn_thanhtruc/services/health_api_service.dart';
import 'package:kltn_thanhtruc/utils/theme.dart';
import 'package:kltn_thanhtruc/widgets/health_report_widgets.dart';

HealthReport _report() {
  final rows = [
    for (var i = 0; i < 7; i++)
      HealthRow(
        start: DateTime(2026, 10, 12 + i),
        end: DateTime(2026, 10, 13 + i),
        stats: {
          HealthMetric.heartRate: HealthStat(76 + i.toDouble(), 70, 84),
          HealthMetric.spo2: const HealthStat(97, 95, 99),
          HealthMetric.temperature: const HealthStat(36.5, 36.1, 36.9),
        },
        abnormal: HealthAbnormalCount(
          i == 3 ? 1 : 0,
          {
            HealthMetric.heartRate: i == 3 ? 1 : 0,
            HealthMetric.spo2: 0,
            HealthMetric.temperature: 0,
          },
        ),
      ),
  ];

  return HealthReport(
    granularity: HealthGranularity.day,
    label: '12/10 – 18/10',
    previousLabel: '05/10 – 11/10',
    current: const HealthSummary(
      {
        HealthMetric.heartRate: 79,
        HealthMetric.spo2: 97,
        HealthMetric.temperature: 36.5,
      },
      HealthAbnormalCount(1, {
        HealthMetric.heartRate: 1,
        HealthMetric.spo2: 0,
        HealthMetric.temperature: 0,
      }),
    ),
    previous: null,
    rows: rows,
    abnormalReadings: [
      HealthAbnormalReading(
        DateTime(2026, 10, 15, 14, 20),
        HealthMetric.heartRate,
        124,
      ),
    ],
    thresholds: const {
      HealthMetric.heartRate: HealthThreshold(
        unit: 'bpm',
        low: 50,
        high: 120,
        normalLow: 60,
        normalHigh: 100,
      ),
      HealthMetric.spo2: HealthThreshold(
        unit: '%',
        low: 92,
        normalLow: 95,
        normalHigh: 100,
      ),
      HealthMetric.temperature: HealthThreshold(
        unit: '°C',
        high: 37.5,
        highInclusive: true,
        normalLow: 36.1,
        normalHigh: 37.2,
      ),
    },
  );
}

void main() {
  testWidgets('Thẻ biểu đồ sức khỏe render đủ dữ liệu và không lỗi layout', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final report = _report();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HealthChartCard(report: report, filterMetric: null),
                const SizedBox(height: 12),
                HealthSummaryCards(report: report, filterMetric: null),
                const SizedBox(height: 14),
                HealthAbnormalSection(
                  readings: report.abnormalReadings,
                  isDark: false,
                ),
                const SizedBox(height: 14),
                HealthInsightCard(
                  report: report,
                  metric: HealthMetric.heartRate,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Nhịp tim'), findsWidgets);
    expect(find.text('Các lần vượt ngưỡng'), findsOneWidget);
    expect(find.text('Nhận định trong kỳ'), findsOneWidget);
  });
}
