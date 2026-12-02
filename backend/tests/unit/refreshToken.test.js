// Unit test cho phần tạo/băm refresh token và schema validation (không cần DB).
// Chạy: npm run test:unit
const { test } = require('node:test');
const assert = require('node:assert');

// config.js dừng chương trình nếu thiếu biến môi trường, nên gán giá trị giả trước khi require
Object.assign(process.env, {
  PORT: '8081',
  DB_HOST: 'x',
  DB_PORT: '5432',
  DB_NAME: 'x',
  DB_USER: 'x',
  DB_PASSWORD: 'x',
  JWT_SECRET: 'test-secret',
});

const { generateRefreshToken, hashToken } = require('../../src/utils/token');
const { loginSchema, refreshSchema } = require('../../src/modules/auth/authValidation');

test('generateRefreshToken: đủ dài, mỗi lần một giá trị khác nhau', () => {
  const a = generateRefreshToken();
  const b = generateRefreshToken();
  assert.ok(a.length >= 60);
  assert.notStrictEqual(a, b);
});

test('hashToken: cùng token cho cùng hash (64 ký tự hex), khác token khác hash, không lộ token gốc', () => {
  const t = generateRefreshToken();
  assert.strictEqual(hashToken(t), hashToken(t));
  assert.match(hashToken(t), /^[0-9a-f]{64}$/);
  assert.notStrictEqual(hashToken(t), hashToken(`${t}x`));
  assert.ok(!hashToken(t).includes(t));
});

test('loginSchema: remember mặc định false, nhận true', () => {
  const base = { email: 'A@b.com', password: 'x' };
  assert.strictEqual(loginSchema.validate(base).value.remember, false);
  assert.strictEqual(loginSchema.validate({ ...base, remember: true }).value.remember, true);
});

test('refreshSchema: bắt buộc refreshToken, chặn chuỗi quá dài', () => {
  assert.ok(refreshSchema.validate({}).error);
  assert.ok(refreshSchema.validate({ refreshToken: 'a'.repeat(201) }).error);
  assert.ok(!refreshSchema.validate({ refreshToken: 'abc' }).error);
});
