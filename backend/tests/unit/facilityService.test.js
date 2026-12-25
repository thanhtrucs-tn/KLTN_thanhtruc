// Unit test cho facilityService (không cần DB, không cần mạng: fetch được thay bằng hàm giả).
// Chạy: npm run test:unit
const { test, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert');
const sample = require('./fixtures/overpassSample.json');
const facilityService = require('../../src/modules/facility/facilityService');

// Toạ độ gốc dùng trong test (gần các điểm trong file mẫu)
const ORIGIN = { lat: 10.7995, lng: 106.6745 };

const realFetch = globalThis.fetch;
let fetchCalls = 0;

function mockFetch(handler) {
  globalThis.fetch = async (...args) => {
    fetchCalls += 1;
    return handler(...args);
  };
}

beforeEach(() => {
  fetchCalls = 0;
  facilityService.clearCache();
  mockFetch(async () => ({ ok: true, json: async () => sample }));
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

test('distanceMeters: cùng một điểm là 0 m', () => {
  assert.strictEqual(facilityService.distanceMeters(10.8, 106.7, 10.8, 106.7), 0);
});

test('distanceMeters: 0,01 độ vĩ ≈ 1112 m', () => {
  const d = facilityService.distanceMeters(10.8, 106.7, 10.81, 106.7);
  assert.ok(Math.abs(d - 1112) < 5, `được ${d}`);
});

test('etaMinutes: 1 km ≈ 2 phút, gần quá vẫn là 1 phút', () => {
  assert.strictEqual(facilityService.etaMinutes(1000), 2);
  assert.strictEqual(facilityService.etaMinutes(50), 1);
});

test('findNearby: bỏ phần tử không tên, không toạ độ và bản trùng', async () => {
  const items = await facilityService.findNearby(ORIGIN);
  const names = items.map((i) => i.name);
  assert.deepStrictEqual(names, ['Trạm Y tế Phường B', 'Bệnh viện A', 'Bệnh viện C']);
});

test('findNearby: xếp gần → xa và có đủ trường cho app', async () => {
  const items = await facilityService.findNearby(ORIGIN);
  for (let i = 1; i < items.length; i += 1) {
    assert.ok(items[i - 1].distanceMeters <= items[i].distanceMeters);
  }
  const a = items.find((i) => i.name === 'Bệnh viện A');
  assert.strictEqual(a.id, 'way/101');
  assert.strictEqual(a.type, 'hospital');
  assert.strictEqual(a.latitude, 10.802);
  assert.strictEqual(a.address, '12 Đường Một');
  assert.strictEqual(a.phone, '028 0000 0001');
  assert.ok(a.etaMinutes >= 1);
});

test('findNearby: trạm y tế là clinic, không có cấp cứu', async () => {
  const items = await facilityService.findNearby(ORIGIN);
  const tram = items.find((i) => i.name === 'Trạm Y tế Phường B');
  assert.strictEqual(tram.type, 'clinic');
  assert.strictEqual(tram.hasEmergency, false);
  assert.strictEqual(tram.openingHours, 'Mo-Fr 07:00-17:00');
});

test('findNearby: emergencyOnly chỉ còn bệnh viện có cấp cứu', async () => {
  const items = await facilityService.findNearby({ ...ORIGIN, emergencyOnly: true });
  // Bệnh viện C ghi emergency=no nên bị loại
  assert.deepStrictEqual(items.map((i) => i.name), ['Bệnh viện A']);
});

test('findNearby: lần gọi thứ 2 cùng chỗ dùng cache, không gọi Overpass lại', async () => {
  await facilityService.findNearby(ORIGIN);
  // Lệch 0,0001 độ (~10 m) vẫn trúng cache vì làm tròn 3 chữ số
  await facilityService.findNearby({ lat: ORIGIN.lat + 0.0001, lng: ORIGIN.lng, emergencyOnly: true });
  assert.strictEqual(fetchCalls, 1);
});

test('findNearby: bán kính khác thì gọi lại Overpass', async () => {
  await facilityService.findNearby(ORIGIN);
  await facilityService.findNearby({ ...ORIGIN, radius: 5000 });
  assert.strictEqual(fetchCalls, 2);
});

test('findNearby: mất mạng → AppError 503', async () => {
  mockFetch(async () => { throw new TypeError('fetch failed'); });
  await assert.rejects(facilityService.findNearby(ORIGIN), (err) => err.statusCode === 503);
});

test('findNearby: Overpass trả 429 → AppError 503', async () => {
  mockFetch(async () => ({ ok: false, status: 429, json: async () => ({}) }));
  await assert.rejects(facilityService.findNearby(ORIGIN), (err) => err.statusCode === 503);
});

test('findNearby: máy chủ đầu tiên trả 406 → thử máy chủ dự phòng', async () => {
  let call = 0;
  mockFetch(async (url, options) => {
    call += 1;
    // Yêu cầu phải tự giới thiệu (User-Agent), nếu không Overpass trả 406
    assert.ok(options.headers['User-Agent']);
    if (call === 1) return { ok: false, status: 406, json: async () => ({}) };
    return { ok: true, json: async () => sample };
  });
  const items = await facilityService.findNearby(ORIGIN);
  assert.ok(items.length > 0);
  assert.strictEqual(fetchCalls, 2);
});

test('findNearby: Overpass hỏng hết → dùng Nominatim dự phòng', async () => {
  mockFetch(async (url) => {
    if (String(url).includes('nominatim')) {
      // Mỗi từ khoá trả một kết quả, cách gốc khoảng 300 m
      return {
        ok: true,
        json: async () => ([{
          osm_type: 'node', osm_id: String(fetchCalls), lat: '10.8020', lon: '106.6745',
          category: 'amenity', type: 'hospital', name: `Bệnh viện thử ${fetchCalls}`,
          extratags: { phone: '0123' },
        }]),
      };
    }
    return { ok: false, status: 502, json: async () => ({}) };
  });
  const items = await facilityService.findNearby(ORIGIN);
  assert.ok(items.length >= 1);
  assert.strictEqual(items[0].type, 'hospital');
  assert.strictEqual(items[0].hasEmergency, true);
  assert.strictEqual(items[0].phone, '0123');
});

test('findNearby: không có cơ sở nào → mảng rỗng', async () => {
  mockFetch(async () => ({ ok: true, json: async () => ({ elements: [] }) }));
  assert.deepStrictEqual(await facilityService.findNearby(ORIGIN), []);
});

// Một phần tử OSM giả nằm cách gốc "north" độ về phía bắc
function place(id, name, north, tags = {}) {
  return {
    type: 'node', id, lat: ORIGIN.lat + north, lon: ORIGIN.lng,
    tags: { amenity: 'clinic', healthcare: 'clinic', name, ...tags },
  };
}

test('buildQuery: không giới hạn số phần tử, vì Overpass cắt theo id chứ không theo khoảng cách', () => {
  assert.match(facilityService.buildQuery(10.8, 106.7, 5000), /out center tags;$/);
});

test('findNearby: nơi gần nhất nằm cuối danh sách dài vẫn đứng đầu', async () => {
  const elements = Array.from({ length: 150 }, (_, i) => place(i + 1, `Phòng khám ${i + 1}`, 0.02));
  elements.push(place(999, 'Trạm Y tế gần nhất', 0.001));
  mockFetch(async () => ({ ok: true, json: async () => ({ elements }) }));
  const items = await facilityService.findNearby(ORIGIN);
  assert.strictEqual(items[0].name, 'Trạm Y tế gần nhất');
  assert.strictEqual(items.length, 20);
});

test('normalize: bỏ tiệm kính, nha khoa, thẩm mỹ, spa; giữ cơ sở khám chữa bệnh', () => {
  const bo = [
    place(1, 'Hiếu Tâm Eye Wear Store', 0.001),
    place(2, 'Mắt Kính Sài Gòn', 0.001),
    place(3, 'Nha Khoa SingDent', 0.001, { amenity: 'hospital', healthcare: 'hospital' }),
    place(4, 'Bệnh Viện Thẩm Mỹ Siam Thailand', 0.001, { amenity: 'hospital' }),
    place(5, 'Aura Clinic', 0.001, { 'healthcare:speciality': 'dermatology' }),
    place(6, 'Mercy', 0.001, { healthcare: 'optometrist' }),
    place(7, 'Sen Spa', 0.001),
  ];
  const giu = [
    place(11, 'Bệnh viện Mắt', 0.002, { amenity: 'hospital' }),
    place(12, 'Bệnh viện Răng Hàm Mặt', 0.003, { amenity: 'hospital' }),
    place(13, 'Bệnh viện Đa khoa Tân Định', 0.004, { 'healthcare:speciality': 'general;dentistry;dermatology' }),
    place(14, 'Trạm Y tế phường 7', 0.005),
    // Ghi rõ có cấp cứu thì luôn giữ
    place(15, 'Nha khoa có cấp cứu', 0.006, { emergency: 'yes' }),
  ];
  const names = facilityService.normalize([...bo, ...giu], ORIGIN.lat, ORIGIN.lng).map((i) => i.name);
  assert.deepStrictEqual(names, giu.map((e) => e.tags.name));
});
