import 'package:flutter/material.dart';
import '../models/elderly_model.dart';
import '../services/api_client.dart';
import '../services/health_api_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/app_state.dart';
import '../utils/localization.dart';
import '../widgets/app_icon.dart';
import '../widgets/elderly_avatar.dart';
import '../widgets/health_report_widgets.dart';
import '../widgets/sos_app_header.dart';
import '../widgets/state_message.dart';

/// Màn "Theo dõi sức khỏe": bảng số liệu đo có bộ lọc Thời gian / Chỉ số / Trạng thái / So sánh.
/// Số liệu lấy từ GET /api/relatives/:id/health; ngưỡng vượt mức do server quyết định
/// (src/config/healthThresholds.js), app chỉ hiển thị.
class HealthTrackingScreen extends StatefulWidget {
  final int elderlyId;

  const HealthTrackingScreen({super.key, required this.elderlyId});

  @override
  State<HealthTrackingScreen> createState() => _HealthTrackingScreenState();
}

/// Bộ lọc đang áp dụng.
class _Filters {
  final HealthPeriod period;

  /// Chỉ dùng khi period = custom (tính cả 2 ngày)
  final DateTime? from;
  final DateTime? to;

  /// null = tất cả chỉ số
  final HealthMetric? metric;
  final bool onlyAbnormal;
  final bool compare;

  const _Filters({
    this.period = HealthPeriod.thisWeek,
    this.from,
    this.to,
    this.metric,
    this.onlyAbnormal = false,
    this.compare = false,
  });

  static const defaults = _Filters();

  bool get isPeriodDefault => period == defaults.period;
  bool get isDefault => isPeriodDefault && metric == null && !onlyAbnormal && !compare;

  _Filters withPeriod(HealthPeriod p, {DateTime? from, DateTime? to}) =>
      _Filters(period: p, from: from, to: to, metric: metric, onlyAbnormal: onlyAbnormal, compare: compare);
  _Filters withMetric(HealthMetric? m) =>
      _Filters(period: period, from: from, to: to, metric: m, onlyAbnormal: onlyAbnormal, compare: compare);
  _Filters withAbnormal(bool v) => _Filters(period: period, from: from, to: to, metric: metric, onlyAbnormal: v, compare: compare);
  _Filters withCompare(bool v) => _Filters(period: period, from: from, to: to, metric: metric, onlyAbnormal: onlyAbnormal, compare: v);
}

const _maxCustomDays = 92;

const _metricNames = {
  HealthMetric.heartRate: 'Nhịp tim',
  HealthMetric.spo2: 'SpO₂',
  HealthMetric.temperature: 'Nhiệt độ',
};

const _metricUnits = {
  HealthMetric.heartRate: 'BPM',
  HealthMetric.spo2: '%',
  HealthMetric.temperature: '°C',
};

const _periodNames = {
  HealthPeriod.today: 'Hôm nay',
  HealthPeriod.yesterday: 'Hôm qua',
  HealthPeriod.last7: '7 ngày qua',
  HealthPeriod.thisWeek: 'Tuần này',
  HealthPeriod.thisMonth: 'Tháng này',
  HealthPeriod.lastMonth: 'Tháng trước',
  HealthPeriod.custom: 'Tuỳ chọn khoảng ngày',
};

// ---------------------------------------------------------------------------
// Định dạng ngày giờ: dd/mm, chỉ khi khác năm hiện tại mới thêm /yyyy; không hiện thứ

String _two(int n) => n.toString().padLeft(2, '0');

DateTime _today() => DateUtils.dateOnly(DateTime.now());

String _dm(DateTime d) {
  final base = '${_two(d.day)}/${_two(d.month)}';
  return d.year == DateTime.now().year ? base : '$base/${d.year}';
}

String _dmRange(DateTime from, DateTime toInclusive) =>
    DateUtils.isSameDay(from, toInclusive) ? _dm(from) : '${_dm(from)} – ${_dm(toInclusive)}';

String _monthName(DateTime d) => d.year == DateTime.now().year ? 'Tháng ${d.month}' : 'Tháng ${d.month}/${d.year}';

DateTime _monday(DateTime d) => d.subtract(Duration(days: d.weekday - 1));

