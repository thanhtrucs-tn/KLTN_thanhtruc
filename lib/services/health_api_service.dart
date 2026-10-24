import 'api_client.dart';

/// Khoảng thời gian của bộ lọc trên màn Theo dõi sức khỏe.
enum HealthPeriod { today, yesterday, last7, thisWeek, thisMonth, lastMonth, custom }

/// Chỉ số đo.
enum HealthMetric { heartRate, spo2, temperature }

/// Bảng chính chia theo giờ (kỳ 1–2 ngày), ngày (kỳ cỡ tuần) hoặc tuần (kỳ cỡ tháng).
enum HealthGranularity { hour, day, week }

/// Ngưỡng bất thường do backend trả về (src/config/healthThresholds.js).
///
/// App chỉ dùng để vẽ vùng bình thường / đường ngưỡng trên biểu đồ và hiển thị
/// nhận định; KHÔNG tự đặt ngưỡng riêng.
class HealthThreshold {
  final String unit;

  /// Ngưỡng dưới (bất thường khi nhỏ hơn). null = không có ngưỡng dưới.
  final double? low;

  /// Ngưỡng trên (bất thường khi lớn hơn, hoặc lớn hơn/bằng nếu [highInclusive]).
  final double? high;
  final bool highInclusive;

  /// Khoảng bình thường để tô nền trên biểu đồ (không dùng để tô đỏ).
  final double? normalLow;
  final double? normalHigh;

  const HealthThreshold({
    required this.unit,
    this.low,
    this.high,
    this.highInclusive = false,
    this.normalLow,
    this.normalHigh,
  });

  static HealthThreshold? fromJson(dynamic json) {
    if (json is! Map) return null;
    double? number(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '');
    }

    final normal = json['normal'];
    return HealthThreshold(
      unit: json['unit']?.toString() ?? '',
      low: number(json['low']),
      high: number(json['high']),
      highInclusive: json['highInclusive'] == true,
      normalLow: normal is List && normal.isNotEmpty ? number(normal.first) : null,
      normalHigh: normal is List && normal.length > 1 ? number(normal[1]) : null,
    );
  }
}

/// Thấp nhất / trung bình / cao nhất của một chỉ số.
class HealthStat {
  final double avg;
  final double min;
  final double max;
  const HealthStat(this.avg, this.min, this.max);

  static HealthStat? fromJson(dynamic json) {
    if (json is! Map) return null;
    double n(dynamic v) => (v as num).toDouble();
    return HealthStat(n(json['avg']), n(json['min']), n(json['max']));
  }
}

/// Số lần vượt ngưỡng: tổng và theo từng chỉ số.
class HealthAbnormalCount {
  final int total;
  final Map<HealthMetric, int> byMetric;
  const HealthAbnormalCount(this.total, this.byMetric);

  /// [metric] null = tất cả chỉ số
  int of(HealthMetric? metric) => metric == null ? total : (byMetric[metric] ?? 0);

  factory HealthAbnormalCount.fromJson(dynamic json) {
    final map = json is Map ? json : const {};
    return HealthAbnormalCount(
      (map['total'] as num?)?.toInt() ?? 0,
      {for (final m in HealthMetric.values) m: (map[m.name] as num?)?.toInt() ?? 0},
    );
  }
}

/// Một dòng của bảng chính (một giờ / ngày / tuần).
class HealthRow {
  /// Mốc bắt đầu và kết thúc (không tính) của dòng, giờ địa phương.
  final DateTime start;
  final DateTime end;
  final Map<HealthMetric, HealthStat?> stats;
  final HealthAbnormalCount abnormal;

  const HealthRow({required this.start, required this.end, required this.stats, required this.abnormal});

  factory HealthRow.fromJson(Map<String, dynamic> json) => HealthRow(
        start: DateTime.parse(json['start'] as String).toLocal(),
        end: DateTime.parse(json['end'] as String).toLocal(),
        stats: {for (final m in HealthMetric.values) m: HealthStat.fromJson(json[m.name])},
        abnormal: HealthAbnormalCount.fromJson(json['abnormal']),
      );
}

/// Trung bình cả kỳ + số lần vượt ngưỡng.
class HealthSummary {
  final Map<HealthMetric, double?> averages;
  final HealthAbnormalCount abnormal;
  const HealthSummary(this.averages, this.abnormal);

