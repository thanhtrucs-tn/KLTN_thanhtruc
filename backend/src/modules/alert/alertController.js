const { Alert, Relative } = require('../../models');
const AppError = require('../../utils/AppError');
const { success } = require('../../utils/response');
const { stopSiren } = require('../device/mqttBridge');

// Mọi API ở đây chạy sau authMiddleware: req.user.id là tài khoản đang đăng nhập.
// JSON mỗi cảnh báo app đọc: id, relativeId, type, urgency, message, locationName,
// latitude, longitude, timestamp, acknowledged, read

// Tìm cảnh báo của chính tài khoản đang đăng nhập (không đọc/sửa được cảnh báo người khác)
async function findOwnAlert(req) {
  const alert = await Alert.findOne({ where: { id: req.params.id, userId: req.user.id } });
  if (!alert) {
    throw new AppError('Không tìm thấy cảnh báo', 404);
  }
  return alert;
}

// GET /api/alerts?limit=100&offset=0
async function list(req, res, next) {
  try {
    const userId = req.user.id;
    const { limit, offset } = req.query;

    const [alerts, unread] = await Promise.all([
      Alert.findAll({
        where: { userId },
        order: [['timestamp', 'DESC'], ['id', 'DESC']],
        limit,
        offset,
      }),
      Alert.count({ where: { userId, read: false } }),
    ]);

    return success(res, alerts, 'Danh sách cảnh báo', 200, { unread });
  } catch (err) {
    next(err);
  }
}

// POST /api/alerts
async function createManual(req, res, next) {
  try {
    const { relativeId } = req.body;

    // Người già phải thuộc tài khoản này, không gắn cảnh báo vào người của tài khoản khác
    if (relativeId) {
      const relative = await Relative.findOne({ where: { id: relativeId, userId: req.user.id } });
      if (!relative) {
        throw new AppError('Không tìm thấy người thân', 404);
      }
    }

    const alert = await Alert.create({
      ...req.body,
      userId: req.user.id,
      timestamp: req.body.timestamp || new Date(),
    });

    return success(res, alert, 'Đã tạo cảnh báo', 201);
  } catch (err) {
    next(err);
  }
}

// PATCH /api/alerts/:id/acknowledge
async function acknowledge(req, res, next) {
  try {
    const alert = await findOwnAlert(req);
    // Xác nhận xử lý cũng là đã đọc: app tự đánh dấu read khi xác nhận,
    // server phải làm giống để mở lại app số cảnh báo chưa đọc không bị lệch.
    await alert.update({ acknowledged: true, read: true });
    // SOS từ thiết bị đã được xử lý thì tắt còi trên hộp
    if (alert.type === 'sos' && alert.deviceId) stopSiren();
    return success(res, alert, 'Đã xác nhận cảnh báo');
  } catch (err) {
    next(err);
  }
}

// PATCH /api/alerts/:id/read
async function markRead(req, res, next) {
  try {
    const alert = await findOwnAlert(req);
    await alert.update({ read: true });
    return success(res, alert, 'Đã đánh dấu đã đọc');
  } catch (err) {
    next(err);
  }
}

// POST /api/alerts/mark-all-read
async function markAllRead(req, res, next) {
  try {
    const [count] = await Alert.update({ read: true }, { where: { userId: req.user.id, read: false } });
    return success(res, { markedRead: count }, 'Đã đánh dấu tất cả là đã đọc');
  } catch (err) {
    next(err);
  }
}

module.exports = { list, createManual, acknowledge, markRead, markAllRead };
