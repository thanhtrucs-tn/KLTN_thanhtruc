const Joi = require('joi');

// Query của GET /api/facilities/nearby
//   lat, lng        : vị trí cần tìm quanh đó (bắt buộc)
//   radius          : bán kính mét (500 m - 10 km, mặc định 3 km)
//   emergencyOnly   : chỉ lấy cơ sở có cấp cứu
//   limit           : số kết quả trả về (1 - 20, mặc định 10)
const nearbyQuerySchema = Joi.object({
  lat: Joi.number().min(-90).max(90).required(),
  lng: Joi.number().min(-180).max(180).required(),
  radius: Joi.number().integer().min(500).max(10000).default(3000),
  emergencyOnly: Joi.boolean().default(false),
  limit: Joi.number().integer().min(1).max(20).default(10),
});

module.exports = { nearbyQuerySchema };
