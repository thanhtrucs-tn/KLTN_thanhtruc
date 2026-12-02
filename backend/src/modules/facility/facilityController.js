const facilityService = require('./facilityService');
const { success } = require('../../utils/response');

// GET /api/facilities/nearby
// Trả về danh sách bệnh viện / trạm y tế gần một tọa độ, gần nhất đứng đầu.
// Dữ liệu lấy từ OpenStreetMap (Overpass) và được facilityService cache 24 giờ.
async function nearby(req, res, next) {
  try {
    const { lat, lng, radius, emergencyOnly, limit } = req.query;

    const items = await facilityService.findNearby({
      lat,
      lng,
      radius,
      emergencyOnly,
    });

    const data = items.slice(0, limit);
    return success(
      res,
      data,
      'Lấy danh sách cơ sở y tế thành công',
      200,
      { radius, count: data.length },
    );
  } catch (err) {
    next(err);
  }
}

module.exports = { nearby };
