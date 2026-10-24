const { Device, Relative, Alert } = require('../../models');

// Các hàm dùng chung cho 5 route nhận dữ liệu từ thiết bị
// (/api/sos, /api/events, /api/location, /api/device/status, /api/device/battery).
// Viết ở đây một lần thay vì lặp lại trong 5 hàm controller.

// Loại sự kiện thiết bị gửi lên → cảnh báo hiển thị trong app (giữ nguyên từ bản cũ)
const EVENT_ALERT_MAP = {
  FALL_DETECTED: { type: 'fall', urgency: 'critical', socketEvent: 'event:fall', message: 'Phát hiện té ngã' },
  HEART_RATE_ALERT: { type: 'vital', urgency: 'warning', socketEvent: 'event:heart_rate', message: 'Nhịp tim bất thường' },
  SPO2_ALERT: { type: 'vital', urgency: 'warning', socketEvent: 'event:heart_rate', message: 'SpO2 bất thường' },
};

// Tìm thiết bị theo mã; chưa có thì tạo mới (chưa ghép với người già nào).
// deviceCode = req.body.elderlyId || req.body.deviceId
async function findOrCreateDevice(deviceCode) {
  const [device] = await Device.findOrCreate({ where: { deviceCode } });
  return device;
}

// Cập nhật lần cuối thiết bị gửi dữ liệu.
// Chỉ dời mốc về phía trước: gói tin đến trễ (timestamp cũ) không được làm lastSeenAt lùi lại.
async function touchLastSeen(device, timestamp) {
  const seenAt = timestamp ? new Date(timestamp) : new Date();
  if (!device.lastSeenAt || seenAt > device.lastSeenAt) {
    await device.update({ lastSeenAt: seenAt });
  }
}

// Tìm người già đang đeo thiết bị và tài khoản đang theo dõi người đó.
// Trả về { relative, userId }, hoặc null nếu thiết bị chưa ghép.
async function findOwner(device) {
  if (!device.relativeId) return null;
  const relative = await Relative.findByPk(device.relativeId);
  if (!relative) return null;
  return { relative, userId: relative.userId };
}

// Tạo một cảnh báo cho tài khoản đang theo dõi người già.
// Dùng cho SOS và sự kiện (té ngã, nhịp tim, SpO2).
// message có kèm tên người già để app hiện rõ cảnh báo của ai.
async function createAlertFromDevice({ device, owner, type, urgency, message, latitude, longitude, timestamp }) {
  return Alert.create({
    userId: owner.userId,
    relativeId: owner.relative.id,
    deviceId: device.id,
    type,
    urgency,
    message: `${message}: ${owner.relative.name}`,
    latitude,
    longitude,
    timestamp,
  });
}

module.exports = {
  EVENT_ALERT_MAP,
  findOrCreateDevice,
  touchLastSeen,
  findOwner,
  createAlertFromDevice,
};
