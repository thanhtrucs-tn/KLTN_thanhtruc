const fs = require('fs');
const path = require('path');
const { sequelize, Relative, EmergencyContact, Device, Location, DeviceStatus } = require('../../models');
const { AVATAR_DIR } = require('../../middleware/uploadMiddleware');
const AppError = require('../../utils/AppError');
const { setSiren } = require('../device/mqttBridge');
const { success } = require('../../utils/response');

// Mọi API ở đây đều chạy sau authMiddleware, nên req.user.id là id tài khoản đang đăng nhập.
// Luôn lọc theo userId để một tài khoản không đọc/sửa được người già của tài khoản khác.

const AVATAR_URL_PREFIX = '/uploads/avatars/';

// Lấy kèm liên hệ khẩn cấp và thiết bị đang ghép
const WITH_CONTACTS_AND_DEVICE = ['contacts', 'device'];

// Chuyển 1 người già (kèm contacts, device) thành đúng dạng JSON mà app Flutter đọc.
// list, getById, create, update, uploadAvatar đều trả về dạng này.
async function toRelativeResponse(relative) {
  const device = relative.device;

  // Vị trí và trạng thái mới nhất của thiết bị đang ghép (nếu có)
  let latestLocation = null;
  let latestStatus = null;
  if (device) {
    const order = [['timestamp', 'DESC'], ['id', 'DESC']];
    [latestLocation, latestStatus] = await Promise.all([
      Location.findOne({ where: { deviceId: device.id }, order }),
      DeviceStatus.findOne({ where: { deviceId: device.id }, order }),
    ]);
  }

  const contacts = [...(relative.contacts || [])].sort((a, b) => a.id - b.id);

  return {
    id: relative.id,
    userId: relative.userId,
    name: relative.name,
    avatar: relative.avatar,
    age: relative.age,
    address: relative.address,
    safeZoneRadius: relative.safeZoneRadius,
    safeZoneLat: relative.safeZoneLat,
    safeZoneLng: relative.safeZoneLng,
    deviceElderlyId: device ? device.deviceCode : null,
    wearableDevice: device ? device.deviceCode : null,
    contacts: contacts.map((c) => ({
      id: c.id,
      name: c.name,
      phone: c.phone,
      relationship: c.relationship,
    })),
    latestLocation: latestLocation
      ? {
          latitude: latestLocation.latitude,
          longitude: latestLocation.longitude,
          timestamp: latestLocation.timestamp,
        }
      : null,
    latestStatus: latestStatus
      ? {
          batteryPercent: latestStatus.batteryPercent,
          heartRateBpm: latestStatus.heartRateBpm,
          spo2Percent: latestStatus.spo2Percent,
          temperatureC: latestStatus.temperatureC,
          isOnline: latestStatus.isOnline,
          timestamp: latestStatus.timestamp,
        }
      : null,
  };
}

// Tìm người già của chính tài khoản đang đăng nhập; không có (hoặc của người khác) → 404
async function findOwnRelative(id, userId, options = {}) {
  const relative = await Relative.findOne({ where: { id, userId }, ...options });
  if (!relative) {
    throw new AppError('Không tìm thấy người thân', 404);
  }
  return relative;
}

// Lấy lại người già kèm contacts + device để trả về cho app
async function loadFull(id, userId) {
  return findOwnRelative(id, userId, { include: WITH_CONTACTS_AND_DEVICE });
}