/// Chữ phụ bên phải các lựa chọn trong bảng Thời gian
String _periodDetail(HealthPeriod p) {
  final today = _today();
  return switch (p) {
    HealthPeriod.thisWeek => _dmRange(_monday(today), _monday(today).add(const Duration(days: 6))),
    HealthPeriod.thisMonth => _monthName(today),
    HealthPeriod.lastMonth => _monthName(DateTime(today.year, today.month - 1)),
    _ => '',
  };
}

/// Tên kỳ trước của bộ lọc thời gian đang chọn (chữ phụ của lựa chọn "Kỳ trước")
String _previousPeriodName(_Filters f) {
  final today = _today();
  switch (f.period) {
    case HealthPeriod.today:
      return 'Hôm qua';
    case HealthPeriod.yesterday:
      return _dm(today.subtract(const Duration(days: 2)));
    case HealthPeriod.last7:
      return _dmRange(today.subtract(const Duration(days: 13)), today.subtract(const Duration(days: 7)));
    case HealthPeriod.thisWeek:
      final monday = _monday(today);
      return _dmRange(monday.subtract(const Duration(days: 7)), monday.subtract(const Duration(days: 1)));
    case HealthPeriod.thisMonth:
      return _monthName(DateTime(today.year, today.month - 1));
    case HealthPeriod.lastMonth:
      return _monthName(DateTime(today.year, today.month - 2));
    case HealthPeriod.custom:
      final from = f.from ?? today;
      final to = f.to ?? today;
      final days = to.difference(from).inDays + 1;
      return _dmRange(from.subtract(Duration(days: days)), from.subtract(const Duration(days: 1)));
  }
}

/// Nhiệt độ 1 chữ số thập phân, các chỉ số khác số nguyên
String _fmtValue(HealthMetric m, double? v) {
  if (v == null) return '–';
  return m == HealthMetric.temperature ? v.toStringAsFixed(1) : v.round().toString();
}

// ---------------------------------------------------------------------------

class _HealthTrackingScreenState extends State<HealthTrackingScreen> {
  _Filters _filters = _Filters.defaults;
  HealthReport? _report;
  bool _loading = true;
  String? _error;

  /// Chỉ số đang xem trên biểu đồ khi bộ lọc "Chỉ số" là "Tất cả".
  HealthMetric _chartMetric = HealthMetric.heartRate;

  /// Bảng số liệu thô mở/đóng bằng link "Xem bảng số liệu chi tiết".
  bool _showTable = false;

