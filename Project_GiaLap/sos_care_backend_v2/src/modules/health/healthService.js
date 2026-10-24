const thresholds = require('../../config/healthThresholds');

// Phần tính toán thuần (không đụng DB) của màn "Theo dõi sức khỏe", tách riêng để unit test được.
// Mọi ngày ở đây là ngày theo giờ địa phương của người dùng, viết dạng 'YYYY-MM-DD'.

const DAY_MS = 24 * 60 * 60 * 1000;
const METRICS = ['heartRate', 'spo2', 'temperature'];

// ---- Ngày địa phương ('YYYY-MM-DD') ----

function parseDate(text) {
  const [y, m, d] = text.split('-').map(Number);
  return { y, m, d };
}

const fromUtcParts = (y, m, d) => new Date(Date.UTC(y, m - 1, d)).toISOString().slice(0, 10);

function addDays(text, n) {
  const { y, m, d } = parseDate(text);
  return fromUtcParts(y, m, d + n);
}

// Thứ trong tuần: 0 = Thứ hai ... 6 = Chủ nhật
function weekdayMon0(text) {
  const { y, m, d } = parseDate(text);
  return (new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7;
}

const firstOfMonth = (text, monthOffset = 0) => {
  const { y, m } = parseDate(text);
  return fromUtcParts(y, m + monthOffset, 1);
};

const daysBetween = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / DAY_MS);

// Mốc UTC (ms) của 0 giờ một ngày địa phương (lệch tzOffset phút so với UTC)
const localMidnight = (text, tzOffset) => Date.parse(`${text}T00:00:00Z`) - tzOffset * 60000;

const localDateOf = (ms, tzOffset) => new Date(ms + tzOffset * 60000).toISOString().slice(0, 10);

// ---- Nhãn kỳ (tiếng Việt, hiện trên tiêu đề cột bảng so sánh) ----

function fmtDay(text, refYear) {
  const { y, m, d } = parseDate(text);
  const base = `${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}`;
  return y === refYear ? base : `${base}/${y}`;
}

function rangeLabel(start, endExclusive, refYear) {
  const last = addDays(endExclusive, -1);
  return start === last ? fmtDay(start, refYear) : `${fmtDay(start, refYear)} – ${fmtDay(last, refYear)}`;
}

function monthLabel(text, refYear) {
  const { y, m } = parseDate(text);
  return y === refYear ? `Tháng ${m}` : `Tháng ${m}/${y}`;
}

// Kỳ ngắn thì bảng theo giờ, kỳ cỡ tuần theo ngày, kỳ cỡ tháng theo tuần
function granularityOf(days) {
  if (days <= 2) return 'hour';
  if (days <= 10) return 'day';
  return 'week';
}

