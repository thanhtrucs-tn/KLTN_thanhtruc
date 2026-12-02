const { test } = require('node:test');
const assert = require('node:assert/strict');
const { verifyGoogleIdToken } = require('../../src/modules/auth/googleTokenService');

const CLIENT = 'abc.apps.googleusercontent.com';
const good = {
  aud: CLIENT,
  iss: 'https://accounts.google.com',
  email: 'Lun.Nguyen@gmail.com',
  email_verified: 'true',
  name: 'Lun',
};

const fakeFetch = (body, ok = true) => async () => ({ ok, json: async () => body });

const run = (body, ok = true, clientId = CLIENT) =>
  verifyGoogleIdToken('token', { clientId, fetchImpl: fakeFetch(body, ok) });

test('token hợp lệ trả email viết thường và tên', async () => {
  assert.deepEqual(await run(good), { email: 'lun.nguyen@gmail.com', name: 'Lun' });
});

test('token cấp cho app khác bị từ chối', async () => {
  await assert.rejects(run({ ...good, aud: 'app-khac' }), { statusCode: 401 });
});

test('email chưa xác minh bị từ chối', async () => {
  await assert.rejects(run({ ...good, email_verified: 'false' }), { statusCode: 401 });
});

test('người cấp không phải Google bị từ chối', async () => {
  await assert.rejects(run({ ...good, iss: 'https://evil.example' }), { statusCode: 401 });
});

test('Google báo token sai thì trả 401', async () => {
  await assert.rejects(run({}, false), { statusCode: 401 });
});

test('chưa cấu hình GOOGLE_CLIENT_ID thì báo 503', async () => {
  await assert.rejects(run(good, true, ''), { statusCode: 503 });
});

test('không gọi được Google thì báo 502', async () => {
  const fetchImpl = async () => {
    throw new Error('offline');
  };
  await assert.rejects(verifyGoogleIdToken('t', { clientId: CLIENT, fetchImpl }), { statusCode: 502 });
});
