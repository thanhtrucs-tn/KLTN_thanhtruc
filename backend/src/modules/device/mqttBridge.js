// Cầu nối MQTT: nghe tin của ESP32 (SOS, vị trí/trạng thái), lưu vào DB rồi báo cho app.
const mqtt = require('mqtt');
const Joi = require('joi');
const { Op } = require('sequelize');
const config = require('../../config/config');
const { Alert, Location, DeviceStatus } = require('../../models');
const deviceDataService = require('./deviceDataService');
const { emitToUser } = require('../../sockets/socketHandler');

// Thiết bị gửi lặp trong khoảng này thì chỉ tính là một lần SOS
const DUPLICATE_MS = 30 * 1000;
// Thiết bị im lặng quá khoảng này thì coi là mất kết nối (ESP32 gửi mỗi 5 giây)
const OFFLINE_MS = 30 * 1000;
// Hẹn giờ báo mất kết nối, mỗi thiết bị một cái
const offlineTimers = new Map();

const base = {
  device_id: Joi.string().trim().max(100).required(),
  lat: Joi.number().min(-90).max(90),
  lng: Joi.number().min(-180).max(180),
  gps_fix: Joi.boolean(),
};

const alertSchema = Joi.object({
  ...base,
  status: Joi.string().valid('EMERGENCY_SOS').required(),
}).unknown(true);

const locationSchema = Joi.object({
  ...base,
  // % pin, chỉ có khi hộp đã nối mạch đo pin
  battery: Joi.number().integer().min(0).max(100),
}).unknown(true);

// Đọc JSON và kiểm tra. Tin sai định dạng thì trả về null.
function parseMessage(raw, schema) {
  let json;
  try {
    json = JSON.parse(raw.toString());
  } catch (err) {
    return null;
  }
  const { error, value } = schema.validate(json);
  return error ? null : value;
}

// GPS chưa bắt được thì tọa độ (nếu có) chỉ là mặc định, không dùng
function coordinates(value) {
  const hasFix = value.gps_fix !== false && value.lat !== undefined && value.lng !== undefined;
  return {
    latitude: hasFix ? value.lat : null,
    longitude: hasFix ? value.lng : null,
  };
}

function parseAlert(raw) {
  const value = parseMessage(raw, alertSchema);
  return value && { deviceCode: value.device_id, ...coordinates(value) };
}

function parseLocation(raw) {
  const value = parseMessage(raw, locationSchema);
  return value && { deviceCode: value.device_id, battery: value.battery ?? null, ...coordinates(value) };
}

// Ghi nhận thiết bị vừa gửi tin, trả về thiết bị và chủ sở hữu (null nếu chưa ghép)
async function resolveDevice(deviceCode, timestamp) {
  const device = await deviceDataService.findOrCreateDevice(deviceCode);
  await deviceDataService.touchLastSeen(device, timestamp);
  const owner = await deviceDataService.findOwner(device);
  return { device, owner };
}

async function handleAlert({ deviceCode, latitude, longitude }) {
  const timestamp = new Date();
  const { device, owner } = await resolveDevice(deviceCode, timestamp);
  if (!owner) {
    console.warn(`MQTT: thiết bị ${deviceCode} chưa ghép với người thân nào`);
    return;
  }

  const recent = await Alert.findOne({
    where: {
      deviceId: device.id,
      type: 'sos',
      acknowledged: false,
      timestamp: { [Op.gte]: new Date(timestamp - DUPLICATE_MS) },
    },
  });
  if (recent) return;

  const alert = await deviceDataService.createAlertFromDevice({
    device, owner, type: 'sos', urgency: 'critical', message: 'SOS khẩn cấp',
    latitude, longitude, timestamp,
  });
  emitToUser(owner.userId, 'sos:alert', {
    alertId: alert.id,
    relativeId: owner.relative.id,
    deviceId: deviceCode,
    type: 'SOS',
    message: alert.message,
    latitude,
    longitude,
    timestamp: alert.timestamp,
  });
  console.log(`MQTT: đã tạo cảnh báo SOS #${alert.id} từ ${deviceCode}`);
}

