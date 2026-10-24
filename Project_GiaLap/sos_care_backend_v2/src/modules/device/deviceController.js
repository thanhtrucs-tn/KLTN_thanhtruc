const { Location, DeviceStatus } = require('../../models');
const deviceDataService = require('./deviceDataService');
const { emitToUser } = require('../../sockets/socketHandler');
const { success } = require('../../utils/response');

// 5 API nhận dữ liệu từ thiết bị (simulator). Không cần đăng nhập, chỉ qua deviceAuthMiddleware.
// Mã thiết bị: req.body.elderlyId || req.body.deviceId
// Response app/simulator đang đọc: { id, timestamp } với status 201
//
// Lưu DB xong thì báo realtime cho app bằng emitToUser(owner.userId, tên sự kiện, payload).
// Payload có đúng các field app Flutter đọc (device_event_service.dart).
// Thiết bị chưa ghép (owner null) thì không emit.

// Bước đầu của cả 5 API: tìm (hoặc tạo) thiết bị, ghi nhận lần cuối thấy, tìm chủ sở hữu.
async function resolveDevice(body) {
  const device = await deviceDataService.findOrCreateDevice(body.elderlyId || body.deviceId);
  await deviceDataService.touchLastSeen(device, body.timestamp);
  const owner = await deviceDataService.findOwner(device);
  return { device, owner };
}

// Trạng thái mới nhất của thiết bị (null nếu chưa có)
function findLatestStatus(deviceId) {
  return DeviceStatus.findOne({
    where: { deviceId },
    order: [['timestamp', 'DESC'], ['id', 'DESC']],
  });
}

// SOS và sự kiện (té ngã, nhịp tim, SpO2) giống nhau: tạo cảnh báo rồi phát qua socket.
async function handleAlertRequest(req, res, { type, urgency, message, socketEvent, ackMessage }) {
  const { latitude, longitude, timestamp } = req.body;
  const { device, owner } = await resolveDevice(req.body);

  if (!owner) {
    console.warn(`Thiết bị ${device.deviceCode} chưa ghép với người thân nào, không tạo cảnh báo (${type})`);
    return success(
      res,
      { id: null, timestamp, delivered: false },
      `${ackMessage} nhưng thiết bị chưa được ghép với người thân nào`,
      201,
    );
  }

  const alert = await deviceDataService.createAlertFromDevice({
    device, owner, type, urgency, message, latitude, longitude, timestamp,
  });

  emitToUser(owner.userId, socketEvent, {
    alertId: alert.id,
    relativeId: owner.relative.id,
    deviceId: device.deviceCode,
    type: req.body.type,
    message: alert.message,
    latitude,
    longitude,
    timestamp: alert.timestamp,
  });

  return success(res, { id: alert.id, timestamp: alert.timestamp }, ackMessage, 201);
}

// POST /api/sos
async function receiveSos(req, res, next) {
  try {
    return await handleAlertRequest(req, res, {
      type: 'sos',
      urgency: 'critical',
      message: 'SOS khẩn cấp',
      socketEvent: 'sos:alert',
      ackMessage: 'Đã nhận SOS',
    });
  } catch (err) {
    next(err);
  }
}

// POST /api/events   (FALL_DETECTED, HEART_RATE_ALERT, SPO2_ALERT)
async function receiveEvent(req, res, next) {
  try {
    const mapping = deviceDataService.EVENT_ALERT_MAP[req.body.type];
    return await handleAlertRequest(req, res, {
      type: mapping.type,
      urgency: mapping.urgency,
      message: mapping.message,
      socketEvent: mapping.socketEvent,
      ackMessage: 'Đã nhận sự kiện',
    });
  } catch (err) {
    next(err);
  }
}

// POST /api/location
async function receiveLocation(req, res, next) {
  try {
    const { latitude, longitude, timestamp } = req.body;
    const { device, owner } = await resolveDevice(req.body);

    const location = await Location.create({ deviceId: device.id, latitude, longitude, timestamp });

    if (owner) {
      emitToUser(owner.userId, 'device:location', {
        relativeId: owner.relative.id,
        elderlyId: device.deviceCode,
        latitude,
        longitude,
        timestamp: location.timestamp,
      });
    }

    return success(res, { id: location.id, timestamp: location.timestamp }, 'Đã nhận vị trí', 201);
  } catch (err) {
    next(err);
  }
}

// Lưu một dòng trạng thái rồi báo cho app. Dùng chung cho /device/status và /device/battery.
async function saveStatus(res, { device, owner, values, timestamp, message }) {
  const status = await DeviceStatus.create({ deviceId: device.id, ...values, timestamp });

  if (owner) {
    emitToUser(owner.userId, 'device:status', {
      relativeId: owner.relative.id,
      elderlyId: device.deviceCode,
      batteryPercent: status.batteryPercent,
      heartRateBpm: status.heartRateBpm,
      spo2Percent: status.spo2Percent,
      temperatureC: status.temperatureC,
      isOnline: status.isOnline,
      timestamp: status.timestamp,
    });
  }

  return success(res, { id: status.id, timestamp: status.timestamp }, message, 201);
}

// POST /api/device/status
async function receiveStatus(req, res, next) {
  try {
    const { batteryPercent, heartRateBpm, spo2Percent, temperatureC, isOnline, timestamp } = req.body;
    const { device, owner } = await resolveDevice(req.body);

    // Thiết bị không gửi isOnline thì giữ trạng thái cũ (lần đầu thì coi là đang online),
    // để một gói tin thiếu field không biến thiết bị đang offline thành online.
    let online = isOnline;
    if (online === undefined) {
      const latest = await findLatestStatus(device.id);
      online = latest ? latest.isOnline : true;
    }

    return await saveStatus(res, {
      device,
      owner,
      timestamp,
      message: 'Đã nhận trạng thái thiết bị',
      values: {
        batteryPercent,
        heartRateBpm: heartRateBpm ?? null,
        spo2Percent: spo2Percent ?? null,
        temperatureC: temperatureC ?? null,
        isOnline: online,
      },
    });
  } catch (err) {
    next(err);
  }
}

// POST /api/device/battery   (chỉ có mức pin)
async function receiveBattery(req, res, next) {
  try {
    const { batteryPercent, timestamp } = req.body;
    const { device, owner } = await resolveDevice(req.body);

    // Nhịp tim, SpO2, nhiệt độ, online lấy từ trạng thái mới nhất để cập nhật pin không ghi đè chúng thành null.
    const latest = await findLatestStatus(device.id);

    return await saveStatus(res, {
      device,
      owner,
      timestamp,
      message: 'Đã nhận mức pin',
      values: {
        batteryPercent,
        heartRateBpm: latest ? latest.heartRateBpm : null,
        spo2Percent: latest ? latest.spo2Percent : null,
        temperatureC: latest ? latest.temperatureC : null,
        isOnline: latest ? latest.isOnline : true,
      },
    });
  } catch (err) {
    next(err);
  }
}

module.exports = { receiveSos, receiveEvent, receiveLocation, receiveStatus, receiveBattery };
