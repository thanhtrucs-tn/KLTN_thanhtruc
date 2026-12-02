const Joi = require('joi');

// Query khi lấy danh sách, GET /api/alerts?limit=50&offset=0
const listAlertSchema = Joi.object({
  limit: Joi.number().integer().min(1).max(500).default(100),
  offset: Joi.number().integer().min(0).default(0),
});

// Body khi tạo cảnh báo thủ công, POST /api/alerts (alerts_api_service.dart → createManual)
const createAlertSchema = Joi.object({
  message: Joi.string().trim().max(500).required(),
  type: Joi.string().valid('sos', 'fall', 'vital', 'geofence', 'manual').default('manual'),
  urgency: Joi.string().valid('critical', 'warning').default('warning'),
  relativeId: Joi.number().integer().positive().allow(null),
  locationName: Joi.string().trim().max(255).allow('', null),
  latitude: Joi.number().min(-90).max(90).allow(null),
  longitude: Joi.number().min(-180).max(180).allow(null),
  // Không gửi thì controller dùng giờ hiện tại
  timestamp: Joi.date().iso(),
});

module.exports = { listAlertSchema, createAlertSchema };
