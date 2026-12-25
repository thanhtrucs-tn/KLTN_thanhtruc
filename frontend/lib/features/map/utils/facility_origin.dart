import 'package:latlong2/latlong.dart';

import '../../../core/models/alert_model.dart';
import '../../../core/models/elderly_model.dart';

/// Điểm gốc dùng để tìm cơ sở y tế gần nhất đến từ đâu.
enum FacilityOriginSource { incident, lastKnown, home, none }

/// Chọn điểm gốc để tìm cơ sở y tế cho một cảnh báo.
///
/// Thiết bị trong nhà thường chưa bắt được GPS nên SOS đến với tọa độ (0, 0).
/// Khi đó dùng vị trí cuối cùng đã biết, rồi tới nhà, để người chăm sóc vẫn có
/// gợi ý ngay. UI phải ghi rõ nguồn ([subtitleKey]) vì đây không phải vị trí SOS.
class FacilityOrigin {
  final FacilityOriginSource source;
  final LatLng? point;

  const FacilityOrigin._(this.source, this.point);

  factory FacilityOrigin.of(AlertModel alert, ElderlyModel? elderly) {
    if (alert.hasLocation) {
      return FacilityOrigin._(
        FacilityOriginSource.incident,
        LatLng(alert.latitude, alert.longitude),
      );
    }
    if (elderly != null && elderly.hasLocation) {
      return FacilityOrigin._(
        FacilityOriginSource.lastKnown,
        LatLng(elderly.latitude, elderly.longitude),
      );
    }
    if (elderly != null && elderly.hasHome) {
      return FacilityOrigin._(
        FacilityOriginSource.home,
        LatLng(elderly.safeZoneLat, elderly.safeZoneLng),
      );
    }
    return const FacilityOrigin._(FacilityOriginSource.none, null);
  }

  /// Khóa chuỗi dịch ghi rõ khoảng cách được tính từ đâu.
  String get subtitleKey => switch (source) {
    FacilityOriginSource.incident => 'mapFacilitiesSubtitle',
    FacilityOriginSource.lastKnown => 'mapFacilitiesFromLastKnown',
    FacilityOriginSource.home => 'mapFacilitiesFromHome',
    FacilityOriginSource.none => 'mapFacilitiesNoGps',
  };
}