  // Bỏ qua kết quả của lần tải cũ về muộn hơn lần tải mới
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    final f = _filters;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await HealthApiService.instance.getReport(
        widget.elderlyId,
        period: f.period,
        from: f.from,
        to: f.to,
        metric: f.metric,
        compare: f.compare,
        // Luôn lấy danh sách từng lần vượt ngưỡng để hiển thị mục
        // "Các lần vượt ngưỡng"; bộ lọc Trạng thái chỉ quyết định cách hiển thị.
        onlyAbnormal: true,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e is ApiException && e.statusCode != 0 ? e.message : 'Kiểm tra kết nối mạng rồi thử lại.';
        _loading = false;
      });
    }
  }

  void _apply(_Filters filters) {
    final metricChanged = filters.metric != _filters.metric;
    setState(() {
      _filters = filters;
      if (metricChanged) {
        _chartMetric = filters.metric ?? HealthMetric.heartRate;
      }
    });
    _load();
  }

  Future<T?> _sheet<T>(Widget child) => showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => child,
      );

  Future<void> _pickPeriod() async {
    final result = await _sheet<_Filters>(_PeriodSheet(initial: _filters));
    if (result != null) _apply(result);
  }

  Future<void> _pickMetric() async {
    final result = await _sheet<_Pick<HealthMetric?>>(_ChoiceSheet<HealthMetric?>(
      title: 'Chỉ số',
      initial: _filters.metric,
      defaultValue: null,
      options: [
        const _Choice(null, 'Tất cả'),
        for (final m in HealthMetric.values) _Choice(m, _metricNames[m]!),
      ],
    ));
    if (result != null) _apply(_filters.withMetric(result.value));
  }

  Future<void> _pickStatus() async {
    final result = await _sheet<_Pick<bool>>(_ChoiceSheet<bool>(
      title: 'Trạng thái',
      initial: _filters.onlyAbnormal,
      defaultValue: false,
      options: const [_Choice(false, 'Tất cả'), _Choice(true, 'Bất thường')],
    ));
    if (result != null) _apply(_filters.withAbnormal(result.value));
  }

  Future<void> _pickCompare() async {
    final result = await _sheet<_Pick<bool>>(_ChoiceSheet<bool>(
      title: 'So sánh với',
      initial: _filters.compare,
      defaultValue: false,
      options: [
        const _Choice(false, 'Không so sánh'),
        _Choice(true, 'Kỳ trước', detail: _previousPeriodName(_filters)),
      ],
    ));
    if (result != null) _apply(_filters.withCompare(result.value));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: state,
      builder: (context, child) {
        final elderly = state.relatives.where((e) => e.id == widget.elderlyId).firstOrNull;
        if (elderly == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Không tìm thấy người thân')),
          );
        }
        final p = _Palette.of(context);
        final f = _filters;
        final range = f.from != null && f.to != null ? _dmRange(f.from!, f.to!) : _periodNames[f.period]!;

        return Scaffold(
          backgroundColor: isDark ? null : AppColors.white,
          appBar: SosAppHeader(title: Localization.translate('healthTracking'), showBackButton: true),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PersonRow(elderly: elderly),
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  children: [
                    _FilterChip(
                      label: 'Thời gian',
                      value: f.period == HealthPeriod.custom ? range : _periodNames[f.period]!,
                      active: !f.isPeriodDefault,
                      onTap: _pickPeriod,
                    ),
                    _FilterChip(label: 'Chỉ số', value: f.metric == null ? 'Tất cả' : _metricNames[f.metric]!, active: f.metric != null, onTap: _pickMetric),
                    _FilterChip(label: 'Trạng thái', value: f.onlyAbnormal ? 'Bất thường' : 'Tất cả', active: f.onlyAbnormal, onTap: _pickStatus),
                    _FilterChip(label: 'So sánh', value: f.compare ? 'Kỳ trước' : 'Tắt', active: f.compare, onTap: _pickCompare),
                    if (!f.isDefault) Center(child: StateMessageLink(label: 'Xoá lọc', onPressed: () => _apply(_Filters.defaults))),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              if (_loading && _report != null) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 16),
                      children: _buildContent(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildContent() {
    final report = _report;
    if (_loading && report == null) return const [_Skeleton()];
    if (_error != null) {
      return [
        SizedBox(
          height: 320,
          child: StateMessage(
            title: 'Không tải được dữ liệu',
            message: _error!,
            action: StateMessageLink(label: 'Thử lại', onPressed: _load),
          ),
        ),
      ];
    }
    if (report == null) return const [];

    final f = _filters;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final empty = f.onlyAbnormal ? report.abnormalReadings.isEmpty : report.rows.isEmpty;

    if (empty) {
      return [
        SizedBox(
          height: 320,
          child: StateMessage(
            title: 'Không có kết quả với bộ lọc này',
            message: 'Thử đổi khoảng thời gian hoặc bỏ bớt bộ lọc.',
            action: f.isDefault ? null : StateMessageLink(label: 'Xoá lọc', onPressed: () => _apply(_Filters.defaults)),
          ),
        ),
      ];
    }

    final chartMetric = f.metric ?? _chartMetric;
    final abnormalReadings = report.abnormalReadings
        .where((reading) => reading.metric == chartMetric)
        .toList(growable: false);

    return [
      if (f.compare && report.previous != null) _CompareTable(report: report, metric: f.metric),
      if (f.onlyAbnormal)
        _AbnormalTable(readings: report.abnormalReadings)
      else ...[
        HealthChartCard(
          report: report,
          filterMetric: f.metric,
          onMetricChanged: (metric) => setState(() => _chartMetric = metric),
        ),
        const SizedBox(height: 12),
        HealthSummaryCards(report: report, filterMetric: chartMetric),
        if (abnormalReadings.isNotEmpty) ...[
          const SizedBox(height: 14),
          HealthAbnormalSection(
            readings: abnormalReadings,
            isDark: isDark,
            onViewAll: () => _apply(f.withMetric(chartMetric).withAbnormal(true)),
          ),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _showTable = !_showTable),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AppColors.primaryText(isDark),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _showTable ? 'Ẩn bảng số liệu' : 'Xem bảng số liệu chi tiết',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 2),
                AppIcon(
                  _showTable ? AppIcons.chevronDown : AppIcons.chevronRight,
                  size: 13,
                  color: AppColors.primaryText(isDark),
                ),
              ],
            ),
          ),
        ),
        if (_showTable) ...[
          const SizedBox(height: 4),
          _MainTable(rows: report.rows, granularity: report.granularity, metric: f.metric),
        ],
        const SizedBox(height: 14),
        HealthInsightCard(report: report, metric: chartMetric),
      ],
    ];
  }
}

