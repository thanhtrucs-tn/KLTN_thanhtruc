import 'package:flutter/material.dart';
import '../../core/models/elderly_model.dart';
import '../../core/state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../core/l10n/localization.dart';
import 'utils/step_simulator.dart';
import '../../ui/common/app_icon.dart';
import '../relatives/widgets/relative_picker.dart';
import '../../ui/layout/soft_background.dart';
import '../../ui/cards/soft_card.dart';
import 'widgets/step_charts.dart';

/// Tab "Sức khỏe": theo dõi BƯỚC CHÂN của người thân đang chọn (dữ liệu mô phỏng,
/// xem [StepSimulator]). Gồm vòng đo trong ngày, thống kê 7 ngày, đường bước cộng dồn
/// theo giờ và lịch sử 7/30/90 ngày.
class StepsScreen extends StatefulWidget {
  final ElderlyModel elderly;
  const StepsScreen({super.key, required this.elderly});

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  static const int _stripDays = 7;

  late final DateTime _now = DateTime.now();
  late DateTime _day = _dateOnly(_now);
  int _range = 7;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 12345 → "12.345".
  static String _fmt(num n) {
    final s = n.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  static String _weekday(DateTime d) =>
      Localization.translate('wd${d.weekday}');
  static String _dm(DateTime d) => '${d.day}/${d.month}';

  Future<void> _pickDate() async {
    final today = _dateOnly(_now);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: today.subtract(const Duration(days: 120)),
      lastDate: today,
      helpText: Localization.translate('stPickDate'),
    );
    if (picked != null && mounted) setState(() => _day = _dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.softInk;
    final muted = isDark ? AppColors.ink400 : AppColors.softInkMuted;
    final accent = isDark ? AppColors.primary : AppColors.royal;
    final id = widget.elderly.id;

    final total = StepSimulator.dayTotal(id, _day, _now);
    final week = StepSimulator.history(id, _day, 7, _now);
    final avg = week.fold<int>(0, (a, b) => a + b) / week.length;
    final low = week.reduce((a, b) => a < b ? a : b);
    final high = week.reduce((a, b) => a > b ? a : b);
    final pct = (total * 100 / StepSimulator.goal).round();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SoftBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        Localization.translate('tabHealth'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: Localization.translate('stPickDate'),
                      onPressed: _pickDate,
                      icon: AppIcon(AppIcons.calendar, color: ink, size: 22),
                    ),
                  ],
                ),
              ),
              const RelativePicker(),
              _dateStrip(ink, muted, accent, isDark),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: AppState().refreshData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    children: [
                      Center(
                        child: StepGauge(
                          progress: total / StepSimulator.goal,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    _fmt(total),
                                    style: TextStyle(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    Localization.translate('stUnit'),
                                    style: TextStyle(fontSize: 15, color: ink),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text.rich(
                                TextSpan(
                                  text: Localization.translate(
                                    'stGoalLine',
                                  ).replaceAll('{n}', _fmt(StepSimulator.goal)),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: ' · $pct%',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: pct >= 100
                                            ? (isDark
                                                  ? AppColors.ok
                                                  : AppColors.okDeep)
                                            : muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          Localization.translate('stRangeCaption')
                              .replaceAll(
                                '{from}',
                                _dm(_day.subtract(const Duration(days: 6))),
                              )
                              .replaceAll('{to}', _dm(_day)),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _stat(
                            _fmt(avg),
                            Localization.translate('stAverage'),
                            accent,
                            muted,
                          ),
                          const SizedBox(width: 10),
                          _stat(
                            _fmt(low),
                            Localization.translate('stLowest'),
                            accent,
                            muted,
                          ),
                          const SizedBox(width: 10),
                          _stat(
                            _fmt(high),
                            Localization.translate('stHighest'),
                            accent,
                            muted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _intradayCard(ink, muted),
                      const SizedBox(height: 14),
                      _historyCard(ink, muted, accent),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          Localization.translate('stSimNote'),
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dải ngày: 7 ngày gần nhất tính tới hôm nay, cuộn ngang, ngày chọn được tô nền.
  Widget _dateStrip(Color ink, Color muted, Color accent, bool isDark) {
    final today = _dateOnly(_now);
    final days = [
      for (var i = _stripDays - 1; i >= 0; i--)
        today.subtract(Duration(days: i)),
    ];
    // Ngày chọn từ bảng lịch có thể cũ hơn dải 7 ngày: thêm vào đầu dải để vẫn thấy nó được chọn.
    if (!days.contains(_day)) days.insert(0, _day);
    return SizedBox(
      height: 46,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            for (final d in days)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Semantics(
                  button: true,
                  selected: d == _day,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => setState(() => _day = d),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: d == _day
                            ? (isDark ? AppColors.ink700 : AppColors.royalSoft)
                            : null,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        d == _day ? '${_weekday(d)}, ${_dm(d)}' : _dm(d),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: d == _day
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: d == _day ? ink : muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label, Color accent, Color muted) {
    return Expanded(
      child: SoftCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11.5, color: muted)),
          ],
        ),
      ),
    );
  }

  Widget _intradayCard(Color ink, Color muted) {
    final pts = StepSimulator.intraday(widget.elderly.id, _day, _now);
    final maxV = pts.isEmpty ? 0.0 : pts.last.$2;
    final yMax = (((maxV / 2000).ceil()) * 2000).clamp(6000, 12000).toDouble();
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Localization.translate('stToday'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          StepLineChart(
            xs: [for (final p in pts) p.$1 / 24],
            ys: [for (final p in pts) p.$2],
            yMax: yMax,
            yFormat: (v) => v == 0 ? '0' : '${(v / 1000).round()}k',
            xLabels: const [
              (0.0, '0h'),
              (0.25, '6h'),
              (0.5, '12h'),
              (0.75, '18h'),
              (1.0, '24h'),
            ],
            highlightLabel: _day == _dateOnly(_now) ? _highlightHour() : -1,
          ),
        ],
      ),
    );
  }

  /// Nhãn giờ gần giờ hiện tại nhất (để in đậm).
  int _highlightHour() {
    const hours = [0, 6, 12, 18, 24];
    var best = 0;
    for (var i = 0; i < hours.length; i++) {
      if ((hours[i] - _now.hour).abs() < (hours[best] - _now.hour).abs()) {
        best = i;
      }
    }
    return best;
  }

  Widget _historyCard(Color ink, Color muted, Color accent) {
    final values = StepSimulator.history(widget.elderly.id, _day, _range, _now);
    final n = values.length;
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    final yMax = (((maxV / 2000).ceil()) * 2000).clamp(6000, 12000).toDouble();
    final List<AxisLabel> labels = _range == 7
        ? [
            for (var i = 0; i < n; i++)
              (i / (n - 1), _weekday(_day.subtract(Duration(days: n - 1 - i)))),
          ]
        : [
            (
              0.0,
              Localization.translate('stDaysAgo').replaceAll('{n}', '$_range'),
            ),
            (1.0, Localization.translate('stNow')),
          ];
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Localization.translate('stHistory'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final r in const [7, 30, 90])
                Padding(
                  padding: const EdgeInsets.only(right: 18),
                  child: InkWell(
                    onTap: () => setState(() => _range = r),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 5),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: r == _range ? accent : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Text(
                        Localization.translate('stRange$r'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: r == _range
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: r == _range ? accent : muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          StepLineChart(
            xs: [for (var i = 0; i < n; i++) i / (n - 1)],
            ys: [for (final v in values) v.toDouble()],
            yMax: yMax,
            yFormat: (v) => v == 0 ? '0' : '${(v / 1000).round()}k',
            xLabels: labels,
            height: 140,
          ),
        ],
      ),
    );
  }
}
