import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/alert_model.dart';
import '../models/app_settings.dart';
import '../models/elderly_model.dart';
import '../models/user_profile.dart';
import '../../services/api/alerts_api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/relatives_api_service.dart';
import '../../services/auth/token_storage.dart';
import '../l10n/localization.dart';

/// Trạng thái toàn cục của ứng dụng. Dữ liệu người thân + cảnh báo được tải từ
/// backend (REST/JWT) và cập nhật realtime qua Socket.IO. Không còn mock hay
/// mô phỏng — khi chưa kết nối thiết bị, UI hiển thị trạng thái rỗng/0.
class AppState extends ChangeNotifier {
  static final AppState _instance = AppState._internal();
  factory AppState() => _instance;
  AppState._internal() {
    _loadSettings();
  }

  List<ElderlyModel> _relatives = [];
  List<AlertModel> _alerts = [];
  AppSettings _settings = AppSettings.defaultSettings();
  UserProfile _userProfile = UserProfile.defaultProfile();
  AlertModel? _activeAlert;
  bool _isWebSocketConnected = false;
  int _currentNavIndex = 0;
  String? _currentAccountId;

  /// Đã tải được danh sách người thân từ server ít nhất một lần (trong phiên đăng nhập này).
  /// Hướng dẫn người dùng mới cần biết điều này để phân biệt "tài khoản mới" với "tải lỗi".
  bool _relativesLoaded = false;
  bool get relativesLoaded => _relativesLoaded;

  /// Danh sách người thân đã tải từ server.
  List<ElderlyModel> get relatives => _relatives;
  List<AlertModel> get alerts => _alerts;
  AppSettings get settings => _settings;
  UserProfile get userProfile => _userProfile;

  /// Cảnh báo khẩn cấp đang chờ xử lý (Trang chủ sẽ tự mở màn chi tiết).
  AlertModel? get activeAlert => _activeAlert;
  bool get isWebSocketConnected => _isWebSocketConnected;

  /// Tab đang mở: 0 Trang chủ, 1 Bản đồ, 2 Sức khỏe, 3 Lịch sử, 4 Cài đặt.
  int get currentNavIndex => _currentNavIndex;
  String? get currentAccountId => _currentAccountId;

  /// Đã đăng nhập hay chưa.
  bool get isAuthenticated => _currentAccountId != null;

  /// Số cảnh báo chưa đọc hoặc chưa xử lý (hiện trên tab Lịch sử).
  int get alertBadgeCount =>
      _alerts.where((a) => !a.read || !a.acknowledged).length;

  /// Người thân đang được chọn ở tab Bản đồ và tab Sức khỏe (dùng chung cho cả hai).
  int? _selectedRelativeId;

  /// Người thân đang chọn; chưa chọn hoặc người đã bị xóa thì lấy người đầu tiên trong
  /// danh sách hiển thị (người đang có cảnh báo được đẩy lên trước). Null khi chưa có ai.
  ElderlyModel? get selectedRelative {
    final list = relativesForDisplay;
    if (list.isEmpty) return null;
    return list.where((e) => e.id == _selectedRelativeId).firstOrNull ??
        list.first;
  }

  /// Chọn người thân để xem ở tab Bản đồ và Sức khỏe.
  void selectRelative(int id) {
    if (_selectedRelativeId == id) return;
    _selectedRelativeId = id;
    notifyListeners();
  }

  /// Khóa lưu tab đang mở, để tải lại trang (F5 trên web) không bị đẩy về Trang chủ.
  static const _navTabKey = 'nav_tab';

  /// Chuyển tab ở thanh điều hướng dưới.
  void setNavIndex(int index) {
    _currentNavIndex = index;
    _saveNavIndex(index);
    notifyListeners();
  }