// Lưu và báo trạng thái kết nối. battery = undefined thì giữ mức pin đã biết.
async function setOnline(device, owner, isOnline, battery) {
  const timestamp = new Date();
  const latest = await DeviceStatus.findOne({
    where: { deviceId: device.id },
    order: [['timestamp', 'DESC'], ['id', 'DESC']],
  });
  const batteryPercent = battery === undefined ? latest?.batteryPercent ?? null : battery;

  // Chỉ ghi DB khi có thay đổi, tránh cứ 5 giây lại thêm một dòng
  if (!latest || latest.isOnline !== isOnline || latest.batteryPercent !== batteryPercent) {
    await DeviceStatus.create({ deviceId: device.id, batteryPercent, isOnline, timestamp });
    console.log(`MQTT: ${device.deviceCode} ${isOnline ? 'đang kết nối' : 'mất kết nối'}`);
  }
  emitToUser(owner.userId, 'device:status', {
    relativeId: owner.relative.id,
    elderlyId: device.deviceCode,
    batteryPercent,
    isOnline,
    timestamp,
  });
}

async function handleLocation({ deviceCode, battery, latitude, longitude }) {
  const timestamp = new Date();
  const { device, owner } = await resolveDevice(deviceCode, timestamp);
  if (!owner) return;

  await setOnline(device, owner, true, battery);
  clearTimeout(offlineTimers.get(device.id));
  offlineTimers.set(device.id, setTimeout(() => {
    setOnline(device, owner, false).catch((err) => console.error('MQTT:', err.message));
  }, OFFLINE_MS));

  if (latitude === null) return;
  await Location.create({ deviceId: device.id, latitude, longitude, timestamp });
  emitToUser(owner.userId, 'device:location', {
    relativeId: owner.relative.id,
    elderlyId: device.deviceCode,
    latitude,
    longitude,
    timestamp,
  });
}

let client = null;

function startMqttBridge() {
  const { url, alertTopic, locationTopic } = config.deviceMqtt;
  if (!url) return;
  client = mqtt.connect(url);
  client.on('connect', () => {
    // Không in tên đăng nhập/mật khẩu nằm trong URL ra log
    const safeUrl = url.replace(/\/\/[^@/]*@/, '//***@');
    console.log(`MQTT: đã nối ${safeUrl}, đang nghe ${alertTopic} và ${locationTopic}`);
    client.subscribe([alertTopic, locationTopic]);
  });
  client.on('error', (err) => console.error('MQTT lỗi:', err.message));
  client.on('message', async (topic, raw, packet) => {
    // Tin retained là tin cũ broker giữ lại, không phải tin thiết bị vừa gửi
    if (packet.retain) return;
    const isLocation = topic === locationTopic;
    const data = isLocation ? parseLocation(raw) : parseAlert(raw);
    if (!data) {
      console.warn(`MQTT: bỏ qua tin sai định dạng trên ${topic}`);
      return;
    }
    try {
      await (isLocation ? handleLocation(data) : handleAlert(data));
    } catch (err) {
      console.error('MQTT: không xử lý được tin:', err.message);
    }
  });
}

// Gửi lệnh bật/tắt còi về thiết bị. Trả về false nếu chưa nối được broker hoặc gửi lỗi.
// Không đặt retain, nếu không thiết bị sẽ nhận lại lệnh cũ mỗi lần nối lại.
function setSiren(on) {
  if (!client || !client.connected) return Promise.resolve(false);
  return new Promise((resolve) => {
    client.publish(config.deviceMqtt.commandTopic, on ? 'ON' : 'OFF', { qos: 1 }, (err) => resolve(!err));
  });
}

// Gửi lệnh tắt còi (khi xác nhận cảnh báo SOS)
function stopSiren() {
  setSiren(false);
}

module.exports = { startMqttBridge, setSiren, stopSiren, parseAlert, parseLocation };