// ---------------------------------------------------------------------------
// Màu dùng chung trên màn (sáng / tối)

class _Palette {
  final Color text;
  final Color muted;
  final Color line;
  final Color border;
  final Color danger;

  _Palette(bool isDark)
      : text = isDark ? Colors.white : AppColors.ink900,
        muted = isDark ? AppColors.ink400 : AppColors.ink500,
        line = isDark ? AppColors.ink700 : AppColors.ink100,
        border = isDark ? AppColors.ink700 : AppColors.ink200,
        danger = AppColors.dangerText(isDark);

  static _Palette of(BuildContext context) => _Palette(Theme.of(context).brightness == Brightness.dark);
}

/// Tên người nhà + chấm trạng thái kết nối
class _PersonRow extends StatelessWidget {
  final ElderlyModel elderly;
  const _PersonRow({required this.elderly});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          ElderlyAvatar(elderly: elderly, radius: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(elderly.name, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: elderly.isOffline ? AppColors.ink400 : AppColors.online),
                    ),
                    const SizedBox(width: 5),
                    Text(elderly.isOffline ? 'Ngoại tuyến' : 'Đang trực tuyến', style: TextStyle(fontSize: 12.5, color: p.muted)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip lọc: nhãn nhỏ + giá trị đậm + mũi tên; khác mặc định thì viền đen
class _FilterChip extends StatelessWidget {
  final String label;
  final String value;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.value, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: active ? p.text : AppColors.ink300, width: active ? 1.4 : 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: TextStyle(fontSize: 12.5, color: p.muted)),
                const SizedBox(width: 5),
                Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(width: 4),
                AppIcon(AppIcons.chevronDown, size: 9, color: p.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bảng chọn từ dưới lên kiểu radio, có Đặt lại / Áp dụng

class _Choice<T> {
  final T value;
  final String label;
  final String detail;
  const _Choice(this.value, this.label, {this.detail = ''});
}

/// Kết quả bảng chọn (bọc lại để phân biệt "chọn null = Tất cả" với "đóng bảng").
class _Pick<T> {
  final T value;
  const _Pick(this.value);
}

class _RadioDot extends StatelessWidget {
  final bool selected;
  const _RadioDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? p.text : AppColors.ink300, width: selected ? 6 : 1.5),
      ),
    );
  }
}

/// Một dòng lựa chọn: chấm radio, nhãn, chữ phụ bên phải
class _ChoiceRow extends StatelessWidget {
  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;
  final bool divider;

  const _ChoiceRow({required this.label, required this.detail, required this.selected, required this.onTap, this.divider = true});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: p.line)) : null),
        child: Row(
          children: [
            _RadioDot(selected: selected),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: TextStyle(fontSize: 15, color: p.text))),
            if (detail.isNotEmpty) Text(detail, style: TextStyle(fontSize: 12.5, color: p.muted)),
          ],
        ),
      ),
    );
  }
}

/// Hàng nút cuối bảng chọn: Đặt lại (chữ) + Áp dụng (nền xanh)
class _SheetButtons extends StatelessWidget {
  final VoidCallback onReset;
  final VoidCallback onApply;
  const _SheetButtons({required this.onReset, required this.onApply});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: onReset,
            style: TextButton.styleFrom(foregroundColor: p.text, minimumSize: const Size(64, 44)),
            child: const Text('Đặt lại', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onApply,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              minimumSize: const Size(96, 44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Áp dụng', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  final String title;
  const _SheetTitle(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _Palette.of(context).text)),
      );
}

/// Bảng chọn một giá trị (Chỉ số, Trạng thái, So sánh)
class _ChoiceSheet<T> extends StatefulWidget {
  final String title;
  final T initial;
  final T defaultValue;
  final List<_Choice<T>> options;