// Khoảng thời gian của kỳ đang xem và kỳ trước để so sánh.
//   today, yesterday   : một ngày; kỳ trước là ngày liền trước
//   last7              : 7 ngày kết thúc hôm nay; kỳ trước 7 ngày liền trước
//   thisWeek           : thứ hai → chủ nhật tuần này; kỳ trước tuần trước
//   thisMonth/lastMonth: cả tháng; kỳ trước tháng liền trước
//   custom             : from → to (tính cả 2 ngày); kỳ trước cùng số ngày liền trước
// Ngày kết thúc (end) là ngày đầu tiên KHÔNG thuộc kỳ.
function computeRange({ period, from, to, date, tzOffset, now = Date.now() }) {
  const today = date || localDateOf(now, tzOffset);
  const refYear = parseDate(today).y;
  let start;
  let end;
  let prevStart;
  let prevEnd;
  let label;
  let prevLabel;

  switch (period) {
    case 'today':
    case 'yesterday': {
      start = period === 'today' ? today : addDays(today, -1);
      end = addDays(start, 1);
      prevStart = addDays(start, -1);
      prevEnd = start;
      label = period === 'today' ? 'Hôm nay' : 'Hôm qua';
      prevLabel = period === 'today' ? 'Hôm qua' : fmtDay(prevStart, refYear);
      break;
    }
    case 'thisWeek': {
      start = addDays(today, -weekdayMon0(today));
      end = addDays(start, 7);
      prevStart = addDays(start, -7);
      prevEnd = start;
      break;
    }
    case 'thisMonth':
    case 'lastMonth': {
      const offset = period === 'thisMonth' ? 0 : -1;
      start = firstOfMonth(today, offset);
      end = firstOfMonth(today, offset + 1);
      prevStart = firstOfMonth(today, offset - 1);
      prevEnd = start;
      label = monthLabel(start, refYear);
      prevLabel = monthLabel(prevStart, refYear);
      break;
    }
    case 'custom': {
      start = from;
      end = addDays(to, 1);
      const days = daysBetween(start, end);
      prevStart = addDays(start, -days);
      prevEnd = start;
      break;
    }
    default: {
      // last7
      start = addDays(today, -6);
      end = addDays(today, 1);
      prevStart = addDays(start, -7);
      prevEnd = start;
    }
  }

  return {
    from: start,
    to: addDays(end, -1),
    previousFrom: prevStart,
    previousTo: addDays(prevEnd, -1),
    label: label || rangeLabel(start, end, refYear),
    previousLabel: prevLabel || rangeLabel(prevStart, prevEnd, refYear),
    granularity: granularityOf(daysBetween(start, end)),
    start: localMidnight(start, tzOffset),
    end: localMidnight(end, tzOffset),
    prevStart: localMidnight(prevStart, tzOffset),
    prevEnd: localMidnight(prevEnd, tzOffset),
  };
}

// ---- Ngưỡng ----

// Một giá trị đo có vượt ngưỡng không
function isAbnormalValue(metric, value) {
  if (value == null) return false;
  const t = thresholds[metric];
  if (t.low != null && value < t.low) return true;
  if (t.high != null) return t.highInclusive ? value >= t.high : value > t.high;
  return false;
}

// Điều kiện SQL "vượt ngưỡng" cho từng chỉ số, sinh từ healthThresholds (số lấy từ file cấu hình, không từ người dùng)
const COLUMNS = { heartRate: 'heart_rate_bpm', spo2: 'spo2_percent', temperature: 'temperature_c' };
function abnormalSql(metric) {
  const t = thresholds[metric];
  const col = COLUMNS[metric];
  const parts = [];
  if (t.low != null) parts.push(`${col} < ${Number(t.low)}`);
  if (t.high != null) parts.push(`${col} ${t.highInclusive ? '>=' : '>'} ${Number(t.high)}`);
  return `(${parts.join(' OR ')})`;
}

// ---- Gộp số liệu ----

const round = (v, digits) => (v == null ? null : Math.round(v * 10 ** digits) / 10 ** digits);
const DIGITS = { heartRate: 0, spo2: 0, temperature: 1 };
const PREFIX = { heartRate: 'hr', spo2: 'spo2', temperature: 'temp' };

// Dòng SQL (tổng, số lần đo, thấp, cao của từng chỉ số) → số liệu đã làm tròn để trả cho app
function toStats(acc) {
  const out = { samples: acc.samples };
  for (const m of METRICS) {
    const p = PREFIX[m];
    out[m] = acc[`${p}_n`] > 0
      ? { avg: round(acc[`${p}_sum`] / acc[`${p}_n`], DIGITS[m]), min: round(acc[`${p}_min`], DIGITS[m]), max: round(acc[`${p}_max`], DIGITS[m]) }
      : null;
  }
  // Số lần vượt ngưỡng: mỗi chỉ số vượt ở một lần đo tính là 1 lần (khớp với danh sách từng lần vượt ngưỡng)
  const byMetric = Object.fromEntries(METRICS.map((m) => [m, Number(acc[`${PREFIX[m]}_abn`] || 0)]));
  out.abnormal = { total: METRICS.reduce((s, m) => s + byMetric[m], 0), ...byMetric };
  return out;
}