// Avatar luôn lưu dạng đường dẫn tương đối (/uploads/avatars/...), app tự ghép host theo base URL.
// Bản app cũ gửi lại nguyên URL tuyệt đối (http://localhost:8081/uploads/...) sẽ làm ảnh hỏng
// khi đổi host/cổng, nên cắt phần host đi. URL ngoài (ảnh trên mạng) giữ nguyên.
function normalizeAvatar(avatar) {
  if (!avatar) return null;
  const match = /^https?:\/\/[^/]+(\/uploads\/avatars\/[^?#]+)/.exec(avatar);
  return match ? match[1] : avatar;
}

// Chỉ xóa file avatar do chính tài khoản này upload (tên file bắt đầu bằng <userId>_),
// để không ai xóa được ảnh của người khác bằng cách trỏ avatar vào file đó.
function deleteUploadedAvatar(avatar, userId) {
  if (!avatar || !avatar.startsWith(AVATAR_URL_PREFIX)) return;
  const filename = path.basename(avatar);
  if (!filename.startsWith(`${userId}_`)) return;
  fs.unlink(path.join(AVATAR_DIR, filename), () => {});
}

// Tách body thành: thông tin người già, danh sách liên hệ, mã thiết bị.
// deviceCode: undefined = không đổi, '' hoặc null = bỏ ghép, chuỗi khác = ghép thiết bị đó.
function splitPayload(body) {
  const { contacts, deviceElderlyId, wearableDevice, ...info } = body;

  const rawCode = deviceElderlyId !== undefined ? deviceElderlyId : wearableDevice;
  const deviceCode = rawCode === undefined ? undefined : (rawCode || null);

  if (info.avatar !== undefined) info.avatar = normalizeAvatar(info.avatar);
  if (info.address === '') info.address = null;
  // Cột bán kính không nhận null, bỏ qua nếu app gửi null
  if (info.safeZoneRadius === null) delete info.safeZoneRadius;

  return { info, contacts, deviceCode };
}

function toContactRows(relativeId, contacts) {
  return contacts.map((c) => ({
    relativeId,
    name: c.name,
    phone: c.phone,
    relationship: c.relationship || null,
  }));
}

// App gửi cả danh sách liên hệ mỗi lần sửa → xóa hết liên hệ cũ rồi tạo lại
async function replaceContacts(relativeId, contacts, transaction) {
  await EmergencyContact.destroy({ where: { relativeId }, transaction });
  if (contacts.length > 0) {
    await EmergencyContact.bulkCreate(toContactRows(relativeId, contacts), { transaction });
  }
}

// Ghép thiết bị có mã deviceCode cho người già. deviceCode rỗng = bỏ ghép.
async function pairDevice(relative, deviceCode, transaction) {
  const current = await Device.findOne({ where: { relativeId: relative.id }, transaction });
  if (current && current.deviceCode === deviceCode) return; // đã ghép đúng thiết bị này rồi

  // Bỏ ghép thiết bị cũ (mỗi người già chỉ ghép được 1 thiết bị)
  if (current) await current.update({ relativeId: null }, { transaction });
  if (!deviceCode) return;

  const [device] = await Device.findOrCreate({ where: { deviceCode }, transaction });
  if (device.relativeId && device.relativeId !== relative.id) {
    throw new AppError('Thiết bị đã được ghép với người khác', 409);
  }
  await device.update({ relativeId: relative.id }, { transaction });
}

// GET /api/relatives
async function list(req, res, next) {
  try {
    const relatives = await Relative.findAll({
      where: { userId: req.user.id },
      include: WITH_CONTACTS_AND_DEVICE,
      order: [['createdAt', 'ASC'], ['id', 'ASC']],
    });
    const data = await Promise.all(relatives.map(toRelativeResponse));
    return success(res, data, 'Danh sách người thân');
  } catch (err) {
    next(err);
  }
}

// GET /api/relatives/:id
async function getById(req, res, next) {
  try {
    const relative = await loadFull(req.params.id, req.user.id);
    return success(res, await toRelativeResponse(relative));
  } catch (err) {
    next(err);
  }
}

// POST /api/relatives
async function create(req, res, next) {
  try {
    const { info, contacts, deviceCode } = splitPayload(req.body);

    // Một transaction: ghép thiết bị bị từ chối (409) thì người già cũng không bị tạo dở dang
    const relativeId = await sequelize.transaction(async (transaction) => {
      const relative = await Relative.create({ ...info, userId: req.user.id }, { transaction });
      if (contacts && contacts.length > 0) {
        await EmergencyContact.bulkCreate(toContactRows(relative.id, contacts), { transaction });
      }
      if (deviceCode) {
        await pairDevice(relative, deviceCode, transaction);
      }
      return relative.id;
    });

    const relative = await loadFull(relativeId, req.user.id);
    return success(res, await toRelativeResponse(relative), 'Đã thêm người thân', 201);
  } catch (err) {
    next(err);
  }
}

// PUT /api/relatives/:id
async function update(req, res, next) {
  try {
    const { info, contacts, deviceCode } = splitPayload(req.body);
    let replacedAvatar = null;

    await sequelize.transaction(async (transaction) => {
      const relative = await findOwnRelative(req.params.id, req.user.id, { transaction });

      if (info.avatar !== undefined && info.avatar !== relative.avatar) {
        replacedAvatar = relative.avatar;
      }
      await relative.update(info, { transaction });

      if (contacts !== undefined) {
        await replaceContacts(relative.id, contacts, transaction);
      }
      if (deviceCode !== undefined) {
        await pairDevice(relative, deviceCode, transaction);
      }
    });

    // Xóa file ảnh cũ sau khi đã lưu thành công
    deleteUploadedAvatar(replacedAvatar, req.user.id);

    const relative = await loadFull(req.params.id, req.user.id);
    return success(res, await toRelativeResponse(relative), 'Đã cập nhật người thân');
  } catch (err) {
    next(err);
  }
}

// DELETE /api/relatives/:id
async function remove(req, res, next) {
  try {
    const relative = await findOwnRelative(req.params.id, req.user.id);
    const avatar = relative.avatar;

    // DB tự xóa contacts, alerts (CASCADE) và bỏ ghép thiết bị (SET NULL)
    await relative.destroy();
    deleteUploadedAvatar(avatar, req.user.id);

    return success(res, null, 'Đã xóa người thân');
  } catch (err) {
    next(err);
  }
}

// PUT /api/relatives/:id/avatar   (multipart/form-data, field "avatar")
// uploadMiddleware đã lưu file vào public/uploads/avatars, thông tin file nằm trong req.file
async function uploadAvatar(req, res, next) {
  const uploadedPath = req.file ? req.file.path : null;
  let saved = false;

  try {
    if (!req.file) {
      throw new AppError('Vui lòng chọn một ảnh', 400);
    }

    const relative = await findOwnRelative(req.params.id, req.user.id);
    const oldAvatar = relative.avatar;

    await relative.update({ avatar: `${AVATAR_URL_PREFIX}${req.file.filename}` });
    saved = true;
    deleteUploadedAvatar(oldAvatar, req.user.id);

    const full = await loadFull(relative.id, req.user.id);
    return success(res, await toRelativeResponse(full), 'Đã cập nhật ảnh đại diện');
  } catch (err) {
    // Không có người già hợp lệ / lỗi DB: dọn file vừa upload để không để rác trên đĩa
    if (uploadedPath && !saved) fs.unlink(uploadedPath, () => {});
    next(err);
  }
}

// POST /api/relatives/:id/siren   body { on: true | false }
async function siren(req, res, next) {
  try {
    const relative = await findOwnRelative(req.params.id, req.user.id, { include: 'device' });
    if (!relative.device) {
      throw new AppError('Người thân chưa ghép thiết bị', 409);
    }
    const { on } = req.body;
    // Thiết bị mất kết nối sẽ không nhận được lệnh bật. Lệnh tắt thì cứ gửi.
    if (on) {
      const status = await DeviceStatus.findOne({
        where: { deviceId: relative.device.id },
        order: [['timestamp', 'DESC'], ['id', 'DESC']],
      });
      if (!status || !status.isOnline) {
        throw new AppError('Thiết bị đang mất kết nối', 409);
      }
    }
    if (!(await setSiren(on))) {
      throw new AppError('Máy chủ chưa gửi được lệnh tới thiết bị', 503);
    }
    return success(res, { on }, on ? 'Đã gửi lệnh bật còi' : 'Đã gửi lệnh tắt còi');
  } catch (err) {
    next(err);
  }
}

module.exports = { list, getById, create, update, remove, uploadAvatar, siren };
