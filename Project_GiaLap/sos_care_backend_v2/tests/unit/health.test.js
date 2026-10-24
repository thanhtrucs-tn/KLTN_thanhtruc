// Unit test cho phần tính toán của màn "Theo dõi sức khỏe" (không cần DB).
// Chạy: npm run test:unit
const { test } = require('node:test');
const assert = require('node:assert');
const health = require('../../src/modules/health/healthService');
const thresholds = require('../../src/config/healthThresholds');

const VN = 420; // UTC+7
// 22/10/2026 là thứ năm
const range = (period, extra = {}) => health.computeRange({ period, date: '2026-10-22', tzOffset: VN, ...extra });

test('computeRange: hôm nay / hôm qua theo giờ, so với ngày liền trước', () => {
  const t = range('today');
  assert.deepStrictEqual([t.from, t.to, t.label, t.previousLabel, t.granularity], ['2026-10-22', '2026-10-22', 'Hôm nay', 'Hôm qua', 'hour']);
  // 0h ngày 22/10 giờ VN = 17h ngày 21/10 UTC
  assert.strictEqual(new Date(t.start).toISOString(), '2026-10-21T17:00:00.000Z');
  const y = range('yesterday');
  assert.deepStrictEqual([y.from, y.label, y.previousFrom, y.previousLabel], ['2026-10-21', 'Hôm qua', '2026-10-20', '20/10']);
});

test('computeRange: 7 ngày qua và tuần này (thứ hai → chủ nhật) theo ngày', () => {
  const l = range('last7');
  assert.deepStrictEqual([l.from, l.to, l.previousFrom, l.previousTo, l.granularity], ['2026-10-16', '2026-10-22', '2026-10-09', '2026-10-15', 'day']);
  const w = range('thisWeek');
  assert.deepStrictEqual([w.from, w.to, w.label, w.previousLabel], ['2026-10-19', '2026-10-25', '19/10 – 25/10', '12/10 – 18/10']);
});

test('computeRange: tháng này / tháng trước theo tuần, nhãn "Tháng n", qua năm thì kèm năm', () => {
  const m = range('thisMonth');
  assert.deepStrictEqual([m.from, m.to, m.label, m.previousLabel, m.granularity], ['2026-10-01', '2026-10-31', 'Tháng 10', 'Tháng 9', 'week']);
  const jan = health.computeRange({ period: 'lastMonth', date: '2026-01-15', tzOffset: VN });
  assert.deepStrictEqual([jan.from, jan.to, jan.label, jan.previousLabel], ['2025-12-01', '2025-12-31', 'Tháng 12/2025', 'Tháng 11/2025']);
});

test('computeRange: tùy chọn tính cả 2 đầu, kỳ trước cùng số ngày; chọn độ chi tiết theo độ dài', () => {
  const c = range('custom', { from: '2026-09-28', to: '2026-10-03' });
  assert.deepStrictEqual([c.previousFrom, c.previousTo, c.label, c.granularity], ['2026-09-22', '2026-09-27', '28/09 – 03/10', 'day']);
  assert.strictEqual(range('custom', { from: '2026-10-01', to: '2026-10-02' }).granularity, 'hour');
  assert.strictEqual(range('custom', { from: '2026-09-01', to: '2026-10-22' }).granularity, 'week');
});

test('computeRange: không truyền date thì lấy hôm nay theo giờ địa phương', () => {
  // 23h30 ngày 21/10 UTC = 6h30 ngày 22/10 giờ VN
  const r = health.computeRange({ period: 'today', tzOffset: VN, now: Date.parse('2026-10-21T23:30:00Z') });
  assert.strictEqual(r.from, '2026-10-22');
});

test('isAbnormalValue / abnormalSql: đúng ngưỡng trong healthThresholds', () => {
  assert.deepStrictEqual([50, 120, 121, 49].map((v) => health.isAbnormalValue('heartRate', v)), [false, false, true, true]);
  assert.deepStrictEqual([92, 91].map((v) => health.isAbnormalValue('spo2', v)), [false, true]);
  assert.deepStrictEqual([37.4, 37.5, null].map((v) => health.isAbnormalValue('temperature', v)), [false, true, false]);
  assert.strictEqual(health.abnormalSql('heartRate'), '(heart_rate_bpm < 50 OR heart_rate_bpm > 120)');
  assert.strictEqual(health.abnormalSql('temperature'), '(temperature_c >= 37.5)');
  assert.deepStrictEqual([thresholds.heartRate.low, thresholds.heartRate.high, thresholds.spo2.low, thresholds.temperature.high], [50, 120, 92, 37.5]);
});

