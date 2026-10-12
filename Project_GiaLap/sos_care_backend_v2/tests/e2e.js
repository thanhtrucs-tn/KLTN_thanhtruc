// Kiểm thử đầu-cuối (REST + Socket.IO) cho backend v2.
//
// CHỈ CHẠY TRÊN DB THỬ: test tạo tài khoản/người thân/cảnh báo thật, nên không chạy vào DB đang dùng.
//   docker exec sos_care_v2_db psql -U <DB_USER> -d postgres -c "CREATE DATABASE sos_care_test"
//   DB_NAME=sos_care_test npm run db:migrate
//   DB_NAME=sos_care_test PORT=8090 node src/server.js          (cửa sổ khác)
//   npm run test:e2e
//
// Biến môi trường (tùy chọn):
//   BASE_URL           mặc định http://localhost:8090
//   MIGRATED_EMAIL / MIGRATED_PASSWORD   tài khoản đã nhập từ MySQL (npm run import:mysql) trong DB thử,
//                      có thì chạy thêm các test kiểm tra dữ liệu đã chuyển; không có thì bỏ qua.
//                      (Đặt mật khẩu thử cho tài khoản đó trong DB thử bằng hash bcrypt của bạn.)
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { io } = require('socket.io-client');

const BASE = process.env.BASE_URL || 'http://localhost:8090';
const MIG_EMAIL = process.env.MIGRATED_EMAIL;
const MIG_PASS = process.env.MIGRATED_PASSWORD;
const UPLOADS = path.join(__dirname, '..', 'public', 'uploads');

let passed = 0;
const failures = [];
async function test(name, fn) {
  try {
    await fn();
    passed += 1;
    console.log(`  ok   ${name}`);
  } catch (e) {
    failures.push(name);
    console.log(`  FAIL ${name}\n       ${String(e.message).split('\n').join('\n       ')}`);
  }
}

async function call(method, url, { token, body, headers = {}, raw } = {}) {
  const h = { ...headers };
  if (token) h.Authorization = `Bearer ${token}`;
  let payload;
  if (raw !== undefined) payload = raw;
  else if (body !== undefined) { h['Content-Type'] = 'application/json'; payload = JSON.stringify(body); }
  const res = await fetch(BASE + url, { method, headers: h, body: payload });
  let json = null;
  try { json = await res.json(); } catch (_) { /* không phải JSON */ }
  return { status: res.status, json, res };
}

// Test cần dữ liệu đã nhập từ MySQL: bỏ qua nếu không cung cấp tài khoản đó
const migTest = (name, fn) => (MIG_EMAIL
  ? test(name, fn)
  : Promise.resolve(console.log(`  skip ${name} (không có MIGRATED_EMAIL)`)));

