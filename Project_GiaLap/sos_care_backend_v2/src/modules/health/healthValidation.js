const Joi = require('joi');

const dateText = Joi.string().pattern(/^\d{4}-\d{2}-\d{2}$/).message('"{#label}" phải có dạng YYYY-MM-DD');

// Query của GET /api/relatives/:id/health
//   period       : today | yesterday | last7 (7 ngày qua) | thisWeek | thisMonth | lastMonth | custom (from → to)
//   from, to     : bắt buộc khi period=custom, tối đa 92 ngày
//   date         : coi ngày này là "hôm nay" (mặc định hôm nay theo giờ của app; dùng cho test)
//   tzOffset     : số phút lệch UTC của máy người dùng (Việt Nam = 420), để chia giờ/ngày đúng giờ địa phương
//   metric       : all | heartRate | spo2 | temperature (lọc danh sách từng lần vượt ngưỡng)
//   compare      : có tính kỳ trước để so sánh không
//   onlyAbnormal : trả danh sách từng lần vượt ngưỡng
const healthQuerySchema = Joi.object({
  period: Joi.string().valid('today', 'yesterday', 'last7', 'thisWeek', 'thisMonth', 'lastMonth', 'custom').default('thisWeek'),
  from: dateText.when('period', { is: 'custom', then: Joi.required() }),
  to: dateText.when('period', { is: 'custom', then: Joi.required() }),
  date: dateText,
  tzOffset: Joi.number().integer().min(-720).max(840).default(420),
  metric: Joi.string().valid('all', 'heartRate', 'spo2', 'temperature').default('all'),
  compare: Joi.boolean().default(false),
  onlyAbnormal: Joi.boolean().default(false),
});

module.exports = { healthQuerySchema };
