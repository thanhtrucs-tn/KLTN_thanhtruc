// Test route GET /api/facilities/nearby: auth, validate query, map kết quả.
// Không gọi Overpass thật — monkeypatch facilityService.findNearby.
const assert = require('assert');
const { test, before, after } = require('node:test');
const express = require('express');

const facilityService = require('../../src/modules/facility/facilityService');
const facilityRoutes = require('../../src/modules/facility/facilityRoutes');
const errorMiddleware = require('../../src/middleware/errorMiddleware');
const { signToken } = require('../../src/utils/token');

let server;
let base;
let token;

before(async () => {
  const app = express();
  app.use(express.json());
  app.use('/api/facilities', facilityRoutes);
  app.use(errorMiddleware);
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', resolve);
  });
  base = `http://127.0.0.1:${server.address().port}`;
  token = signToken({ id: 1, email: 'test@example.com', role: 'caregiver' });
});

after(() => server.close());

async function call(path, { auth = true } = {}) {
  const headers = auth ? { Authorization: `Bearer ${token}` } : {};
  const res = await fetch(base + path, { headers });
  const json = await res.json();
  return { status: res.status, json };
}

test('không đăng nhập → 401', async () => {
  const r = await call('/api/facilities/nearby?lat=10.77&lng=106.70', {
    auth: false,
  });
  assert.strictEqual(r.status, 401);
  assert.strictEqual(r.json.success, false);
});

test('thiếu lat/lng → 400', async () => {
  const r = await call('/api/facilities/nearby');
  assert.strictEqual(r.status, 400);
  assert.strictEqual(r.json.success, false);
});

test('radius ngoài khoảng cho phép → 400', async () => {
  const r = await call('/api/facilities/nearby?lat=10.77&lng=106.70&radius=99999');
  assert.strictEqual(r.status, 400);
  assert.strictEqual(r.json.success, false);
});

test('hợp lệ → 200, trả tối đa limit và giữ thứ tự gần nhất', async () => {
  const original = facilityService.findNearby;
  let received;
  facilityService.findNearby = async (params) => {
    received = params;
    return [
      { id: 'node/1', name: 'Trạm y tế A', distanceMeters: 600 },
      { id: 'way/2', name: 'Bệnh viện B', distanceMeters: 1000 },
      { id: 'node/3', name: 'Bệnh viện C', distanceMeters: 1300 },
    ];
  };

  try {
    const r = await call(
      '/api/facilities/nearby?lat=10.77&lng=106.70&radius=3000&limit=2&emergencyOnly=true',
    );
    assert.strictEqual(r.status, 200);
    assert.strictEqual(r.json.success, true);
    assert.strictEqual(r.json.data.length, 2);
    assert.strictEqual(r.json.data[0].name, 'Trạm y tế A');
    assert.deepStrictEqual(received, {
      lat: 10.77,
      lng: 106.7,
      radius: 3000,
      emergencyOnly: true,
    });
  } finally {
    facilityService.findNearby = original;
  }
});
