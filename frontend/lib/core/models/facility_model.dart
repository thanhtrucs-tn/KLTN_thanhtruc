/// Một bệnh viện / trạm y tế gần vị trí SOS.
///
/// Backend trả về object phẳng từ `facilityService.findNearby()`:
/// id, name, type, hasEmergency, latitude, longitude, address, phone,
/// openingHours, distanceMeters, etaMinutes.
class FacilityModel {
  final String id;
  final String name;
  final String type; // 'hospital' | 'clinic'
  final bool hasEmergency;
  final double latitude;
  final double longitude;
  final String address;
  final String phone;
  final String openingHours;
  final int distanceMeters;
  final int etaMinutes;

  const FacilityModel({
    required this.id,
    required this.name,
    required this.type,
    required this.hasEmergency,
    required this.latitude,
    required this.longitude,
    this.address = '',
    this.phone = '',
    this.openingHours = '',
    required this.distanceMeters,
    required this.etaMinutes,
  });

  bool get isHospital => type == 'hospital';

  factory FacilityModel.fromJson(Map<String, dynamic> json) {
    return FacilityModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? 'clinic').toString(),
      hasEmergency: json['hasEmergency'] == true,
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      address: (json['address'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      openingHours: (json['openingHours'] ?? '').toString(),
      distanceMeters: _toInt(json['distanceMeters']),
      etaMinutes: _toInt(json['etaMinutes']),
    );
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic v) {
    if (v is num) return v.round();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }
}
