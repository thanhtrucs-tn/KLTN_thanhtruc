import 'dart:math' as math;

/// Mô phỏng số bước chân (app chưa có cảm biến bước chân thật).
///
/// Dữ liệu được sinh GIẢ LẬP nhưng ỔN ĐỊNH: cùng một người thân và cùng một ngày luôn ra cùng
/// một kết quả (không đổi mỗi lần mở app). Khi thiết bị có số bước thật, thay lớp này bằng dữ liệu
/// từ API mà không cần sửa giao diện.
class StepSimulator {
  StepSimulator._();

  /// Mục tiêu bước chân mỗi ngày.
  static const int goal = 5000;

  /// Tỉ trọng bước theo từng giờ trong ngày (0h..23h): sáng sớm và chiều tối đi nhiều, đêm không đi.
  static const List<double> _hourWeight = [
    0,
    0,
    0,
    0,
    0,
    0.02,
    0.05,
    0.08,
    0.07,
    0.06,
    0.05,
    0.06,
    0.07,
    0.05,
    0.05,
    0.06,
    0.08,
    0.09,
    0.08,
    0.05,
    0.03,
    0.02,
    0.01,
    0,
  ];

  /// Số ngẫu nhiên ổn định trong [0, 1) theo (seed, salt); không dùng bộ sinh ngẫu nhiên thật
  /// nên mở app lần nào cũng ra cùng kết quả.
  static double _rand(int seed, int salt) {
    final v = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  static int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Tổng số bước của CẢ ngày [day] nếu đi hết 24 giờ (khoảng 2.200 đến 6.400).
  static int fullDayTotal(int relativeId, DateTime day) {
    final r = _rand(relativeId * 1000 + 7, _dayKey(day));
    return ((2200 + r * 4200) / 10).round() * 10;
  }

  /// Số bước trong từng giờ của ngày [day] (24 phần tử, cộng lại ≈ [fullDayTotal]).
  static List<double> _hourly(int relativeId, DateTime day) {
    final total = fullDayTotal(relativeId, day);
    final raw = [
      for (var h = 0; h < 24; h++)
        _hourWeight[h] * (0.7 + 0.6 * _rand(relativeId * 31 + h, _dayKey(day))),
    ];
    final sum = raw.fold<double>(0, (a, b) => a + b);
    return [for (final v in raw) v / sum * total];
  }

  /// Đường bước CỘNG DỒN trong ngày: danh sách (giờ, số bước) tại mỗi mốc giờ.
  /// Ngày đã qua đi đủ 0h đến 24h; hôm nay chỉ tới thời điểm [now]; ngày tương lai rỗng.
  static List<(double hour, double steps)> intraday(
    int relativeId,
    DateTime day,
    DateTime now,
  ) {
    final d = _date(day), today = _date(now);
    if (d.isAfter(today)) return const [];
    final hourly = _hourly(relativeId, d);
    final limit = d == today ? now.hour + now.minute / 60 : 24.0;
    final points = <(double, double)>[(0, 0)];
    var acc = 0.0;
    for (var h = 0; h < 24; h++) {
      if (h >= limit) break;
      final part = (limit - h).clamp(0.0, 1.0);
      acc += hourly[h] * part;
      points.add((h + part, acc));
    }
    return points;
  }

  /// Số bước tính đến cuối [day] (hôm nay tính tới giờ hiện tại, ngày tương lai là 0).
  static int dayTotal(int relativeId, DateTime day, DateTime now) {
    final pts = intraday(relativeId, day, now);
    return pts.isEmpty ? 0 : pts.last.$2.round();
  }

  /// Tổng bước của [days] ngày liên tiếp kết thúc ở [end] (cũ → mới).
  static List<int> history(
    int relativeId,
    DateTime end,
    int days,
    DateTime now,
  ) {
    final e = _date(end);
    return [
      for (var i = days - 1; i >= 0; i--)
        dayTotal(relativeId, e.subtract(Duration(days: i)), now),
    ];
  }
}