// Cộng dồn nhiều dòng SQL (vd. các ngày trong một tuần)
function mergeRows(rows) {
  const acc = { samples: 0 };
  for (const r of rows) {
    acc.samples += Number(r.samples);
    for (const m of METRICS) {
      const p = PREFIX[m];
      acc[`${p}_sum`] = (acc[`${p}_sum`] || 0) + Number(r[`${p}_sum`] || 0);
      acc[`${p}_n`] = (acc[`${p}_n`] || 0) + Number(r[`${p}_n`] || 0);
      acc[`${p}_abn`] = (acc[`${p}_abn`] || 0) + Number(r[`${p}_abn`] || 0);
      for (const [k, pick] of [['min', Math.min], ['max', Math.max]]) {
        const v = r[`${p}_${k}`];
        if (v != null) acc[`${p}_${k}`] = acc[`${p}_${k}`] == null ? Number(v) : pick(acc[`${p}_${k}`], Number(v));
      }
    }
  }
  return acc;
}

// Dòng SQL theo giờ ('YYYY-MM-DDTHH') hoặc theo ngày ('YYYY-MM-DD') → các dòng của bảng chính, mới nhất trước.
// Kỳ theo tuần: gộp các ngày vào tuần (thứ hai → chủ nhật), tuần đầu/cuối bị cắt theo kỳ.
function buildRows(sqlRows, range, tzOffset) {
  const groups = new Map();
  for (const r of sqlRows) {
    let key = r.k;
    if (range.granularity === 'week') {
      const monday = addDays(r.k, -weekdayMon0(r.k));
      key = monday < range.from ? range.from : monday;
    }
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(r);
  }

  const lastDayExclusive = addDays(range.to, 1);
  return [...groups.entries()]
    .sort(([a], [b]) => (a < b ? 1 : -1))
    .map(([key, rows]) => {
      let start;
      let end;
      if (range.granularity === 'hour') {
        const [day, hour] = key.split('T');
        start = localMidnight(day, tzOffset) + Number(hour) * 3600000;
        end = start + 3600000;
      } else if (range.granularity === 'day') {
        start = localMidnight(key, tzOffset);
        end = start + DAY_MS;
      } else {
        const weekEnd = addDays(key, 7 - weekdayMon0(key));
        start = localMidnight(key, tzOffset);
        end = localMidnight(weekEnd < lastDayExclusive ? weekEnd : lastDayExclusive, tzOffset);
      }
      return { start: new Date(start).toISOString(), end: new Date(end).toISOString(), ...toStats(mergeRows(rows)) };
    });
}

// Trung bình + số lần vượt ngưỡng cả kỳ (dòng SQL không GROUP BY)
function buildSummary(row) {
  const s = toStats(mergeRows(row && Number(row.samples) > 0 ? [row] : []));
  return {
    heartRate: s.heartRate ? s.heartRate.avg : null,
    spo2: s.spo2 ? s.spo2.avg : null,
    temperature: s.temperature ? s.temperature.avg : null,
    abnormal: s.abnormal,
  };
}

// Các lần đo có ít nhất một chỉ số vượt ngưỡng → mỗi chỉ số vượt là một dòng { timestamp, metric, value }
function expandAbnormal(readings, metricFilter) {
  const out = [];
  for (const r of readings) {
    for (const m of METRICS) {
      if (metricFilter !== 'all' && metricFilter !== m) continue;
      const value = r[COLUMNS[m]];
      if (isAbnormalValue(m, value)) {
        out.push({ timestamp: new Date(r.timestamp).toISOString(), metric: m, value: round(Number(value), DIGITS[m]) });
      }
    }
  }
  return out;
}

module.exports = {
  DAY_MS,
  METRICS,
  computeRange,
  isAbnormalValue,
  abnormalSql,
  buildRows,
  buildSummary,
  expandAbnormal,
  addDays,
};
