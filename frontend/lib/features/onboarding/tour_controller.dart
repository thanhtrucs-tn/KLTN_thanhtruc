import 'package:flutter/material.dart';
import '../../core/state/app_state.dart';
import '../home/utils/home_format.dart';
import 'tour_keys.dart';
import 'tour_step.dart';
import 'tour_storage.dart';

/// Điều khiển hướng dẫn bằng con trỏ: giữ bước hiện tại, đo vị trí nút thật rồi báo cho
/// [TourOverlay] vẽ. Tự chạy một lần cho tài khoản chưa có người thân; chạy lại từ Cài đặt.
class TourController extends ChangeNotifier {
  TourController._();
  static final TourController instance = TourController._();

  static bool _noRelatives() => AppState().relatives.isEmpty;
  static bool _hasRelatives() => AppState().relatives.isNotEmpty;

  /// Các bước theo thứ tự. Bước có [TourStep.when] không đạt sẽ được bỏ qua.
  static final List<TourStep> steps = [
    const TourStep(
      id: 'intro',
      titleKey: 'tourIntroTitle',
      bodyKey: 'tourIntroBody',
      tabBefore: 0,
      nextKey: 'tourStart',
    ),
    TourStep(
      id: 'addRelative',
      titleKey: 'tourAddTitle',
      bodyKey: 'tourAddBody',
      target: TourKeys.addRelative,
      tabBefore: 0,
      when: _noRelatives,
      interactive: true,
      nextKey: 'tourLater',
    ),
    TourStep(
      id: 'status',
      titleKey: 'tourStatusTitle',
      bodyKey: 'tourStatusBody',
      target: TourKeys.status,
      tabBefore: 0,
      when: _hasRelatives,
    ),
    TourStep(
      id: 'device',
      titleKey: 'tourDeviceTitle',
      bodyKey: 'tourDeviceBody',
      target: TourKeys.device,
      when: _hasRelatives,
    ),
    TourStep(
      id: 'sos',
      titleKey: 'tourSosTitle',
      bodyKey: 'tourSosBody',
      target: TourKeys.sos,
      when: _hasRelatives,
    ),
    TourStep(
      id: 'map',
      titleKey: 'tourMapTitle',
      bodyKey: 'tourMapBody',
      target: TourKeys.tabs[HomeTabs.map],
    ),
    TourStep(
      id: 'alerts',
      titleKey: 'tourAlertsTitle',
      bodyKey: 'tourAlertsBody',
      target: TourKeys.tabs[HomeTabs.alerts],
    ),
    TourStep(
      id: 'settings',
      titleKey: 'tourSettingsTitle',
      bodyKey: 'tourSettingsBody',
      target: TourKeys.tabs[4],
    ),
    TourStep(
      id: 'guide',
      titleKey: 'tourGuideTitle',
      bodyKey: 'tourGuideBody',
      target: TourKeys.guideRow,
      tabBefore: 4,
    ),
    const TourStep(
      id: 'done',
      titleKey: 'tourEndTitle',
      bodyKey: 'tourEndBody',
      tabBefore: 0,
      nextKey: 'tourDone',
    ),
  ];

  bool _active = false;
  bool _ready = false;
  bool _advancing = false;
  String?
  _account; // tài khoản lúc bắt đầu: mất tài khoản giữa chừng (đăng xuất) thì đóng hướng dẫn
  int _index = 0;
  int _run = 0;
  Rect? _hole;

  bool get active => _active;

  /// true khi con trỏ đã tới nơi: lúc đó bong bóng mới hiện.
  bool get ready => _ready;
  TourStep get step => steps[_index];
  bool get isFirst => _visibleBefore(_index) == 0;
  bool get isLast => _nextVisible(_index + 1, 1) >= steps.length;

  /// Vùng sáng (toạ độ toàn màn hình) quanh nút đang chỉ; null ở bước giới thiệu và kết thúc.
  Rect? get hole => _hole;

  bool _isVisible(int i) => steps[i].when?.call() ?? true;

  int _nextVisible(int from, int dir) {
    var i = from;
    while (i >= 0 && i < steps.length && !_isVisible(i)) {
      i += dir;
    }
    return i;
  }

  int _visibleBefore(int i) => [
    for (var k = 0; k < i; k++)
      if (_isVisible(k)) k,
  ].length;

