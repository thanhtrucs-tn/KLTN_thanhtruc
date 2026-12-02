import 'api_client.dart';
import '../../core/models/facility_model.dart';

/// Gọi endpoint /api/facilities/nearby để lấy bệnh viện / trạm y tế gần một tọa độ.
///
/// Backend đã cache kết quả Overpass 24 giờ; service này thêm cache ngắn 5 phút
/// theo vị trí + bán kính để tránh gọi lặp khi mở lại bản đồ SOS.
class FacilitiesApiService {
  FacilitiesApiService._();
  static final FacilitiesApiService instance = FacilitiesApiService._();

  static const _cacheTtl = Duration(minutes: 5);
  final Map<String, _CachedFacilities> _cache = {};

  Future<List<FacilityModel>> nearby({
    required double latitude,
    required double longitude,
    int radius = 3000,
    bool emergencyOnly = false,
    int limit = 10,
    bool forceRefresh = false,
  }) async {
    final key =
        '${latitude.toStringAsFixed(4)},${longitude.toStringAsFixed(4)},'
        '$radius,$emergencyOnly,$limit';
    final cached = _cache[key];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.at) < _cacheTtl) {
      return cached.items;
    }

    final data = await ApiClient.instance.get(
      '/api/facilities/nearby',
      query: {
        'lat': latitude.toString(),
        'lng': longitude.toString(),
        'radius': radius.toString(),
        'emergencyOnly': emergencyOnly.toString(),
        'limit': limit.toString(),
      },
    );

    final list = (data as List?) ?? const [];
    final items = list
        .whereType<Map<String, dynamic>>()
        .map(FacilityModel.fromJson)
        .toList();

    _cache[key] = _CachedFacilities(DateTime.now(), items);
    return items;
  }
}

class _CachedFacilities {
  final DateTime at;
  final List<FacilityModel> items;
  _CachedFacilities(this.at, this.items);
}
