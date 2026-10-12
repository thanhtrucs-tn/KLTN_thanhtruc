#!/usr/bin/env node
// Chuyển dữ liệu từ MySQL/MariaDB (XAMPP, backend cũ "sos_care_backend") sang PostgreSQL (backend v2).
//
// Cách dùng (chạy từ thư mục sos_care_backend_v2, PostgreSQL phải đang chạy và đã migrate bảng):
//   npm run import:mysql -- --dry-run          chạy thử, in báo cáo rồi hủy (không ghi gì)
//   npm run import:mysql                       chạy thật
//
// Tham số MySQL (mặc định là XAMPP):
//   --mysql-host=127.0.0.1  --mysql-port=3306  --mysql-user=root  --mysql-db=project_app
//   Mật khẩu MySQL: biến môi trường MYSQL_PASSWORD (mặc định rỗng, như XAMPP)
// Khác:
//   --uploads-from=<thư mục>   nơi có public/uploads của backend cũ (mặc định ../sos_care_backend/public/uploads)
//   --wipe                     XÓA dữ liệu hiện có ở PostgreSQL trước khi nhập (mặc định: dừng nếu DB đích không rỗng)
//
// PostgreSQL đích lấy từ .env.dev (DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD); có thể ghi đè bằng biến môi trường.
//
// Script chỉ ĐỌC từ MySQL, không sửa gì ở nguồn.
//
// Khác biệt giữa hai schema đã được xử lý:
//   - Bản cũ xóa mềm (deleted_at) → bỏ qua các bản ghi đã xóa, bản mới xóa thật.
//   - devices.id từ UUID sang số nguyên; mã thiết bị elderly_id → device_code.
//   - Ghép thiết bị lấy từ relatives.device_elderly_id (bản cũ có thể quên gắn devices.relative_id).
//   - Tọa độ nhà (0, 0) nghĩa là "chưa đặt nhà" → NULL.
//   - Avatar lưu URL tuyệt đối (http://localhost:8081/uploads/...) → đường dẫn tương đối /uploads/...
//   - Email viết thường (bản mới đăng nhập bằng email viết thường).
//   - Bảng sos_alerts / events (dữ liệu thô) không có ở bản mới; các cảnh báo sinh ra từ chúng đã nằm trong alerts.
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const { Client } = require('pg');
const config = require('../src/config/config'); // nạp .env.dev

// ---------- tham số dòng lệnh ----------
const args = Object.fromEntries(
  process.argv.slice(2).map((a) => {
    const [k, v] = a.replace(/^--/, '').split(/=(.*)/s);
    return [k, v === undefined ? true : v];
  }),
);

const MYSQL = {
  host: args['mysql-host'] || '127.0.0.1',
  port: Number(args['mysql-port'] || 3306),
  user: args['mysql-user'] || 'root',
  password: process.env.MYSQL_PASSWORD || '',
  database: args['mysql-db'] || 'project_app',
};
const DRY_RUN = Boolean(args['dry-run']);
const WIPE = Boolean(args.wipe);
const OLD_UPLOADS = path.resolve(args['uploads-from'] || path.join(__dirname, '..', '..', 'sos_care_backend', 'public', 'uploads'));
const NEW_UPLOADS = path.join(__dirname, '..', 'public', 'uploads');

// ---------- tiện ích ----------
const report = [];
function note(table, read, migrated, skipped = 0, why = '') {
  report.push({ table, read, migrated, skipped, why });
}

function chunk(list, size) {
  const out = [];
  for (let i = 0; i < list.length; i += size) out.push(list.slice(i, i + size));
  return out;
}

// INSERT nhiều dòng một lúc, trả về số dòng đã chèn
async function insertRows(pg, table, columns, rows) {
  let count = 0;
  for (const part of chunk(rows, 500)) {
    const values = [];
    const placeholders = part.map((row, i) => {
      columns.forEach((c) => values.push(row[c] === undefined ? null : row[c]));
      return `(${columns.map((_, j) => `$${i * columns.length + j + 1}`).join(',')})`;
    });
    await pg.query(`INSERT INTO ${table} (${columns.join(',')}) VALUES ${placeholders.join(',')}`, values);
    count += part.length;
  }
  return count;
}

const toBool = (v) => v === 1 || v === true || v === '1';