const sqlRow = (k, hr, temp, abn = 0) => ({
  k, samples: 2,
  hr_sum: hr * 2, hr_n: 2, hr_min: hr - 5, hr_max: hr + 5, hr_abn: abn,
  spo2_sum: 194, spo2_n: 2, spo2_min: 96, spo2_max: 98, spo2_abn: 0,
  temp_sum: temp * 2, temp_n: 2, temp_min: temp - 0.1, temp_max: temp + 0.1, temp_abn: 0,
});

test('buildRows theo ngày: mới nhất trước, làm tròn, đếm số lần vượt ngưỡng', () => {
  const r = range('thisWeek');
  const rows = health.buildRows([sqlRow('2026-10-19', 70, 36.5), sqlRow('2026-10-20', 80.6, 36.64, 2)], r, VN);
  assert.deepStrictEqual(rows.map((x) => x.start), ['2026-10-19T17:00:00.000Z', '2026-10-18T17:00:00.000Z']);
  assert.deepStrictEqual(rows[0].heartRate, { avg: 81, min: 76, max: 86 });
  assert.strictEqual(rows[0].temperature.avg, 36.6);
  assert.deepStrictEqual(rows[0].abnormal, { total: 2, heartRate: 2, spo2: 0, temperature: 0 });
});

test('buildRows theo tuần: gộp ngày vào tuần thứ hai → chủ nhật, cắt theo đầu/cuối kỳ, TB có trọng số', () => {
  const r = range('thisMonth');
  // 01/10 (thứ năm) thuộc tuần đầu bị cắt 01/10–04/10; 05/10 và 06/10 thuộc tuần 05/10–11/10
  const rows = health.buildRows([sqlRow('2026-10-01', 60, 36.5), sqlRow('2026-10-05', 70, 36.5, 1), sqlRow('2026-10-06', 80, 36.7)], r, VN);
  assert.strictEqual(rows.length, 2);
  assert.strictEqual(rows[0].start, '2026-10-04T17:00:00.000Z'); // 05/10 giờ VN
  assert.strictEqual(rows[0].end, '2026-10-11T17:00:00.000Z'); // hết 11/10
  assert.deepStrictEqual(rows[0].heartRate, { avg: 75, min: 65, max: 85 });
  assert.strictEqual(rows[0].samples, 4);
  assert.strictEqual(rows[0].abnormal.total, 1);
  assert.strictEqual(rows[1].start, '2026-09-30T17:00:00.000Z'); // 01/10
  assert.strictEqual(rows[1].end, '2026-10-04T17:00:00.000Z'); // hết 04/10
});

test('buildRows theo giờ', () => {
  const rows = health.buildRows([sqlRow('2026-10-21T08', 72, 36.5)], range('yesterday'), VN);
  assert.strictEqual(rows[0].start, '2026-10-21T01:00:00.000Z'); // 8h giờ VN
  assert.strictEqual(new Date(rows[0].end) - new Date(rows[0].start), 3600000);
});

test('buildSummary: không có số đo thì trả null, số lần vượt ngưỡng = 0', () => {
  assert.deepStrictEqual(health.buildSummary(null), {
    heartRate: null, spo2: null, temperature: null, abnormal: { total: 0, heartRate: 0, spo2: 0, temperature: 0 },
  });
});

test('expandAbnormal: mỗi chỉ số vượt ngưỡng là một dòng, lọc theo chỉ số', () => {
  const readings = [{ timestamp: '2026-09-24T09:10:00Z', heart_rate_bpm: 123, spo2_percent: 91, temperature_c: 36.6 }];
  assert.deepStrictEqual(health.expandAbnormal(readings, 'all').map((r) => [r.metric, r.value]), [['heartRate', 123], ['spo2', 91]]);
  assert.deepStrictEqual(health.expandAbnormal(readings, 'spo2').map((r) => r.metric), ['spo2']);
  assert.deepStrictEqual(health.expandAbnormal(readings, 'temperature'), []);
});