  const _ChoiceSheet({required this.title, required this.initial, required this.defaultValue, required this.options});

  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T> extends State<_ChoiceSheet<T>> {
  late T _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetTitle(widget.title),
          for (var i = 0; i < widget.options.length; i++)
            _ChoiceRow(
              label: widget.options[i].label,
              detail: widget.options[i].detail,
              selected: widget.options[i].value == _draft,
              onTap: () => setState(() => _draft = widget.options[i].value),
              divider: i < widget.options.length - 1,
            ),
          _SheetButtons(
            onReset: () => setState(() => _draft = widget.defaultValue),
            onApply: () => Navigator.pop(context, _Pick<T>(_draft)),
          ),
        ],
      ),
    );
  }
}

/// Bảng chọn Thời gian; ô Từ / Đến chỉ hiện khi chọn "Tuỳ chọn khoảng ngày"
class _PeriodSheet extends StatefulWidget {
  final _Filters initial;
  const _PeriodSheet({required this.initial});

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late HealthPeriod _period = widget.initial.period;
  late DateTime _from = widget.initial.from ?? _today().subtract(const Duration(days: 6));
  late DateTime _to = widget.initial.to ?? _today();
  String? _error;

  Future<void> _pickDate(bool isFrom) async {
    final today = _today();
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: today.subtract(const Duration(days: 365 * 2)),
      lastDate: today,
      helpText: isFrom ? 'Từ ngày' : 'Đến ngày',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
      _error = null;
    });
  }

  void _apply() {
    if (_period == HealthPeriod.custom) {
      if (_to.isBefore(_from)) {
        setState(() => _error = 'Ngày kết thúc phải sau ngày bắt đầu');
        return;
      }
      if (_to.difference(_from).inDays + 1 > _maxCustomDays) {
        setState(() => _error = 'Chọn tối đa $_maxCustomDays ngày');
        return;
      }
      Navigator.pop(context, widget.initial.withPeriod(HealthPeriod.custom, from: _from, to: _to));
    } else {
      Navigator.pop(context, widget.initial.withPeriod(_period));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    Widget dateField(String label, DateTime value, bool isFrom) => Expanded(
          child: InkWell(
            onTap: () => _pickDate(isFrom),
            borderRadius: BorderRadius.circular(8),
            child: InputDecorator(
              decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
              child: Text(_dm(value), style: TextStyle(fontSize: 15, color: p.text)),
            ),
          ),
        );

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SheetTitle('Thời gian'),
            for (final period in HealthPeriod.values)
              _ChoiceRow(
                label: _periodNames[period]!,
                detail: _periodDetail(period),
                selected: _period == period,
                onTap: () => setState(() {
                  _period = period;
                  _error = null;
                }),
                divider: period != HealthPeriod.custom,
              ),
            if (_period == HealthPeriod.custom)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(children: [dateField('Từ', _from, true), const SizedBox(width: 12), dateField('Đến', _to, false)]),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(_error!, style: TextStyle(fontSize: 13, color: p.danger)),
              ),
            _SheetButtons(
              onReset: () => setState(() {
                _period = _Filters.defaults.period;
                _error = null;
              }),
              onApply: _apply,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bảng: tiêu đề cột bấm để sắp xếp

/// Một cột của bảng
class _Column<R> {
  final String title;
  final String? subtitle;
  final bool alignRight;

  /// Khoá sắp xếp; null = cột không sắp xếp được
  final Comparable Function(R row)? sortKey;
  final String Function(R row) text;

  const _Column({required this.title, this.subtitle, this.alignRight = true, this.sortKey, required this.text});
}

/// Bảng phẳng: dòng tiêu đề xám, các dòng cách nhau bằng đường kẻ mảnh.
/// [isAlert] dòng nào trả true thì cả dòng chữ đỏ đậm; [alertColumn] chỉ tô đỏ đậm đúng cột đó.
class _SortableTable<R> extends StatefulWidget {
  final List<_Column<R>> columns;
  final List<R> rows;
  final int initialSortColumn;
  final bool Function(R row)? isAlert;
  final int? alertColumn;

  const _SortableTable({required this.columns, required this.rows, this.initialSortColumn = 0, this.isAlert, this.alertColumn});

  @override
  State<_SortableTable<R>> createState() => _SortableTableState<R>();
}

class _SortableTableState<R> extends State<_SortableTable<R>> {
  late int _sortColumn = widget.initialSortColumn;
  // Mặc định cột đầu (thời gian) mới nhất trước
  bool _ascending = false;

  void _sortBy(int i) => setState(() {
        if (_sortColumn == i) {
          _ascending = !_ascending;
        } else {
          _sortColumn = i;
          _ascending = false;
        }
      });

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    final key = widget.columns[_sortColumn].sortKey;
    final rows = [...widget.rows];
    if (key != null) {
      rows.sort((a, b) => _ascending ? key(a).compareTo(key(b)) : key(b).compareTo(key(a)));
    }

    Widget headerCell(int i) {
      final c = widget.columns[i];
      final sorted = i == _sortColumn;
      final style = TextStyle(fontSize: 12, fontWeight: sorted ? FontWeight.w700 : FontWeight.w500, color: sorted ? p.text : p.muted);
      final align = c.alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start;
      final content = Padding(
        padding: EdgeInsets.fromLTRB(i == 0 ? 16 : 6, 10, i == widget.columns.length - 1 ? 16 : 6, 10),
        child: Column(
          crossAxisAlignment: align,
          children: [
            Text('${c.title}${sorted ? (_ascending ? ' ↑' : ' ↓') : ''}', style: style),
            if (c.subtitle != null) Text(c.subtitle!, style: TextStyle(fontSize: 11, color: p.muted)),
          ],
        ),
      );
      return c.sortKey == null ? content : InkWell(onTap: () => _sortBy(i), child: content);
    }

    Widget cell(int i, R row) {
      final c = widget.columns[i];
      final alert = (widget.isAlert?.call(row) ?? false) || (widget.alertColumn == i);
      return Padding(
        padding: EdgeInsets.fromLTRB(i == 0 ? 16 : 6, 13, i == widget.columns.length - 1 ? 16 : 6, 13),
        child: Text(
          c.text(row),
          textAlign: c.alignRight ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontSize: 14,
            fontWeight: alert ? FontWeight.w700 : FontWeight.w400,
            color: alert ? p.danger : p.text,
          ),
        ),
      );
    }

    return Table(
      columnWidths: {0: const FlexColumnWidth(1.3), for (var i = 1; i < widget.columns.length; i++) i: const FlexColumnWidth(1)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
          children: [for (var i = 0; i < widget.columns.length; i++) headerCell(i)],
        ),
        for (final row in rows)
          TableRow(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
            children: [for (var i = 0; i < widget.columns.length; i++) cell(i, row)],
          ),
      ],
    );
  }
}