  factory HealthSummary.fromJson(dynamic json) {
    final map = json is Map ? json : const {};
    return HealthSummary(
      {for (final m in HealthMetric.values) m: (map[m.name] as num?)?.toDouble()},
      HealthAbnormalCount.fromJson(map['abnormal']),
    );
  }
}

/// Một lần đo vượt ngưỡng của một chỉ số.
class HealthAbnormalReading {
  final DateTime timestamp;
  final HealthMetric metric;
  final double value;
  const HealthAbnormalReading(this.timestamp, this.metric, this.value);
}

/// Dữ liệu màn Theo dõi sức khỏe (GET /api/relatives/:id/health).
class HealthReport {
  final HealthGranularity granularity;

  /// Tên kỳ cho tiêu đề cột bảng so sánh: "Tháng 9", "Hôm nay", "12/10 – 18/10"...
  final String label;
  final String? previousLabel;
  final HealthSummary current;
  final HealthSummary? previous;

  /// Các dòng có số đo, mới nhất trước.
  final List<HealthRow> rows;

  /// Từng lần vượt ngưỡng (chỉ có khi lọc Trạng thái = Bất thường), mới nhất trước.
  final List<HealthAbnormalReading> abnormalReadings;

  /// Ngưỡng bất thường của từng chỉ số do backend trả về.
  final Map<HealthMetric, HealthThreshold> thresholds;

  const HealthReport({
    required this.granularity,
    required this.label,
    required this.previousLabel,
    required this.current,
    required this.previous,
    required this.rows,
    required this.abnormalReadings,
    this.thresholds = const <HealthMetric, HealthThreshold>{},
  });

  factory HealthReport.fromJson(Map<String, dynamic> json) {
    final summary = (json['summary'] as Map?) ?? const {};
    final previous = json['previous'] as Map?;
    return HealthReport(
      granularity: HealthGranularity.values.byName(json['granularity'] as String),
      label: json['label']?.toString() ?? '',
      previousLabel: previous?['label']?.toString(),
      current: HealthSummary.fromJson(summary['current']),
      previous: summary['previous'] == null ? null : HealthSummary.fromJson(summary['previous']),
      rows: ((json['rows'] as List?) ?? const []).map((e) => HealthRow.fromJson(e as Map<String, dynamic>)).toList(),
      abnormalReadings: ((json['abnormalReadings'] as List?) ?? const [])
          .map((e) => HealthAbnormalReading(
                DateTime.parse(e['timestamp'] as String).toLocal(),
                HealthMetric.values.byName(e['metric'] as String),
                (e['value'] as num).toDouble(),
              ))
          .toList(),
      thresholds: _parseThresholds(json['thresholds']),
    );
  }
}

Map<HealthMetric, HealthThreshold> _parseThresholds(dynamic json) {
  final map = json is Map ? json : const {};
  final out = <HealthMetric, HealthThreshold>{};
  for (final metric in HealthMetric.values) {
    final threshold = HealthThreshold.fromJson(map[metric.name]);
    if (threshold != null) out[metric] = threshold;
  }
  return out;
}

String _date(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Gọi GET /api/relatives/:id/health (bảng số liệu sức khỏe theo kỳ, so sánh kỳ trước, từng lần vượt ngưỡng).
class HealthApiService {
  HealthApiService._();
  static final HealthApiService instance = HealthApiService._();

  /// [metric] null = tất cả chỉ số.
  Future<HealthReport> getReport(
    int relativeId, {
    required HealthPeriod period,
    DateTime? from,
    DateTime? to,
    HealthMetric? metric,
    bool compare = false,
    bool onlyAbnormal = false,
  }) async {
    final data = await ApiClient.instance.get(
      '/api/relatives/$relativeId/health',
      query: {
        'period': period.name,
        if (period == HealthPeriod.custom && from != null) 'from': _date(from),
        if (period == HealthPeriod.custom && to != null) 'to': _date(to),
        'metric': metric?.name ?? 'all',
        // Chia giờ/ngày theo giờ của máy người dùng
        'tzOffset': DateTime.now().timeZoneOffset.inMinutes.toString(),
        'compare': compare.toString(),
        'onlyAbnormal': onlyAbnormal.toString(),
      },
    );
    return HealthReport.fromJson(data as Map<String, dynamic>);
  }
}
