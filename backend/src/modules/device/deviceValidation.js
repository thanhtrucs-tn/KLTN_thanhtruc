const Joi = require('joi');

// Các field mọi request từ thiết bị đều có (thiết bị gửi lên)
//   deviceId   chuỗi, ví dụ "SOS-DEVICE-001"
//   elderlyId  chuỗi, ví dụ "ELDERLY-001". Đây chính là deviceCode trong bảng devices
//   timestamp  ngày giờ ISO lúc thiết bị đo
const base = {
  deviceId: Joi.string().trim().max(100).required(),
  elderlyId: Joi.string().trim().max(100),
  timestamp: Joi.date().iso().required(),
};

const latitude = Joi.number().min(-90).max(90).required();
const longitude = Joi.number().min(-180).max(180).required();

// POST /api/sos
const sosSchema = Joi.object({
  ...base,
  latitude,
  longitude,
  type: Joi.string().valid('SOS').default('SOS'),
});

// POST /api/events
const eventSchema = Joi.object({
  ...base,
  latitude,
  longitude,
  type: Joi.string().valid('FALL_DETECTED', 'HEART_RATE_ALERT', 'SPO2_ALERT').required(),
});

// POST /api/location
const locationSchema = Joi.object({
  ...base,
  latitude,
  longitude,
});

// POST /api/device/status
const statusSchema = Joi.object({
  ...base,
  batteryPercent: Joi.number().integer().min(0).max(100).required(),
  heartRateBpm: Joi.number().integer().min(30).max(220).allow(null),
  // Thiếu field này trong schema thì SpO2 bị loại bỏ, không được lưu
  spo2Percent: Joi.number().integer().min(0).max(100).allow(null),
  // Nhiệt độ cơ thể °C, làm tròn 1 chữ số thập phân. Không có cảm biến thì bỏ trống.
  temperatureC: Joi.number().min(30).max(45).precision(1).allow(null),
  isOnline: Joi.boolean(),
});

// POST /api/device/battery
const batterySchema = Joi.object({
  ...base,
  batteryPercent: Joi.number().integer().min(0).max(100).required(),
});

module.exports = { sosSchema, eventSchema, locationSchema, statusSchema, batterySchema };