/// Bảng chính: mỗi dòng một giờ / ngày / tuần; dòng có bất thường cả dòng chữ đỏ đậm
class _MainTable extends StatelessWidget {
  final List<HealthRow> rows;
  final HealthGranularity granularity;
  final HealthMetric? metric;

  const _MainTable({required this.rows, required this.granularity, required this.metric});

  String _when(HealthRow r) {
    switch (granularity) {
      case HealthGranularity.hour:
        return '${_two(r.start.hour)}:00';
      case HealthGranularity.day:
        return _dm(r.start);
      case HealthGranularity.week:
        final last = r.end.subtract(const Duration(days: 1));
        final year = r.start.year == DateTime.now().year ? '' : '/${r.start.year}';
        return '${r.start.day}/${r.start.month} – ${last.day}/${last.month}$year';
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = metric == null ? const [HealthMetric.heartRate, HealthMetric.temperature] : [metric!];
    return _SortableTable<HealthRow>(
      rows: rows,
      isAlert: (r) => r.abnormal.of(metric) > 0,
      columns: [
        _Column(
          title: switch (granularity) { HealthGranularity.hour => 'Giờ', HealthGranularity.day => 'Ngày', HealthGranularity.week => 'Tuần' },
          alignRight: false,
          sortKey: (r) => r.start,
          text: _when,
        ),
        for (final m in metrics)
          _Column(
            title: _metricNames[m]!,
            subtitle: 'TB, ${_metricUnits[m]}',
            sortKey: (r) => r.stats[m]?.avg ?? -1,
            text: (r) => _fmtValue(m, r.stats[m]?.avg),
          ),
        _Column(
          title: 'Bất thường',
          sortKey: (r) => r.abnormal.of(metric),
          text: (r) => r.abnormal.of(metric) > 0 ? '${r.abnormal.of(metric)} lần' : '',
        ),
      ],
    );
  }
}

/// Danh sách từng lần vượt ngưỡng (Trạng thái = Bất thường); chỉ ô Giá trị đỏ đậm
class _AbnormalTable extends StatelessWidget {
  final List<HealthAbnormalReading> readings;
  const _AbnormalTable({required this.readings});

