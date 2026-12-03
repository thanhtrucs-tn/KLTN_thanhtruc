const Joi = require('joi');

// Một liên hệ khẩn cấp
const contactSchema = Joi.object({
  name: Joi.string().trim().max(100).required(),
  phone: Joi.string().trim().max(20).required(),
  relationship: Joi.string().trim().max(50).allow('', null),
});

// Body khi tạo người già, POST /api/relatives
// Các field app Flutter gửi lên (relatives_api_service.dart → _toPayload).
// Mã thiết bị có thể nằm ở deviceElderlyId hoặc wearableDevice (app gửi cả hai, giống nhau).
const createRelativeSchema = Joi.object({
  name: Joi.string().trim().max(255).required(),
  avatar: Joi.string().trim().max(255).allow('', null),
  age: Joi.number().integer().min(0).max(150).allow(null),
  address: Joi.string().trim().max(255).allow('', null),
  safeZoneRadius: Joi.number().min(0).max(100000).allow(null),
  safeZoneLat: Joi.number().min(-90).max(90).allow(null),
  safeZoneLng: Joi.number().min(-180).max(180).allow(null),
  deviceElderlyId: Joi.string().trim().max(100).allow('', null),
  wearableDevice: Joi.string().trim().max(100).allow('', null),
  contacts: Joi.array().items(contactSchema),
});

// Body khi sửa người già, PUT /api/relatives/:id
// Giống tạo mới nhưng name không bắt buộc (app có lúc chỉ gửi { contacts: [...] }).
const updateRelativeSchema = createRelativeSchema.keys({
  name: Joi.string().trim().max(255),
});

// Body bật/tắt còi từ xa, POST /api/relatives/:id/siren
const sirenSchema = Joi.object({
  on: Joi.boolean().required(),
});

module.exports = { contactSchema, createRelativeSchema, updateRelativeSchema, sirenSchema };