  Future<void> _saveNavIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_navTabKey, index);
  }

  /// Ghi nhận trạng thái kết nối realtime (Socket.IO).
  void setRealtimeConnection(bool connected) {
    _isWebSocketConnected = connected;
    notifyListeners();
  }

  // --- CÀI ĐẶT (AppSettings lưu trong SharedPreferences) ---

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('app_settings');
    if (jsonStr != null) {
      try {
        _settings = AppSettings.fromMap(
          json.decode(jsonStr) as Map<String, dynamic>,
        );
        Localization.currentLanguage = _settings.languageCode;
      } catch (e) {
        debugPrint('Lỗi đọc settings: $e');
      }
    }
    notifyListeners();
  }

  /// Lưu cài đặt xuống máy và vẽ lại giao diện.
  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    Localization.currentLanguage = _settings.languageCode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_settings', json.encode(_settings.toMap()));
    notifyListeners();
  }

  /// Bật/tắt chế độ tối.
  Future<void> toggleDarkMode(bool enabled) =>
      updateSettings(_settings.copyWith(isDarkMode: enabled));

  /// Đổi ngôn ngữ: 'vi' hoặc 'en'.
  Future<void> toggleLanguage(String langCode) =>
      updateSettings(_settings.copyWith(languageCode: langCode));

  // --- TÀI KHOẢN & HỒ SƠ ---

  /// Đặt tài khoản sau đăng nhập: lưu JWT, set profile, tải relatives + alerts.
  ///
  /// [remember] = true thì token được ghi bền qua các lần khởi động app;
  /// false thì token chỉ sống trong phiên hiện tại.
  Future<void> setCurrentAccount(
    UserProfile profile,
    String token,
    String refreshToken, {
    bool remember = false,
  }) async {
    await TokenStorage.saveSession(
      accessToken: token,
      refreshToken: refreshToken,
      persist: remember,
    );
    await AuthService.instance.cacheProfile(profile);
    // Đăng nhập mới thì bắt đầu ở Trang chủ, không lấy tab của lần trước.
    _currentNavIndex = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_navTabKey);
    await restoreSession(profile);
  }

  /// Khôi phục phiên đã lưu (dùng khi app khởi động lại): chỉ áp dụng profile,
  /// không ghi đè token vì token đã có sẵn trong [TokenStorage].
  Future<void> restoreSession(UserProfile profile) async {
    _currentAccountId = profile.email;
    _userProfile = profile;
    final prefs = await SharedPreferences.getInstance();
    _currentNavIndex = prefs.getInt(_navTabKey) ?? 0;
    await _loadAvatarLocalPath();
    _activeAlert = null;
    await refreshData();
    notifyListeners();
  }

  /// Tải lại người thân rồi tới cảnh báo (dùng khi vào app và khi kéo xuống để làm mới).
  Future<void> refreshData() async {
    await reloadRelatives();
    await reloadAlerts();
  }

  /// Đăng xuất: xóa JWT, reset danh sách về rỗng (không dùng mock default).
  Future<void> logout() async {
    // Báo server thu hồi phiên trước khi xoá token ở máy. Không chờ quá lâu để nút Đăng xuất không bị đơ.
    final refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken != null) {
      await AuthService.instance
          .logout(refreshToken)
          .timeout(const Duration(seconds: 3), onTimeout: () {});
    }
    await TokenStorage.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_navTabKey);
    _currentAccountId = null;
    _currentNavIndex = 0;
    _activeAlert = null;
    _userProfile = UserProfile.defaultProfile();
    _relatives = [];
    _relativesLoaded = false;
    _alerts = [];
    notifyListeners();
  }

  /// Cập nhật hồ sơ (name/phone/avatarUrl) lên server. Email không sửa được.
  Future<bool> updateUserProfile(UserProfile updated) async {
    if (updated.name.trim().isEmpty) return false;
    try {
      final profile = await AuthService.instance.updateProfile(
        name: updated.name,
        phone: updated.phone,
        avatarUrl: updated.avatarUrl.isNotEmpty ? updated.avatarUrl : null,
      );
      _userProfile = profile.copyWith(avatarLocalPath: updated.avatarLocalPath);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Lỗi cập nhật profile: $e');
      return false;
    }
  }

  /// Upload ảnh đại diện tài khoản lên server (PUT /api/auth/avatar). Server là nguồn
  /// chuẩn nên ảnh còn nguyên sau khi đăng xuất / đổi máy; cache đường dẫn local bị xóa.
  Future<bool> updateUserAvatar(String localPath) async {
    if (localPath.isEmpty) return false;
    try {
      final profile = await AuthService.instance.uploadAvatar(localPath);
      _userProfile = profile.copyWith(avatarLocalPath: '');
      final p = await SharedPreferences.getInstance();
      await p.remove(_userAvatarLocalKey);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Lỗi upload ảnh đại diện: $e');
      return false;
    }
  }

  /// Mỗi tài khoản một khóa riêng: đăng nhập tài khoản khác trên cùng máy
  /// không được thấy ảnh đại diện local của tài khoản trước.
  String get _userAvatarLocalKey =>
      'user_avatar_local_${_currentAccountId ?? ''}';

  Future<void> _loadAvatarLocalPath() async {
    final p = await SharedPreferences.getInstance();
    final path = p.getString(_userAvatarLocalKey);
    // Ảnh trên server là nguồn chuẩn; chỉ dùng ảnh local cũ khi server chưa có ảnh.
    if (path != null && path.isNotEmpty && _userProfile.avatarUrl.isEmpty) {
      _userProfile = _userProfile.copyWith(avatarLocalPath: path);
    }
  }

  // --- NGƯỜI THÂN (relatives) ---

  /// Tải lại danh sách người thân từ server.
  Future<void> reloadRelatives() async {
    try {
      _relatives = await RelativesApiService.instance.list();
      _relativesLoaded = true;
      await _applyRelAvatarCache();
      _recomputeStatus();
    } catch (e) {
      // Giữ danh sách đang có: lỗi mạng thoáng qua không được làm trống màn hình
      // (các màn chi tiết đang mở vẫn cần người thân đó).
      debugPrint('Lỗi tải relatives: $e');
    }
    notifyListeners();
  }

  /// Thêm người thân mới (POST /api/relatives).
  Future<void> addElderly(ElderlyModel newRelative) async {
    final created = await RelativesApiService.instance.create(newRelative);
    _relatives.add(created);
    _recomputeStatus();
    notifyListeners();
  }

  /// Cập nhật profile người thân (PUT /api/relatives/:id) — dùng cho sửa tên,
  /// vùng an toàn, contacts, avatar URL. Giữ vitals realtime + avatar local.
  Future<void> updateElderly(ElderlyModel updated) async {
    final saved = await RelativesApiService.instance.update(updated);
    final idx = _relatives.indexWhere((e) => e.id == updated.id);
    if (idx >= 0) {
      _relatives[idx] = saved.copyWith(
        avatarLocalPath: _relatives[idx].avatarLocalPath,
        battery: _relatives[idx].battery,
        heartRate: _relatives[idx].heartRate,
        spo2: _relatives[idx].spo2,
        isOffline: _relatives[idx].isOffline,
        latitude: _relatives[idx].latitude,
        longitude: _relatives[idx].longitude,
        lastUpdated: _relatives[idx].lastUpdated,
      );
    }
    _recomputeStatus();
    notifyListeners();
  }

  /// Patch vitals realtime từ Socket.IO (chỉ in-memory, không gọi API).
  void patchElderlyVitals(ElderlyModel updated) {
    final idx = _relatives.indexWhere((e) => e.id == updated.id);
    if (idx < 0) return;
    _relatives[idx] = updated;
    _recomputeStatus();
    notifyListeners();
  }

  /// Đặt ảnh đại diện local cho 1 relative (cache trong SharedPreferences).
  Future<bool> patchElderlyLocalAvatar(int id, String path) async {
    if (path.isEmpty) return false;
    final idx = _relatives.indexWhere((e) => e.id == id);
    if (idx < 0) return false;
    _relatives[idx] = _relatives[idx].copyWith(avatarLocalPath: path);
    final p = await SharedPreferences.getInstance();
    await p.setString('rel_avatar_local_$id', path);
    notifyListeners();
    return true;
  }

  /// Upload ảnh đại diện lên server (PUT /api/relatives/:id/avatar) và cập
  /// nhật relative trong bộ nhớ bằng URL server trả về. Giữ nguyên vitals
  /// realtime; xóa cache ảnh local vì server giờ là nguồn chuẩn. Ném lỗi
  /// (ApiException) khi upload thất bại để caller hiển thị thông báo.
  Future<bool> updateElderlyAvatar(int id, String localPath) async {
    if (localPath.isEmpty) return false;
    final idx = _relatives.indexWhere((e) => e.id == id);
    if (idx < 0) return false;
    final saved = await RelativesApiService.instance.updateAvatar(
      id,
      localPath,
    );
    _relatives[idx] = saved.copyWith(
      avatarLocalPath: '',
      battery: _relatives[idx].battery,
      heartRate: _relatives[idx].heartRate,
      spo2: _relatives[idx].spo2,
      isOffline: _relatives[idx].isOffline,
      latitude: _relatives[idx].latitude,
      longitude: _relatives[idx].longitude,
      lastUpdated: _relatives[idx].lastUpdated,
    );
    final p = await SharedPreferences.getInstance();
    await p.remove('rel_avatar_local_$id');
    _recomputeStatus();
    notifyListeners();
    return true;
  }

  /// Xóa người thân (DELETE /api/relatives/:id) + dọn alert liên quan.
  Future<bool> deleteElderly(int id) async {
    final idx = _relatives.indexWhere((e) => e.id == id);
    if (idx == -1) return false;
    try {
      await RelativesApiService.instance.remove(id);
    } catch (e) {
      debugPrint('Lỗi xóa relative: $e');
      return false;
    }
    _relatives.removeAt(idx);
    _alerts.removeWhere((a) => a.elderlyId == id);
    if (_activeAlert?.elderlyId == id) _activeAlert = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('rel_avatar_local_$id');
    _recomputeStatus();
    notifyListeners();
    return true;
  }

  /// Danh sách để hiển thị: người thân đang có dấu hiệu cảnh báo được đẩy lên
  /// trên cùng (Khẩn cấp trước, rồi Cảnh báo); trong cùng nhóm giữ nguyên thứ
  /// tự người dùng đã sắp xếp. Hết cảnh báo thì tự về lại vị trí cũ.
  List<ElderlyModel> get relativesForDisplay {
    int rank(ElderlyModel e) {
      if (e.isOffline) return 2;
      if (e.status == 'critical') return 0;
      if (e.status == 'warning') return 1;
      return 2;
    }

    final indexed = _relatives.asMap().entries.toList()
      ..sort((a, b) {
        final byRank = rank(a.value).compareTo(rank(b.value));
        return byRank != 0 ? byRank : a.key.compareTo(b.key);
      });
    return [for (final e in indexed) e.value];
  }

  /// Kéo thả trên danh sách đang hiển thị ([relativesForDisplay]): lấy thứ tự
  /// sau khi thả làm thứ tự người dùng mới.
  void reorderDisplayedRelatives(int oldIndex, int newIndex) {
    final display = relativesForDisplay;
    if (oldIndex < 0 || oldIndex >= display.length) return;
    if (newIndex < 0 || newIndex > display.length) return;
    if (oldIndex == newIndex) return;
    final moved = display.removeAt(oldIndex);
    display.insert(newIndex.clamp(0, display.length), moved);
    _relatives = display;
    notifyListeners();
  }

  /// Sắp xếp lại thứ tự người thân (in-memory; không có trường order trên server).
  void reorderRelatives(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _relatives.length) return;
    if (newIndex < 0 || newIndex > _relatives.length) return;
    if (oldIndex == newIndex) return;
    final moved = _relatives.removeAt(oldIndex);
    _relatives.insert(newIndex, moved);
    notifyListeners();
  }

  Future<void> _applyRelAvatarCache() async {
    final p = await SharedPreferences.getInstance();
    for (int i = 0; i < _relatives.length; i++) {
      final path = p.getString('rel_avatar_local_${_relatives[i].id}');
      if (path != null &&
          path.isNotEmpty &&
          _relatives[i].avatarLocalPath.isEmpty) {
        _relatives[i] = _relatives[i].copyWith(avatarLocalPath: path);
      }
    }
  }

  // --- CẢNH BÁO (alerts) ---

  /// Tải lại lịch sử cảnh báo từ server.
  Future<void> reloadAlerts() async {
    try {
      _alerts = await AlertsApiService.instance.list();
      _fillAlertNames();
      _alerts.sort((a, b) => b.time.compareTo(a.time));
      _recomputeStatus();
    } catch (e) {
      debugPrint('Lỗi tải alerts: $e');
    }
    notifyListeners();
  }

  /// Điền tên người thân cho alert (backend không trả elderlyName).
  void _fillAlertNames() {
    for (int i = 0; i < _alerts.length; i++) {
      if (_alerts[i].elderlyName.isEmpty) {
        _alerts[i] = _alerts[i].copyWith(
          elderlyName: _nameFor(_alerts[i].elderlyId),
        );
      }
    }
  }

  String _nameFor(int elderlyId) {
    final i = _relatives.indexWhere((e) => e.id == elderlyId);
    return i >= 0 ? _relatives[i].name : '';
  }

  /// Chèn/cập nhật alert trong bộ nhớ (từ Socket.IO hoặc sau khi POST manual).
  void upsertAlert(AlertModel alert) {
    final idx = _alerts.indexWhere((a) => a.id == alert.id);
    if (idx >= 0) {
      _alerts[idx] = alert;
    } else {
      _alerts.insert(0, alert);
    }
    _alerts.sort((a, b) => b.time.compareTo(a.time));
    if (alert.urgency == 'critical' && !alert.acknowledged) {
      _activeAlert = alert;
    } else if (_activeAlert?.id == alert.id && alert.acknowledged) {
      _activeAlert = null;
    }
    _recomputeStatus();
    notifyListeners();
  }

  /// Xác nhận alert (PATCH /api/alerts/:id/acknowledge).
  Future<void> acknowledgeAlert(String alertId) async {
    await AlertsApiService.instance.acknowledge(alertId);
    final idx = _alerts.indexWhere((a) => a.id == alertId);
    if (idx >= 0) {
      _alerts[idx] = _alerts[idx].copyWith(acknowledged: true, read: true);
    }
    if (_activeAlert?.id == alertId) _activeAlert = null;
    _recomputeStatus();
    notifyListeners();
  }

  /// Đóng màn cảnh báo khẩn cấp mà CHƯA xác nhận xử lý: chỉ gỡ cảnh báo khỏi màn hình đang bật
  /// (để không bị bật lại) và đánh dấu đã đọc. Cảnh báo vẫn "chưa xử lý": còn chấm đỏ trong Lịch sử,
  /// còn tính vào số trên tab Lịch sử và vẫn làm người thân ở trạng thái khẩn cấp.
  /// Muốn xử lý xong thì dùng [acknowledgeAlert].
  void dismissAlert(String alertId) {
    if (_activeAlert?.id == alertId) _activeAlert = null;
    final idx = _alerts.indexWhere((a) => a.id == alertId);
    if (idx >= 0 && !_alerts[idx].read) {
      _alerts[idx] = _alerts[idx].copyWith(read: true);
      // Báo server đã đọc; lỗi mạng thì bỏ qua (lần tải lại sẽ đồng bộ).
      AlertsApiService.instance.markRead(alertId).catchError((_) {});
    }
    notifyListeners();
  }

  /// Đánh dấu toàn bộ alert đã đọc (POST /api/alerts/mark-all-read).
  Future<void> markAllAlertsRead() async {
    await AlertsApiService.instance.markAllRead();
    for (int i = 0; i < _alerts.length; i++) {
      if (!_alerts[i].read) _alerts[i] = _alerts[i].copyWith(read: true);
    }
    notifyListeners();
  }

  /// Xác nhận toàn bộ alert chưa xử lý. Backend chưa có endpoint gộp nên gọi
  /// PATCH /api/alerts/:id/acknowledge cho từng alert. Trả về số alert lỗi.
  Future<int> acknowledgeAllAlerts() async {
    final pending = _alerts
        .where((a) => !a.acknowledged)
        .map((a) => a.id)
        .toList();
    if (pending.isEmpty) return 0;
    final results = await Future.wait(
      pending.map((id) async {
        try {
          await AlertsApiService.instance.acknowledge(id);
          return id;
        } catch (_) {
          return null;
        }
      }),
    );
    final done = results.whereType<String>().toSet();
    for (int i = 0; i < _alerts.length; i++) {
      if (done.contains(_alerts[i].id)) {
        _alerts[i] = _alerts[i].copyWith(acknowledged: true, read: true);
      }
    }
    if (_activeAlert != null && done.contains(_activeAlert!.id)) {
      _activeAlert = null;
    }
    _recomputeStatus();
    notifyListeners();
    return pending.length - done.length;
  }

  /// Kích hoạt SOS thủ công (POST /api/alerts type=sos).
  Future<void> triggerSOS(
    int elderlyId,
    String message,
    String urgency,
    double lat,
    double lng, {
    String? type,
  }) async {
    final alert = await AlertsApiService.instance.createManual(
      relativeId: elderlyId,
      message: message,
      urgency: urgency,
      type: type ?? 'sos',
      latitude: lat,
      longitude: lng,
    );
    upsertAlert(alert.copyWith(elderlyName: _nameFor(elderlyId)));
  }

  /// Thêm cảnh báo thủ công từ form (POST /api/alerts).
  Future<void> addAlert(AlertModel alert) async {
    final created = await AlertsApiService.instance.createManual(
      relativeId: alert.elderlyId,
      message: alert.message,
      urgency: alert.urgency,
      type: alert.type,
      locationName: alert.locationName.isNotEmpty ? alert.locationName : null,
      latitude: alert.latitude,
      longitude: alert.longitude,
    );
    upsertAlert(created.copyWith(elderlyName: _nameFor(alert.elderlyId)));
  }

  List<AlertModel> get sortedAlerts {
    final unacked = _alerts.where((a) => !a.acknowledged).toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    final acked = _alerts.where((a) => a.acknowledged).toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    return [...unacked, ...acked];
  }

  // --- RECOMPUTE trạng thái (safe/warning/critical) + isFallen từ alert thật ---

  void _recomputeStatus() {
    for (int i = 0; i < _relatives.length; i++) {
      final e = _relatives[i];
      final relAlerts = _alerts.where((a) => a.elderlyId == e.id).toList();
      // Chỉ SOS và té ngã chưa xác nhận mới là "Khẩn cấp". Cảnh báo rời nhà
      // (geofence) đã bỏ; các alert geofence cũ còn trong DB không tính nữa.
      final hasUnackedCritical = relAlerts.any(
        (a) => !a.acknowledged && (a.type == 'sos' || a.type == 'fall'),
      );
      final hasUnackedFall = relAlerts.any(
        (a) => a.type == 'fall' && !a.acknowledged,
      );
      String status;
      if (hasUnackedCritical) {
        status = 'critical';
      } else if ((e.heartRate > 0 && e.heartRate > 100) ||
          (e.spo2 > 0 && e.spo2 < 93)) {
        status = 'warning';
      } else {
        status = 'safe';
      }
      if (e.status != status || e.isFallen != hasUnackedFall) {
        _relatives[i] = e.copyWith(status: status, isFallen: hasUnackedFall);
      }
    }
  }
}
