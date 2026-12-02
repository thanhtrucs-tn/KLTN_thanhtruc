// API số đo sức khỏe theo thời gian. App hiện chưa gọi API này (màn Sức khỏe chỉ mô phỏng bước chân).
const { QueryTypes } = require('sequelize');
const { sequelize, Relative, Device } = require('../../models');
const thresholds = require('../../config/healthThresholds');
const AppError = require('../../utils/AppError');
const { success } = require('../../utils/response');
const health = require('./healthService');

const MAX_CUSTOM_DAYS = 92;
const MAX_ABNORMAL_READINGS = 500;

// Tổng, số lần đo, thấp, cao và số lần vượt ngưỡng của từng chỉ số.
// Ép về float8/int để node-pg trả số, không trả chuỗi (numeric).
const HR_ABN = health.abnormalSql('heartRate');
const SPO2_ABN = health.abnormalSql('spo2');
const TEMP_ABN = health.abnormalSql('temperature');
const AGGREGATES = `
  sum(heart_rate_bpm)::float8 AS hr_sum, count(heart_rate_bpm)::int AS hr_n,
  min(heart_rate_bpm)::float8 AS hr_min, max(heart_rate_bpm)::float8 AS hr_max,
  count(*) FILTER (WHERE ${HR_ABN})::int AS hr_abn,
  sum(spo2_percent)::float8 AS spo2_sum, count(spo2_percent)::int AS spo2_n,
  min(spo2_percent)::float8 AS spo2_min, max(spo2_percent)::float8 AS spo2_max,
  count(*) FILTER (WHERE ${SPO2_ABN})::int AS spo2_abn,
  sum(temperature_c)::float8 AS temp_sum, count(temperature_c)::int AS temp_n,
  min(temperature_c)::float8 AS temp_min, max(temperature_c)::float8 AS temp_max,
  count(*) FILTER (WHERE ${TEMP_ABN})::int AS temp_abn,
  count(*)::int AS samples`;

const IN_RANGE = `device_id = :deviceId AND "timestamp" >= CAST(:start AS timestamptz) AND "timestamp" < CAST(:end AS timestamptz)`;

// Số liệu theo từng giờ hoặc từng ngày (giờ địa phương); kỳ theo tuần gộp ngày thành tuần ở healthService
function queryGrouped(deviceId, range, tzOffset) {
  const byHour = range.granularity === 'hour';
  const unit = byHour ? 'hour' : 'day';
  const format = byHour ? 'YYYY-MM-DD"T"HH24' : 'YYYY-MM-DD';
  return sequelize.query(
    `SELECT to_char(date_trunc('${unit}', ("timestamp" AT TIME ZONE 'UTC') + make_interval(mins => :tzOffset)), '${format}') AS k,
            ${AGGREGATES}
       FROM device_statuses
      WHERE ${IN_RANGE}
      GROUP BY k`,
    { replacements: { deviceId, start: new Date(range.start), end: new Date(range.end), tzOffset }, type: QueryTypes.SELECT },
  );
}

// Trung bình + số lần vượt ngưỡng cả kỳ
async function querySummary(deviceId, start, end) {
  const [row] = await sequelize.query(
    `SELECT ${AGGREGATES} FROM device_statuses WHERE ${IN_RANGE}`,
    { replacements: { deviceId, start: new Date(start), end: new Date(end) }, type: QueryTypes.SELECT },
  );
  return row;
}

// Các lần đo có chỉ số vượt ngưỡng, mới nhất trước
function queryAbnormalReadings(deviceId, start, end, metric) {
  const conditions = { heartRate: HR_ABN, spo2: SPO2_ABN, temperature: TEMP_ABN };
  const where = metric === 'all' ? Object.values(conditions).join(' OR ') : conditions[metric];
  return sequelize.query(
    `SELECT "timestamp", heart_rate_bpm, spo2_percent, temperature_c
       FROM device_statuses
      WHERE ${IN_RANGE} AND (${where})
      ORDER BY "timestamp" DESC, id DESC
      LIMIT ${MAX_ABNORMAL_READINGS}`,
    { replacements: { deviceId, start: new Date(start), end: new Date(end) }, type: QueryTypes.SELECT },
  );
}

// GET /api/relatives/:id/health?period=thisWeek&metric=all&onlyAbnormal=false&compare=false&tzOffset=420
// Bảng theo dõi sức khỏe của một người già:
//   rows             : số liệu theo giờ (kỳ 1–2 ngày) / ngày (kỳ cỡ tuần) / tuần (kỳ cỡ tháng), mới nhất trước
//   summary          : trung bình + số lần vượt ngưỡng của kỳ này (và kỳ trước khi compare=true)
//   abnormalReadings : từng lần vượt ngưỡng (khi onlyAbnormal=true), lọc theo metric
async function getHealth(req, res, next) {
  try {
    const { period, from, to, date, tzOffset, compare, onlyAbnormal, metric } = req.query;

    // Chỉ chủ tài khoản của người già mới xem được
    const relative = await Relative.findOne({ where: { id: req.params.id, userId: req.user.id } });
    if (!relative) {
      throw new AppError('Không tìm thấy người thân', 404);
    }

    if (period === 'custom') {
      if (to < from) throw new AppError('Ngày kết thúc phải sau ngày bắt đầu', 400);
      const days = Math.round((Date.parse(to) - Date.parse(from)) / health.DAY_MS) + 1;
      if (days > MAX_CUSTOM_DAYS) throw new AppError(`Chỉ xem được tối đa ${MAX_CUSTOM_DAYS} ngày một lần`, 400);
    }

    const range = health.computeRange({ period, from, to, date, tzOffset });

    // Lịch sử đo lấy theo thiết bị đang ghép với người già này
    const device = await Device.findOne({ where: { relativeId: relative.id } });

    const [grouped, current, previous, readings] = device
      ? await Promise.all([
        queryGrouped(device.id, range, tzOffset),
        querySummary(device.id, range.start, range.end),
        compare ? querySummary(device.id, range.prevStart, range.prevEnd) : null,
        onlyAbnormal ? queryAbnormalReadings(device.id, range.start, range.end, metric) : [],
      ])
      : [[], null, null, []];

    return success(res, {
      period,
      granularity: range.granularity,
      from: range.from,
      to: range.to,
      label: range.label,
      previous: compare ? { from: range.previousFrom, to: range.previousTo, label: range.previousLabel } : null,
      hasDevice: Boolean(device),
      thresholds,
      summary: {
        current: health.buildSummary(current),
        previous: compare ? health.buildSummary(previous) : null,
      },
      rows: health.buildRows(grouped, range, tzOffset),
      abnormalReadings: health.expandAbnormal(readings, metric),
    }, 'Theo dõi sức khỏe');
  } catch (err) {
    next(err);
  }
}

module.exports = { getHealth };