  /// "3 / 8": vị trí bước hiện tại trong các bước đang áp dụng.
  String get progress {
    final visible = [
      for (var k = 0; k < steps.length; k++)
        if (_isVisible(k)) k,
    ];
    return '${visible.indexOf(_index) + 1} / ${visible.length}';
  }

  /// Gọi khi vào khung chính: chạy một lần cho tài khoản mới (chưa có người thân).
  /// Tài khoản cũ đã có người thân thì ghi nhận là đã xem, không làm phiền.
  Future<void> maybeAutoStart() async {
    final state = AppState();
    final account = state.currentAccountId;
    // Chưa tải xong danh sách người thân thì chưa biết là tài khoản mới hay cũ: để lần sau.
    if (account == null || _active || !state.relativesLoaded) return;
    if (await TourStorage.isDone(account)) return;
    if (state.relatives.isNotEmpty) {
      await TourStorage.markDone(account);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!_active && AppState().currentAccountId == account) start();
  }

  /// Bắt đầu từ bước đầu (tự chạy hoặc bấm "Hướng dẫn sử dụng" ở Cài đặt).
  void start() {
    if (_active) return;
    final account = AppState().currentAccountId;
    _account = account;
    // Ghi cờ ngay khi bắt đầu để lỡ tắt app giữa chừng cũng không bị lặp lại.
    if (account != null) TourStorage.markDone(account);
    _active = true;
    _ready = false;
    _hole = null;
    AppState().addListener(_onAppState);
    _go(0, 1);
  }

  void next() {
    if (!_active) return;
    _go(_index + 1, 1);
  }

  void back() {
    if (!_active) return;
    _go(_index - 1, -1);
  }

  void finish() {
    if (!_active) return;
    _active = false;
    _ready = false;
    _hole = null;
    _run++;
    AppState().removeListener(_onAppState);
    if (AppState().currentNavIndex != 0) AppState().setNavIndex(0);
    notifyListeners();
  }

  /// Đăng xuất giữa chừng thì đóng hướng dẫn; ở bước "thêm người thân" thì tự đi tiếp khi đã thêm xong.
  void _onAppState() {
    if (!_active) return;
    if (_account != null && AppState().currentAccountId == null) {
      finish();
      return;
    }
    if (step.interactive && _hasRelatives() && !_advancing) {
      _advancing = true;
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        _advancing = false;
        if (_active && step.interactive) _go(_index + 1, 1);
      });
    }
  }

  Future<void> _go(int from, int dir) async {
    final i = _nextVisible(from, dir);
    if (i < 0) return; // đang ở bước đầu mà bấm Quay lại
    if (i >= steps.length) return finish();

    final run = ++_run;
    _index = i;
    _ready = false;
    notifyListeners();

    final s = steps[i];
    if (s.tabBefore != null && AppState().currentNavIndex != s.tabBefore) {
      AppState().setNavIndex(s.tabBefore!);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (run != _run) return;
    }

    if (s.target != null) {
      final rect = await _measure(s.target!, run);
      if (run != _run) return;
      // Không tìm thấy nút (ví dụ màn chưa dựng xong) thì bỏ qua bước này.
      if (rect == null) return _go(i + dir, dir);
      _hole = rect;
    } else {
      _hole = null;
    }
    _ready = true;
    notifyListeners();
  }

  /// Chờ nút xuất hiện, cuộn tới chỗ nhìn thấy, rồi đợi nó đứng yên (các khối Trang chủ đang trượt vào).
  Future<Rect?> _measure(GlobalKey key, int run) async {
    for (var t = 0; t < 15 && key.currentContext == null; t++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (run != _run) return null;
    }
    final found = key.currentContext;
    if (found == null || !found.mounted) return null;
    await Scrollable.ensureVisible(
      found,
      alignment: 0.4,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );

    Rect? last;
    for (var t = 0; t < 8; t++) {
      await Future<void>.delayed(Duration(milliseconds: t == 0 ? 350 : 120));
      if (run != _run) return null;
      final ctx = key.currentContext;
      if (ctx == null || !ctx.mounted) return null;
      final box = ctx.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return null;
      final r = box.localToGlobal(Offset.zero) & box.size;
      if (last != null && (r.topLeft - last.topLeft).distance < 0.5) return r;
      last = r;
    }
    return last;
  }
}