function connectSocket(token) {
  return new Promise((resolve, reject) => {
    const events = [];
    const opts = { transports: ['websocket'], forceNew: true, reconnection: false };
    if (token) { opts.auth = { token }; opts.query = { token }; }
    const s = io(BASE, opts);
    ['sos:alert', 'event:fall', 'event:heart_rate', 'device:location', 'device:status'].forEach((e) =>
      s.on(e, (p) => events.push({ event: e, payload: p })));
    s.on('connect', () => resolve({ s, events }));
    s.on('connect_error', reject);
    setTimeout(() => reject(new Error('socket timeout')), 5000);
  });
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const stamp = Date.now();
  // Mã thiết bị riêng mỗi lượt chạy để test chạy lại được trên cùng một DB thử
  const DEV_A = `E2E-A-${stamp}`;
  const DEV_A2 = `E2E-A2-${stamp}`;
  const DEV_B = `E2E-B-${stamp}`;
  const GHOST = `GHOST-${stamp}`;
  const emailA = `e2e_a_${stamp}@example.com`;
  const emailB = `e2e_b_${stamp}@example.com`;
  let tokenA; let tokenB; let tokenMig; let userA; let relA; let relB;
  const now = () => new Date().toISOString();

  console.log('— health / 404 / lỗi chung');
  await test('GET /health = 200 success', async () => {
    const r = await call('GET', '/health');
    assert.strictEqual(r.status, 200); assert.strictEqual(r.json.success, true);
  });
  await test('đường dẫn lạ = 404 dạng envelope', async () => {
    const r = await call('GET', '/api/khong-ton-tai');
    assert.strictEqual(r.status, 404); assert.strictEqual(r.json.success, false);
  });
  await test('body JSON hỏng = 400', async () => {
    const r = await call('POST', '/api/auth/login', { raw: '{bad', headers: { 'Content-Type': 'application/json' } });
    assert.strictEqual(r.status, 400);
  });
  await test('chưa đăng nhập gọi /api/relatives = 401', async () => {
    assert.strictEqual((await call('GET', '/api/relatives')).status, 401);
    assert.strictEqual((await call('GET', '/api/alerts')).status, 401);
    assert.strictEqual((await call('GET', '/api/auth/profile')).status, 401);
  });
  await test('token rác = 401', async () => {
    assert.strictEqual((await call('GET', '/api/relatives', { token: 'abc.def.ghi' })).status, 401);
  });

  console.log('— auth');
  await test('đăng ký hợp lệ = 201, role luôn caregiver dù gửi role=admin', async () => {
    const r = await call('POST', '/api/auth/register', { body: { email: emailA.toUpperCase(), password: 'Secret1!', name: 'Tester A', phone: '0901', role: 'admin' } });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json));
    assert.strictEqual(r.json.data.user.role, 'caregiver');
    assert.strictEqual(r.json.data.user.email, emailA);
    assert.ok(r.json.data.token);
    assert.ok(!('passwordHash' in r.json.data.user) && !('password_hash' in r.json.data.user));
    tokenA = r.json.data.token; userA = r.json.data.user;
  });
  await test('đăng ký trùng email (khác hoa/thường) = 409', async () => {
    const r = await call('POST', '/api/auth/register', { body: { email: emailA, password: 'Secret1!' } });
    assert.strictEqual(r.status, 409);
  });
  await test('đăng ký email sai / mật khẩu ngắn = 400', async () => {
    assert.strictEqual((await call('POST', '/api/auth/register', { body: { email: 'abc', password: 'Secret1!' } })).status, 400);
    assert.strictEqual((await call('POST', '/api/auth/register', { body: { email: `x${stamp}@example.com`, password: '123' } })).status, 400);
  });
  await test('đăng ký user B', async () => {
    const r = await call('POST', '/api/auth/register', { body: { email: emailB, password: 'Secret1!' } });
    assert.strictEqual(r.status, 201); tokenB = r.json.data.token;
  });
  await test('đăng nhập đúng = 200 + token + user (không lộ hash)', async () => {
    const r = await call('POST', '/api/auth/login', { body: { email: emailA, password: 'Secret1!' } });
    assert.strictEqual(r.status, 200);
    assert.ok(r.json.data.token); assert.strictEqual(r.json.data.user.id, userA.id);
    assert.ok(!JSON.stringify(r.json).includes('password'));
  });
  await test('sai mật khẩu và email không tồn tại cho CÙNG thông báo 401', async () => {
    const a = await call('POST', '/api/auth/login', { body: { email: emailA, password: 'sai-sai-sai' } });
    const b = await call('POST', '/api/auth/login', { body: { email: `none${stamp}@example.com`, password: 'sai-sai-sai' } });
    assert.strictEqual(a.status, 401); assert.strictEqual(b.status, 401);
    assert.strictEqual(a.json.message, b.json.message);
  });
  await migTest('user di trú từ MySQL (bcrypt $2a$12) đăng nhập được', async () => {
    const r = await call('POST', '/api/auth/login', { body: { email: MIG_EMAIL, password: MIG_PASS } });
    assert.strictEqual(r.status, 200, JSON.stringify(r.json)); tokenMig = r.json.data.token;
  });
  await test('GET profile trả data là user (không bọc {user})', async () => {
    const r = await call('GET', '/api/auth/profile', { token: tokenA });
    assert.strictEqual(r.status, 200); assert.strictEqual(r.json.data.name, 'Tester A'); assert.strictEqual(r.json.data.email, emailA);
  });
  await test('PUT profile đổi tên, xóa phone bằng "" → null; bỏ qua email/role', async () => {
    const r = await call('PUT', '/api/auth/profile', { token: tokenA, body: { name: 'Tên Mới', phone: '', email: 'hack@x.com', role: 'admin' } });
    assert.strictEqual(r.status, 200, JSON.stringify(r.json));
    assert.strictEqual(r.json.data.name, 'Tên Mới'); assert.strictEqual(r.json.data.phone, null);
    assert.strictEqual(r.json.data.email, emailA); assert.strictEqual(r.json.data.role, 'caregiver');
  });

  console.log('— relatives (dữ liệu di trú)');
  await migTest('user di trú thấy đúng 2 người thân, dữ liệu đủ', async () => {
    const r = await call('GET', '/api/relatives', { token: tokenMig });
    assert.strictEqual(r.status, 200);
    assert.strictEqual(r.json.data.length, 2);
    const one = r.json.data.find((x) => x.id === 1);
    assert.strictEqual(one.deviceElderlyId, 'ELDERLY-001'); assert.strictEqual(one.wearableDevice, 'ELDERLY-001');
    assert.strictEqual(typeof one.safeZoneLat, 'number'); assert.strictEqual(typeof one.safeZoneRadius, 'number');
    assert.ok(one.avatar.startsWith('/uploads/avatars/'));
    assert.ok(one.latestLocation && typeof one.latestLocation.latitude === 'number');
    assert.ok(one.latestStatus && typeof one.latestStatus.batteryPercent === 'number');
    assert.strictEqual(one.contacts.length, 1); assert.strictEqual(one.contacts[0].phone, '0909107777');
    const two = r.json.data.find((x) => x.id === 5);
    assert.strictEqual(two.deviceElderlyId, 'ELDERLY-002');
    assert.strictEqual(two.safeZoneLat, null);
  });
  await migTest('avatar di trú tải được qua /uploads', async () => {
    const r = await call('GET', '/api/relatives/1', { token: tokenMig });
    const res = await fetch(BASE + r.json.data.avatar);
    assert.strictEqual(res.status, 200); assert.ok(res.headers.get('content-type').startsWith('image/'));
  });
  await test('người thân của tài khoản khác = 404; id không phải số = 400', async () => {
    assert.strictEqual((await call('GET', '/api/relatives/1', { token: tokenA })).status, 404);
    assert.strictEqual((await call('GET', '/api/relatives/abc', { token: tokenA })).status, 400);
    assert.strictEqual((await call('GET', '/api/relatives/0', { token: tokenA })).status, 400);
    assert.strictEqual((await call('PUT', '/api/relatives/1', { token: tokenA, body: { name: 'hack' } })).status, 404);
    assert.strictEqual((await call('DELETE', '/api/relatives/1', { token: tokenA })).status, 404);
    assert.strictEqual((await call('GET', '/api/relatives/99999999999', { token: tokenA })).status, 400);
  });

  console.log('— relatives (CRUD)');
  await test('tạo người thân + contacts + ghép thiết bị = 201', async () => {
    const r = await call('POST', '/api/relatives', { token: tokenA, body: {
      name: 'Bà A', age: 80, address: '1 Lê Lợi', safeZoneRadius: 300, safeZoneLat: 10.8, safeZoneLng: 106.7,
      deviceElderlyId: DEV_A, wearableDevice: DEV_A,
      contacts: [{ name: 'Con', phone: '0911', relationship: 'Con trai' }, { name: 'Cháu', phone: '0922' }],
    } });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json));
    relA = r.json.data;
    assert.strictEqual(relA.deviceElderlyId, DEV_A); assert.strictEqual(relA.contacts.length, 2);
    assert.strictEqual(relA.safeZoneRadius, 300); assert.strictEqual(relA.latestLocation, null);
  });
  await test('tạo người thân thiếu name = 400', async () => {
    assert.strictEqual((await call('POST', '/api/relatives', { token: tokenA, body: { age: 1 } })).status, 400);
  });
  await test('ghép thiết bị đã thuộc người khác = 409 và KHÔNG tạo dở dang người thân', async () => {
    const before = (await call('GET', '/api/relatives', { token: tokenB })).json.data.length;
    const r = await call('POST', '/api/relatives', { token: tokenB, body: { name: 'Ông B', deviceElderlyId: DEV_A } });
    assert.strictEqual(r.status, 409, JSON.stringify(r.json));
    const after = (await call('GET', '/api/relatives', { token: tokenB })).json.data.length;
    assert.strictEqual(after, before, 'người thân bị tạo dở dang khi ghép thiết bị lỗi');
  });
  await test('user B tạo người thân với thiết bị khác', async () => {
    const r = await call('POST', '/api/relatives', { token: tokenB, body: { name: 'Ông B', deviceElderlyId: DEV_B, safeZoneRadius: null } });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json)); relB = r.json.data;
    assert.strictEqual(relB.safeZoneRadius, 500, 'radius null phải rơi về mặc định 500');
  });
  await test('sửa: chỉ gửi contacts → thay toàn bộ, giữ nguyên các field khác', async () => {
    const r = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { contacts: [{ name: 'Mới', phone: '0999', relationship: '' }] } });
    assert.strictEqual(r.status, 200, JSON.stringify(r.json));
    assert.strictEqual(r.json.data.contacts.length, 1); assert.strictEqual(r.json.data.contacts[0].relationship, null);
    assert.strictEqual(r.json.data.name, 'Bà A'); assert.strictEqual(r.json.data.deviceElderlyId, DEV_A);
  });
  await test('sửa: đổi thiết bị → thiết bị cũ được nhả', async () => {
    const r = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { name: 'Bà A2', deviceElderlyId: DEV_A2 } });
    assert.strictEqual(r.status, 200); assert.strictEqual(r.json.data.deviceElderlyId, DEV_A2);
    const again = await call('PUT', `/api/relatives/${relB.id}`, { token: tokenB, body: { deviceElderlyId: DEV_A } });
    assert.strictEqual(again.status, 200, 'thiết bị cũ phải ghép lại được: ' + JSON.stringify(again.json));
    const back = await call('PUT', `/api/relatives/${relB.id}`, { token: tokenB, body: { deviceElderlyId: DEV_B } });
    assert.strictEqual(back.status, 200);
  });
  await test('sửa: deviceElderlyId rỗng → bỏ ghép', async () => {
    const r = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { deviceElderlyId: '' } });
    assert.strictEqual(r.status, 200); assert.strictEqual(r.json.data.deviceElderlyId, null);
    const r2 = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { deviceElderlyId: DEV_A } });
    assert.strictEqual(r2.json.data.deviceElderlyId, DEV_A);
  });
  await test('sửa: avatar URL tuyệt đối của chính server được cắt về đường dẫn tương đối', async () => {
    const r = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { avatar: 'http://10.0.2.2:8081/uploads/avatars/zzz.jpg' } });
    assert.strictEqual(r.json.data.avatar, '/uploads/avatars/zzz.jpg');
    const r2 = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { avatar: 'https://example.com/a.png' } });
    assert.strictEqual(r2.json.data.avatar, 'https://example.com/a.png');
    const r3 = await call('PUT', `/api/relatives/${relA.id}`, { token: tokenA, body: { avatar: '' } });
    assert.strictEqual(r3.json.data.avatar, null);
  });

  console.log('— avatar upload');
  let avatarFile;
  await test('upload ảnh = 200, avatar đúng định dạng <userId>_<relativeId>_*', async () => {
    const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
    const fd = new FormData(); fd.append('avatar', new Blob([png], { type: 'image/png' }), 'a.png');
    const res = await fetch(`${BASE}/api/relatives/${relA.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    const json = await res.json();
    assert.strictEqual(res.status, 200, JSON.stringify(json));
    assert.ok(json.data.id === relA.id, 'phải trả về người thân (data.id)');
    assert.match(json.data.avatar, new RegExp(`^/uploads/avatars/${userA.id}_${relA.id}_\\d+\\.png$`));
    avatarFile = path.join(UPLOADS, 'avatars', path.basename(json.data.avatar));
    assert.ok(fs.existsSync(avatarFile));
    assert.strictEqual((await fetch(BASE + json.data.avatar)).status, 200);
  });
  await test('upload lần 2 xóa file cũ', async () => {
    const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
    await sleep(5);
    const fd = new FormData(); fd.append('avatar', new Blob([png], { type: 'image/jpeg' }), 'b.jpg');
    const res = await fetch(`${BASE}/api/relatives/${relA.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    assert.strictEqual(res.status, 200);
    await sleep(200);
    assert.ok(!fs.existsSync(avatarFile), 'file avatar cũ chưa bị xóa');
  });
  await test('upload file không phải ảnh (text/plain, đuôi .html) = 400, không để lại file', async () => {
    const before = fs.readdirSync(path.join(UPLOADS, 'avatars')).length;
    const fd = new FormData(); fd.append('avatar', new Blob(['<script>alert(1)</script>'], { type: 'text/html' }), 'x.html');
    const res = await fetch(`${BASE}/api/relatives/${relA.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    assert.strictEqual(res.status, 400);
    assert.strictEqual(fs.readdirSync(path.join(UPLOADS, 'avatars')).length, before);
  });
  await test('MIME giả image/png nhưng đuôi lạ → lưu bằng đuôi .png (không lấy đuôi người dùng)', async () => {
    const fd = new FormData(); fd.append('avatar', new Blob([Buffer.from('x')], { type: 'image/png' }), 'evil.html');
    const res = await fetch(`${BASE}/api/relatives/${relA.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    const json = await res.json();
    assert.strictEqual(res.status, 200); assert.ok(json.data.avatar.endsWith('.png'), json.data.avatar);
  });
  await test('upload vào người thân của người khác = 404 và file bị dọn', async () => {
    const before = fs.readdirSync(path.join(UPLOADS, 'avatars')).length;
    const fd = new FormData(); fd.append('avatar', new Blob([Buffer.from('x')], { type: 'image/png' }), 'a.png');
    const res = await fetch(`${BASE}/api/relatives/${relB.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    assert.strictEqual(res.status, 404);
    await sleep(200);
    assert.strictEqual(fs.readdirSync(path.join(UPLOADS, 'avatars')).length, before);
  });
  await test('path traversal qua :id bị chặn = 400', async () => {
    const fd = new FormData(); fd.append('avatar', new Blob([Buffer.from('x')], { type: 'image/png' }), 'a.png');
    const res = await fetch(`${BASE}/api/relatives/..%2F..%2F..%2Fpwned/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    assert.strictEqual(res.status, 400);
  });
  await test('upload không kèm file = 400', async () => {
    const fd = new FormData(); fd.append('foo', 'bar');
    const res = await fetch(`${BASE}/api/relatives/${relA.id}/avatar`, { method: 'PUT', headers: { Authorization: `Bearer ${tokenA}` }, body: fd });
    assert.strictEqual(res.status, 400);
  });

  console.log('— thiết bị + realtime (Socket.IO)');
  const sockA = await connectSocket(tokenA);
  const sockB = await connectSocket(tokenB);
  const sockAnon = await connectSocket(null);
  const sockBad = await connectSocket('rac.rac.rac');
  await test('kết nối socket không token / token rác vẫn được (không bị từ chối)', async () => {
    assert.ok(sockAnon.s.connected); assert.ok(sockBad.s.connected);
  });
  const dev = (extra = {}) => ({ deviceId: 'SOS-DEVICE-001', elderlyId: DEV_A, timestamp: now(), ...extra });

  await test('POST /api/location = 201 {id,timestamp}; chỉ chủ nhận device:location', async () => {
    const r = await call('POST', '/api/location', { body: dev({ latitude: 10.77, longitude: 106.69 }) });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json)); assert.ok(r.json.data.id); assert.ok(r.json.data.timestamp);
    await sleep(300);
    const ev = sockA.events.find((e) => e.event === 'device:location');
    assert.ok(ev, 'chủ không nhận được device:location');
    assert.strictEqual(ev.payload.relativeId, relA.id); assert.strictEqual(ev.payload.elderlyId, DEV_A);
    assert.strictEqual(ev.payload.latitude, 10.77);
    assert.strictEqual(sockB.events.length, 0, 'user B không được nhận dữ liệu của A');
    assert.strictEqual(sockAnon.events.length, 0); assert.strictEqual(sockBad.events.length, 0);
  });
  await test('POST /api/device/status lưu HR/SpO2/online, emit device:status', async () => {
    const r = await call('POST', '/api/device/status', { body: dev({ batteryPercent: 77, heartRateBpm: 88, spo2Percent: 97, isOnline: true }) });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json));
    await sleep(300);
    const ev = sockA.events.filter((e) => e.event === 'device:status').pop();
    assert.ok(ev); assert.strictEqual(ev.payload.batteryPercent, 77); assert.strictEqual(ev.payload.heartRateBpm, 88);
    assert.strictEqual(ev.payload.spo2Percent, 97); assert.strictEqual(ev.payload.isOnline, true);
  });
  await test('POST /api/device/battery giữ nguyên HR/SpO2/online của trạng thái mới nhất', async () => {
    await sleep(5);
    const r = await call('POST', '/api/device/battery', { body: dev({ batteryPercent: 55 }) });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json));
    await sleep(300);
    const ev = sockA.events.filter((e) => e.event === 'device:status').pop();
    assert.strictEqual(ev.payload.batteryPercent, 55); assert.strictEqual(ev.payload.heartRateBpm, 88);
    assert.strictEqual(ev.payload.spo2Percent, 97); assert.strictEqual(ev.payload.isOnline, true);
  });
  await test('thiết bị offline rồi gửi pin: vẫn offline (không tự bật lại online)', async () => {
    await call('POST', '/api/device/status', { body: dev({ batteryPercent: 50, isOnline: false }) });
    await sleep(5);
    await call('POST', '/api/device/battery', { body: dev({ batteryPercent: 49 }) });
    await sleep(300);
    const ev = sockA.events.filter((e) => e.event === 'device:status').pop();
    assert.strictEqual(ev.payload.isOnline, false);
    await call('POST', '/api/device/status', { body: dev({ batteryPercent: 49, isOnline: true }) });
  });
  await test('status thiếu isOnline giữ trạng thái cũ', async () => {
    await call('POST', '/api/device/status', { body: dev({ batteryPercent: 40, isOnline: false }) });
    await sleep(5);
    await call('POST', '/api/device/status', { body: dev({ batteryPercent: 39 }) });
    await sleep(300);
    const ev = sockA.events.filter((e) => e.event === 'device:status').pop();
    assert.strictEqual(ev.payload.isOnline, false);
    await call('POST', '/api/device/status', { body: dev({ batteryPercent: 39, isOnline: true }) });
  });
  await test('payload sai (pin 150, HR 10, lat 200) = 400', async () => {
    assert.strictEqual((await call('POST', '/api/device/status', { body: dev({ batteryPercent: 150 }) })).status, 400);
    assert.strictEqual((await call('POST', '/api/device/status', { body: dev({ batteryPercent: 50, heartRateBpm: 10 }) })).status, 400);
    assert.strictEqual((await call('POST', '/api/location', { body: dev({ latitude: 200, longitude: 0 }) })).status, 400);
    assert.strictEqual((await call('POST', '/api/location', { body: { deviceId: 'x' } })).status, 400);
  });
  await test('POST /api/sos tạo cảnh báo + emit sos:alert đúng payload cho Flutter', async () => {
    const r = await call('POST', '/api/sos', { body: dev({ latitude: 10.1, longitude: 106.2, type: 'SOS' }) });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json)); assert.ok(r.json.data.id);
    await sleep(300);
    const ev = sockA.events.find((e) => e.event === 'sos:alert');
    assert.ok(ev, 'không nhận sos:alert');
    const p = ev.payload;
    assert.strictEqual(p.alertId, r.json.data.id); assert.strictEqual(p.relativeId, relA.id);
    assert.strictEqual(p.deviceId, DEV_A); assert.strictEqual(p.latitude, 10.1); assert.ok(p.message.includes('Bà A'));
    assert.ok(p.timestamp);
    assert.ok(!sockB.events.some((e) => e.event === 'sos:alert'), 'SOS của A lọt sang B');
    assert.ok(!sockAnon.events.some((e) => e.event === 'sos:alert'));
  });
  await test('POST /api/events: FALL / HEART_RATE / SPO2 → alert + event socket đúng', async () => {
    for (const [type, evName] of [['FALL_DETECTED', 'event:fall'], ['HEART_RATE_ALERT', 'event:heart_rate'], ['SPO2_ALERT', 'event:heart_rate']]) {
      const r = await call('POST', '/api/events', { body: dev({ latitude: 10.2, longitude: 106.3, type }) });
      assert.strictEqual(r.status, 201, `${type}: ${JSON.stringify(r.json)}`);
      await sleep(200);
      assert.ok(sockA.events.some((e) => e.event === evName && e.payload.alertId === r.json.data.id), `${type} không phát ${evName}`);
    }
  });
  await test('POST /api/events type lạ = 400', async () => {
    assert.strictEqual((await call('POST', '/api/events', { body: dev({ latitude: 1, longitude: 1, type: 'XYZ' }) })).status, 400);
    assert.strictEqual((await call('POST', '/api/events', { body: dev({ latitude: 1, longitude: 1 }) })).status, 400);
  });
  await test('thiết bị chưa ghép gửi SOS = 201 delivered:false, không tạo cảnh báo, không ai nhận', async () => {
    const countBefore = (await call('GET', '/api/alerts', { token: tokenA })).json.data.length;
    const evBefore = sockA.events.length + sockB.events.length;
    const r = await call('POST', '/api/sos', { body: { deviceId: GHOST, elderlyId: GHOST, timestamp: now(), latitude: 1, longitude: 1 } });
    assert.strictEqual(r.status, 201); assert.strictEqual(r.json.data.delivered, false);
    await sleep(200);
    assert.strictEqual((await call('GET', '/api/alerts', { token: tokenA })).json.data.length, countBefore);
    assert.strictEqual(sockA.events.length + sockB.events.length, evBefore);
  });
  await test('chỉ gửi deviceId (không elderlyId) vẫn nhận dạng thiết bị', async () => {
    const r = await call('POST', '/api/location', { body: { deviceId: DEV_B, timestamp: now(), latitude: 5, longitude: 6 } });
    assert.strictEqual(r.status, 201);
    await sleep(200);
    assert.ok(sockB.events.some((e) => e.event === 'device:location' && e.payload.relativeId === relB.id));
  });
  await test('người thân hiển thị latestLocation/latestStatus mới nhất từ thiết bị', async () => {
    const r = await call('GET', `/api/relatives/${relA.id}`, { token: tokenA });
    assert.strictEqual(r.json.data.latestLocation.latitude, 10.77);
    assert.strictEqual(r.json.data.latestStatus.batteryPercent, 39);
  });

  console.log('— alerts');
  let alertIds;
  await test('GET /api/alerts: có meta.unread, sắp xếp mới nhất trước, phân trang', async () => {
    const r = await call('GET', '/api/alerts', { token: tokenA });
    assert.strictEqual(r.status, 200); assert.ok(r.json.data.length >= 4);
    assert.strictEqual(r.json.meta.unread, r.json.data.filter((a) => a.read === false).length);
    const times = r.json.data.map((a) => +new Date(a.timestamp));
    assert.deepStrictEqual(times, [...times].sort((a, b) => b - a));
    assert.strictEqual(typeof r.json.data[0].latitude, 'number');
    assert.strictEqual(typeof r.json.data[0].read, 'boolean');
    alertIds = r.json.data.map((a) => a.id);
    const p = await call('GET', '/api/alerts?limit=2&offset=1', { token: tokenA });
    assert.strictEqual(p.json.data.length, 2); assert.strictEqual(p.json.data[0].id, alertIds[1]);
    assert.strictEqual((await call('GET', '/api/alerts?limit=0', { token: tokenA })).status, 400);
    assert.strictEqual((await call('GET', '/api/alerts?limit=abc', { token: tokenA })).status, 400);
  });
  await migTest('user di trú thấy 32 → cảnh báo của chính mình (user 1)', async () => {
    const r = await call('GET', '/api/alerts?limit=500', { token: tokenMig });
    assert.ok(r.json.data.length >= 32, `chỉ có ${r.json.data.length}`);
    assert.ok(r.json.data.every((a) => a.userId === 1));
  });
  await test('acknowledge / read: đúng chủ → 200; người khác → 404', async () => {
    const id = alertIds[0];
    assert.strictEqual((await call('PATCH', `/api/alerts/${id}/acknowledge`, { token: tokenB })).status, 404);
    assert.strictEqual((await call('PATCH', `/api/alerts/${id}/read`, { token: tokenB })).status, 404);
    const a = await call('PATCH', `/api/alerts/${id}/acknowledge`, { token: tokenA });
    assert.strictEqual(a.status, 200); assert.strictEqual(a.json.data.acknowledged, true); assert.strictEqual(a.json.data.read, true, 'acknowledge phải đồng thời đánh dấu đã đọc');
    const rd = await call('PATCH', `/api/alerts/${id}/read`, { token: tokenA });
    assert.strictEqual(rd.json.data.read, true);
    assert.strictEqual((await call('PATCH', '/api/alerts/xyz/read', { token: tokenA })).status, 400);
    assert.strictEqual((await call('PATCH', '/api/alerts/999999/read', { token: tokenA })).status, 404);
  });
  await test('tạo cảnh báo thủ công: mặc định manual/warning; relativeId của người khác = 404', async () => {
    const r = await call('POST', '/api/alerts', { token: tokenA, body: { message: 'Báo thử', relativeId: relA.id } });
    assert.strictEqual(r.status, 201, JSON.stringify(r.json));
    assert.strictEqual(r.json.data.type, 'manual'); assert.strictEqual(r.json.data.urgency, 'warning');
    assert.strictEqual(r.json.data.userId, userA.id); assert.strictEqual(r.json.data.read, false);
    const bad = await call('POST', '/api/alerts', { token: tokenA, body: { message: 'x', relativeId: relB.id } });
    assert.strictEqual(bad.status, 404);
    assert.strictEqual((await call('POST', '/api/alerts', { token: tokenA, body: { type: 'sos' } })).status, 400);
    const sos = await call('POST', '/api/alerts', { token: tokenA, body: { message: 'BÁO ĐỘNG', type: 'sos', urgency: 'critical', latitude: 10.5, longitude: 106.5, locationName: 'Nhà' } });
    assert.strictEqual(sos.status, 201); assert.strictEqual(sos.json.data.type, 'sos');
  });
  await test('không thể tự đặt read/acknowledged/userId qua POST /api/alerts', async () => {
    const r = await call('POST', '/api/alerts', { token: tokenA, body: { message: 'hack', read: true, acknowledged: true, userId: 1 } });
    assert.strictEqual(r.status, 201);
    assert.strictEqual(r.json.data.read, false); assert.strictEqual(r.json.data.acknowledged, false); assert.strictEqual(r.json.data.userId, userA.id);
  });
  await test('mark-all-read: đếm đúng, sau đó unread = 0, không ảnh hưởng người khác', async () => {
    const unreadMig = tokenMig ? (await call('GET', '/api/alerts', { token: tokenMig })).json.meta.unread : null;
    const r = await call('POST', '/api/alerts/mark-all-read', { token: tokenA });
    assert.strictEqual(r.status, 200); assert.ok(r.json.data.markedRead >= 1);
    assert.strictEqual((await call('GET', '/api/alerts', { token: tokenA })).json.meta.unread, 0);
    if (tokenMig) assert.strictEqual((await call('GET', '/api/alerts', { token: tokenMig })).json.meta.unread, unreadMig);
  });

  console.log('— xóa người thân');
  await test('xóa người thân: cascade contacts/alerts, thiết bị về chưa ghép, file avatar bị xóa', async () => {
    const cur = (await call('GET', `/api/relatives/${relA.id}`, { token: tokenA })).json.data;
    const file = cur.avatar && cur.avatar.startsWith('/uploads/avatars/') ? path.join(UPLOADS, 'avatars', path.basename(cur.avatar)) : null;
    assert.ok(file && fs.existsSync(file), 'cần có file avatar để kiểm tra');
    const r = await call('DELETE', `/api/relatives/${relA.id}`, { token: tokenA });
    assert.strictEqual(r.status, 200);
    assert.strictEqual((await call('GET', `/api/relatives/${relA.id}`, { token: tokenA })).status, 404);
    const alerts = (await call('GET', '/api/alerts?limit=500', { token: tokenA })).json.data;
    assert.ok(!alerts.some((a) => a.relativeId === relA.id), 'cảnh báo của người đã xóa vẫn còn');
    await sleep(200);
    assert.ok(!fs.existsSync(file), 'file avatar chưa bị xóa');
    // thiết bị cũ nhận SOS → không còn chủ
    const sos = await call('POST', '/api/sos', { body: dev({ latitude: 1, longitude: 1 }) });
    assert.strictEqual(sos.status, 201); assert.strictEqual(sos.json.data.delivered, false);
    // và có thể ghép cho người khác
    const again = await call('PUT', `/api/relatives/${relB.id}`, { token: tokenB, body: { deviceElderlyId: DEV_A } });
    assert.strictEqual(again.status, 200);
  });
  await migTest('xóa người thân không xóa file avatar của người khác (kể cả khi trỏ avatar vào đó)', async () => {
    const mig = (await call('GET', '/api/relatives/1', { token: tokenMig })).json.data;
    const migFile = path.join(UPLOADS, 'avatars', path.basename(mig.avatar));
    assert.ok(fs.existsSync(migFile));
    const r = await call('PUT', `/api/relatives/${relB.id}`, { token: tokenB, body: { avatar: mig.avatar } });
    assert.strictEqual(r.status, 200);
    assert.strictEqual((await call('DELETE', `/api/relatives/${relB.id}`, { token: tokenB })).status, 200);
    await sleep(200);
    assert.ok(fs.existsSync(migFile), 'file avatar của user khác đã bị xóa nhầm!');
  });

  [sockA, sockB, sockAnon, sockBad].forEach((x) => x.s.close());
  console.log(`\n${passed} test đạt, ${failures.length} test lỗi`);
  if (failures.length) { console.log('LỖI:', failures.join(' | ')); process.exit(1); }
})().catch((e) => { console.error('Test dừng đột ngột:', e); process.exit(2); });