// http://host:port/uploads/avatars/x.jpg → /uploads/avatars/x.jpg (URL ngoài giữ nguyên)
function normalizeAvatar(avatar) {
  if (!avatar) return null;
  const match = /^https?:\/\/[^/]+(\/uploads\/avatars\/[^?#]+)/.exec(avatar);
  return match ? match[1] : avatar;
}

// ---------- chạy chính ----------
async function main() {
  const my = await mysql.createConnection({
    ...MYSQL,
    charset: 'utf8mb4',
    // Sequelize bản cũ lưu DATETIME theo UTC (timezone mặc định '+00:00') nên đọc lại cũng theo UTC
    timezone: 'Z',
    decimalNumbers: true,
  });
  const pg = new Client({
    host: config.db.host,
    port: config.db.port,
    database: config.db.name,
    user: config.db.user,
    password: config.db.password,
  });
  await pg.connect();

  console.log(`Nguồn : MySQL ${MYSQL.user}@${MYSQL.host}:${MYSQL.port}/${MYSQL.database}`);
  console.log(`Đích  : PostgreSQL ${config.db.user}@${config.db.host}:${config.db.port}/${config.db.name}`);
  console.log(DRY_RUN ? 'Chế độ : DRY-RUN (sẽ hủy sau khi chạy)\n' : 'Chế độ : GHI THẬT\n');

  try {
    await pg.query('BEGIN');

    // 0. DB đích phải rỗng
    const tables = ['alerts', 'device_statuses', 'locations', 'devices', 'emergency_contacts', 'relatives', 'users'];
    const existing = {};
    for (const t of tables) {
      existing[t] = Number((await pg.query(`SELECT COUNT(*) AS n FROM ${t}`)).rows[0].n);
    }
    const total = Object.values(existing).reduce((a, b) => a + b, 0);
    if (total > 0) {
      if (!WIPE) {
        throw new Error(
          `PostgreSQL đích đã có dữ liệu (${JSON.stringify(existing)}). ` +
          'Dừng để không trộn/ghi đè. Muốn xóa sạch rồi nhập lại, chạy thêm --wipe.',
        );
      }
      await pg.query(`TRUNCATE ${tables.join(',')} RESTART IDENTITY CASCADE`);
      console.log('Đã xóa dữ liệu cũ ở PostgreSQL (--wipe).\n');
    }

    // 1. users
    const [users] = await my.query('SELECT * FROM users WHERE deleted_at IS NULL ORDER BY id');
    const [{ n: usersAll }] = (await my.query('SELECT COUNT(*) AS n FROM users'))[0];
    const emailSeen = new Set();
    const userRows = users.map((u) => {
      const email = String(u.email).trim().toLowerCase();
      if (emailSeen.has(email)) throw new Error(`Email trùng sau khi viết thường: ${email}`);
      emailSeen.add(email);
      return {
        id: u.id, email, password_hash: u.password_hash, role: u.role, name: u.name, phone: u.phone,
        avatar_url: u.avatar_url, created_at: u.created_at, updated_at: u.updated_at,
      };
    });
    await insertRows(pg, 'users', Object.keys(userRows[0] || { id: 0 }), userRows);
    const userIds = new Set(userRows.map((u) => u.id));
    note('users', usersAll, userRows.length, usersAll - userRows.length, 'đã xóa mềm');

    // 2. relatives
    const [relativesAll] = await my.query('SELECT * FROM relatives ORDER BY id');
    const relatives = relativesAll.filter((r) => !r.deleted_at && userIds.has(r.user_id));
    const relativeRows = relatives.map((r) => {
      const noHome = r.safe_zone_lat == null || r.safe_zone_lng == null || (Number(r.safe_zone_lat) === 0 && Number(r.safe_zone_lng) === 0);
      return {
        id: r.id, user_id: r.user_id, name: r.name, avatar: normalizeAvatar(r.avatar), age: r.age, address: r.address,
        safe_zone_lat: noHome ? null : Number(r.safe_zone_lat),
        safe_zone_lng: noHome ? null : Number(r.safe_zone_lng),
        safe_zone_radius: r.safe_zone_radius == null ? 500 : Number(r.safe_zone_radius),
        created_at: r.created_at, updated_at: r.updated_at,
      };
    });
    if (relativeRows.length) await insertRows(pg, 'relatives', Object.keys(relativeRows[0]), relativeRows);
    const relativeIds = new Set(relativeRows.map((r) => r.id));
    note('relatives', relativesAll.length, relativeRows.length, relativesAll.length - relativeRows.length, 'đã xóa mềm / chủ tài khoản đã xóa');

    // 3. emergency_contacts
    const [contactsAll] = await my.query('SELECT * FROM emergency_contacts ORDER BY id');
    const contactRows = contactsAll
      .filter((c) => !c.deleted_at && relativeIds.has(c.relative_id))
      .map((c) => ({
        id: c.id, relative_id: c.relative_id, name: c.name, phone: c.phone, relationship: c.relationship,
        created_at: c.created_at, updated_at: c.updated_at,
      }));
    if (contactRows.length) await insertRows(pg, 'emergency_contacts', Object.keys(contactRows[0]), contactRows);
    note('emergency_contacts', contactsAll.length, contactRows.length, contactsAll.length - contactRows.length, 'đã xóa mềm / người thân đã xóa');

    // 4. devices (UUID → số nguyên). Gộp các dòng cùng mã thiết bị (bản cũ không ràng buộc unique).
    const [devicesAll] = await my.query('SELECT * FROM devices ORDER BY (last_seen_at IS NULL), last_seen_at DESC, created_at');
    const liveDevices = devicesAll.filter((d) => !d.deleted_at);
    const byCode = new Map(); // mã (viết thường) → { code, uuids[], lastSeen, createdAt, status }
    for (const d of liveDevices) {
      const key = String(d.elderly_id).trim().toLowerCase();
      if (!byCode.has(key)) {
        byCode.set(key, { code: String(d.elderly_id).trim(), uuids: [], lastSeen: null, createdAt: d.created_at, status: d.status });
      }
      const g = byCode.get(key);
      g.uuids.push(d.id);
      if (d.last_seen_at && (!g.lastSeen || d.last_seen_at > g.lastSeen)) g.lastSeen = d.last_seen_at;
      if (d.created_at < g.createdAt) g.createdAt = d.created_at;
    }
    // Người thân có mã thiết bị nhưng thiết bị chưa từng gửi dữ liệu → vẫn tạo thiết bị để ghép
    for (const r of relatives) {
      const code = (r.device_elderly_id || '').trim();
      if (code && !byCode.has(code.toLowerCase())) {
        byCode.set(code.toLowerCase(), { code, uuids: [], lastSeen: null, createdAt: r.created_at, status: 'active' });
      }
    }
    const ownerByCode = new Map();
    for (const r of relatives) {
      const code = (r.device_elderly_id || '').trim().toLowerCase();
      if (code) ownerByCode.set(code, r.id);
    }
    const deviceIdByUuid = new Map();
    let devicesInserted = 0;
    let devicesPaired = 0;
    for (const [key, g] of byCode) {
      const relativeId = ownerByCode.get(key) || null;
      const res = await pg.query(
        `INSERT INTO devices (device_code, relative_id, status, last_seen_at, created_at, updated_at)
         VALUES ($1,$2,$3,$4,$5,$5) RETURNING id`,
        [ownerByCode.has(key) ? relatives.find((r) => r.id === relativeId).device_elderly_id.trim() : g.code, relativeId, g.status, g.lastSeen, g.createdAt],
      );
      g.newId = res.rows[0].id;
      g.uuids.forEach((u) => deviceIdByUuid.set(u, g.newId));
      devicesInserted += 1;
      if (relativeId) devicesPaired += 1;
    }
    note('devices', devicesAll.length, devicesInserted, devicesAll.length - liveDevices.length,
      `đã xóa mềm; đã ghép với người thân: ${devicesPaired}`);

    // 5. locations
    const [locationsAll] = await my.query('SELECT * FROM locations ORDER BY timestamp, created_at');
    const locationRows = locationsAll
      .filter((l) => !l.deleted_at && deviceIdByUuid.has(l.device_id))
      .map((l) => ({
        device_id: deviceIdByUuid.get(l.device_id), latitude: Number(l.latitude), longitude: Number(l.longitude),
        timestamp: l.timestamp, created_at: l.created_at,
      }));
    if (locationRows.length) await insertRows(pg, 'locations', Object.keys(locationRows[0]), locationRows);
    note('locations', locationsAll.length, locationRows.length, locationsAll.length - locationRows.length, 'đã xóa mềm / thiết bị đã xóa');

    // 6. device_statuses
    const [statusesAll] = await my.query('SELECT * FROM device_statuses ORDER BY timestamp, created_at');
    const statusRows = statusesAll
      .filter((s) => !s.deleted_at && deviceIdByUuid.has(s.device_id))
      .map((s) => ({
        device_id: deviceIdByUuid.get(s.device_id), battery_percent: s.battery_percent, heart_rate_bpm: s.heart_rate_bpm,
        spo2_percent: s.spo2_percent, is_online: toBool(s.is_online), timestamp: s.timestamp, created_at: s.created_at,
      }));
    if (statusRows.length) await insertRows(pg, 'device_statuses', Object.keys(statusRows[0]), statusRows);
    note('device_statuses', statusesAll.length, statusRows.length, statusesAll.length - statusRows.length, 'đã xóa mềm / thiết bị đã xóa');

    // 7. alerts. Bản cũ không có device_id, suy ra từ bảng thô sos_alerts / events qua source_type + source_id.
    const sourceDevice = new Map();
    for (const [table, sourceType] of [['sos_alerts', 'sos_alert'], ['events', 'event']]) {
      const [rows] = await my.query(`SELECT id, device_id FROM ${table}`);
      rows.forEach((r) => sourceDevice.set(`${sourceType}:${r.id}`, r.device_id));
    }
    const [alertsAll] = await my.query('SELECT * FROM alerts ORDER BY id');
    const alertRows = alertsAll
      .filter((a) => !a.deleted_at && userIds.has(a.user_id) && (a.relative_id == null || relativeIds.has(a.relative_id)))
      .map((a) => ({
        id: a.id, user_id: a.user_id, relative_id: a.relative_id,
        device_id: deviceIdByUuid.get(sourceDevice.get(`${a.source_type}:${a.source_id}`)) || null,
        type: a.type, urgency: a.urgency, message: a.message, location_name: a.location_name,
        latitude: a.latitude == null ? null : Number(a.latitude), longitude: a.longitude == null ? null : Number(a.longitude),
        timestamp: a.timestamp, acknowledged: toBool(a.acknowledged), is_read: toBool(a.read),
        created_at: a.created_at, updated_at: a.updated_at,
      }));
    if (alertRows.length) await insertRows(pg, 'alerts', Object.keys(alertRows[0]), alertRows);
    note('alerts', alertsAll.length, alertRows.length, alertsAll.length - alertRows.length, 'đã xóa mềm / không có chủ tài khoản / người thân đã xóa');

    // 8. Đặt lại bộ đếm id tự tăng để bản ghi mới không trùng id đã nhập
    for (const t of DRY_RUN ? [] : ['users', 'relatives', 'emergency_contacts', 'alerts']) {
      await pg.query(`SELECT setval(pg_get_serial_sequence('${t}', 'id'), COALESCE((SELECT MAX(id) FROM ${t}), 0) + 1, false)`);
    }

    // 9. Đối chiếu số dòng thực tế trong PostgreSQL
    const after = {};
    for (const t of [...tables].reverse()) {
      after[t] = Number((await pg.query(`SELECT COUNT(*) AS n FROM ${t}`)).rows[0].n);
    }
    for (const row of report) {
      if (after[row.table] !== row.migrated) {
        throw new Error(`Số dòng ${row.table} trong PostgreSQL (${after[row.table]}) khác số đã chèn (${row.migrated})`);
      }
    }

    // 10. Sao chép ảnh avatar đã upload (sao chép, không di chuyển)
    const avatarFiles = relativeRows
      .map((r) => r.avatar)
      .filter((a) => a && a.startsWith('/uploads/avatars/'))
      .map((a) => path.basename(a));
    let copied = 0;
    const missing = [];
    for (const file of avatarFiles) {
      const from = path.join(OLD_UPLOADS, 'avatars', file);
      const to = path.join(NEW_UPLOADS, 'avatars', file);
      if (!fs.existsSync(from)) { missing.push(file); continue; }
      if (!DRY_RUN) {
        fs.mkdirSync(path.dirname(to), { recursive: true });
        fs.copyFileSync(from, to);
      }
      copied += 1;
    }

    // ---------- báo cáo ----------
    console.log('Bảng                  Đọc  Đã nhập  Bỏ qua  Ghi chú');
    for (const r of report) {
      console.log(`${r.table.padEnd(20)} ${String(r.read).padStart(5)} ${String(r.migrated).padStart(8)} ${String(r.skipped).padStart(7)}  ${r.skipped || r.why.includes('ghép') ? r.why : ''}`);
    }
    console.log(`\nAvatar: ${copied}/${avatarFiles.length} file đã ${DRY_RUN ? '(sẽ) ' : ''}sao chép sang ${NEW_UPLOADS}`);
    if (missing.length) console.log(`  Không tìm thấy file: ${missing.join(', ')}`);

    if (DRY_RUN) {
      await pg.query('ROLLBACK');
      console.log('\nDRY-RUN: đã hủy, PostgreSQL không thay đổi.');
    } else {
      await pg.query('COMMIT');
      console.log('\nHoàn tất: đã COMMIT vào PostgreSQL.');
    }
  } catch (err) {
    await pg.query('ROLLBACK').catch(() => {});
    console.error(`\nLỖI: ${err.message}\nĐã ROLLBACK, PostgreSQL không thay đổi.`);
    process.exitCode = 1;
  } finally {
    await my.end();
    await pg.end();
  }
}

main();
