// Kiểm tra phần đọc tin MQTT của ESP32 (không cần broker hay database)
require('../../src/config/config');
const test = require('node:test');
const assert = require('node:assert');
const { parseAlert, parseLocation } = require('../../src/modules/device/mqttBridge');

const send = (data) => Buffer.from(JSON.stringify(data));
const sos = { device_id: 'SOS_BOX_01', status: 'EMERGENCY_SOS', lat: 10.7, lng: 106.6 };

test('SOS có GPS thì giữ tọa độ', () => {
  assert.deepStrictEqual(parseAlert(send({ ...sos, gps_fix: true, msg: 'x' })), {
    deviceCode: 'SOS_BOX_01', latitude: 10.7, longitude: 106.6,
  });
});

test('SOS chưa fix GPS thì bỏ tọa độ mặc định', () => {
  const result = parseAlert(send({ ...sos, gps_fix: false }));
  assert.strictEqual(result.latitude, null);
  assert.strictEqual(result.longitude, null);
});

test('Tin sai định dạng bị bỏ qua', () => {
  assert.strictEqual(parseAlert(Buffer.from('OFF')), null);
  assert.strictEqual(parseAlert(send({ ...sos, status: 'KHAC' })), null);
  assert.strictEqual(parseLocation(send({ lat: 10, lng: 106 })), null);
  assert.strictEqual(parseLocation(send({ device_id: 'A', battery: 150 })), null);
});

test('Tin định kỳ không GPS, không pin vẫn hợp lệ', () => {
  assert.deepStrictEqual(parseLocation(send({ device_id: 'SOS_BOX_01', gps_fix: false })), {
    deviceCode: 'SOS_BOX_01', battery: null, latitude: null, longitude: null,
  });
});

test('Tin định kỳ có GPS và pin', () => {
  const result = parseLocation(send({ device_id: 'SOS_BOX_01', lat: 10.7, lng: 106.6, sats: 7, battery: 80 }));
  assert.strictEqual(result.battery, 80);
  assert.strictEqual(result.latitude, 10.7);
});
