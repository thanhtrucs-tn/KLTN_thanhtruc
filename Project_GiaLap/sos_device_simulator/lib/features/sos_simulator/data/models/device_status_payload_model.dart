/// Payload sent when the simulated device reports its online/offline state.
///
/// Mirrors the backend `POST /api/device/status` Joi schema: `deviceId`,
/// `timestamp`, `batteryPercent` are required; `elderlyId` and `isOnline` are
/// optional. Heart rate is intentionally not sent: the phone has no heart-rate
/// sensor, so the backend stores it as null. Only schema-defined fields are
/// emitted so the backend validator does not reject unknown keys.
class DeviceStatusPayloadModel {
  final String deviceId;
  final String elderlyId;
  final String timestamp;
  final int batteryPercent;
  final bool isOnline;

  const DeviceStatusPayloadModel({
    required this.deviceId,
    required this.elderlyId,
    required this.timestamp,
    required this.batteryPercent,
    required this.isOnline,
  });

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'elderlyId': elderlyId,
        'timestamp': timestamp,
        'batteryPercent': batteryPercent,
        'isOnline': isOnline,
      };

  factory DeviceStatusPayloadModel.fromJson(Map<String, dynamic> json) {
    return DeviceStatusPayloadModel(
      deviceId: json['deviceId'] as String,
      elderlyId: json['elderlyId'] as String,
      timestamp: json['timestamp'] as String,
      batteryPercent: json['batteryPercent'] as int,
      isOnline: json['isOnline'] as bool,
    );
  }
}