  @override
  Widget build(BuildContext context) {
    return _SortableTable<HealthAbnormalReading>(
      rows: readings,
      alertColumn: 2,
      columns: [
        _Column(
          title: 'Thời gian',
          alignRight: false,
          sortKey: (r) => r.timestamp,
          text: (r) => '${_dm(r.timestamp)} · ${_two(r.timestamp.hour)}:${_two(r.timestamp.minute)}',
        ),
        _Column(title: 'Chỉ số', alignRight: false, sortKey: (r) => _metricNames[r.metric]!, text: (r) => _metricNames[r.metric]!),
        _Column(title: 'Giá trị', sortKey: (r) => r.value, text: (r) => _fmtValue(r.metric, r.value)),
      ],
    );
  }
}

/// Bảng so sánh kỳ này với kỳ trước (So sánh = Kỳ trước). Chênh lệch chỉ đỏ khi số lần bất thường tăng.
class _CompareTable extends StatelessWidget {
  final HealthReport report;
  final HealthMetric? metric;

  const _CompareTable({required this.report, required this.metric});

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    final now = report.current;
    final prev = report.previous!;
    final metrics = metric == null ? const [HealthMetric.heartRate, HealthMetric.temperature] : [metric!];

    String signed(num diff, int digits) {
      final text = diff.abs().toStringAsFixed(digits);
      if (double.parse(text) == 0) return (0).toStringAsFixed(digits);
      return '${diff > 0 ? '+' : '−'}$text';
    }

    final rows = <(String, String, String, String, bool)>[
      for (final m in metrics)
        (
          '${_metricNames[m]} TB',
          _fmtValue(m, now.averages[m]),
          _fmtValue(m, prev.averages[m]),
          now.averages[m] == null || prev.averages[m] == null
              ? '–'
              : signed(now.averages[m]! - prev.averages[m]!, m == HealthMetric.temperature ? 1 : 0),
          false,
        ),
      (
        'Bất thường',
        '${now.abnormal.of(metric)}',
        '${prev.abnormal.of(metric)}',
        signed(now.abnormal.of(metric) - prev.abnormal.of(metric), 0),
        now.abnormal.of(metric) > prev.abnormal.of(metric),
      ),
    ];

    TextStyle head = TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: p.muted);
    Widget cell(String text, TextStyle style, {bool first = false, bool last = false}) => Padding(
          padding: EdgeInsets.fromLTRB(first ? 16 : 6, 11, last ? 16 : 6, 11),
          child: Text(text, textAlign: first ? TextAlign.left : TextAlign.right, style: style),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.5), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1), 3: FlexColumnWidth(0.7)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
            children: [
              cell('Chỉ số', head, first: true),
              cell(report.label, head),
              cell(report.previousLabel ?? 'Kỳ trước', head),
              cell('±', head, last: true),
            ],
          ),
          for (final r in rows)
            TableRow(
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
              children: [
                cell(r.$1, TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text), first: true),
                cell(r.$2, TextStyle(fontSize: 14, color: p.text)),
                cell(r.$3, TextStyle(fontSize: 14, color: p.muted)),
                cell(r.$4, TextStyle(fontSize: 14, fontWeight: r.$5 ? FontWeight.w700 : FontWeight.w400, color: r.$5 ? p.danger : p.muted),
                    last: true),
              ],
            ),
        ],
      ),
    );
  }
}

/// Khung xám trong lúc đang tải
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    Widget bar(double widthFactor) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: widthFactor,
            child: Container(height: 14, decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(4))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final w in const [0.6, 1.0, 0.85, 1.0, 0.7, 0.9, 0.8]) bar(w)],
      ),
    );
  }
}

