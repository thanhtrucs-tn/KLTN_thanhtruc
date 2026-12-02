// Refresh token: cấp mới, xoay vòng, thu hồi và dọn token hết hạn.
const crypto = require('crypto');
const { Op } = require('sequelize');
const { RefreshToken, User } = require('../../models');
const config = require('../../config/config');
const { generateRefreshToken, hashToken } = require('../../utils/token');
const AppError = require('../../utils/AppError');

const DAY_MS = 24 * 60 * 60 * 1000;
const INVALID_REFRESH = 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại';

// Hạn của refresh token: "Ghi nhớ đăng nhập" = 30 ngày, không ghi nhớ = 1 ngày.
function expiryDate(remember, now = Date.now()) {
  const days = remember ? config.jwt.refreshDays : config.jwt.refreshDaysShort;
  return new Date(now + days * DAY_MS);
}

// Tạo refresh token mới, lưu bản băm vào DB, trả về token gốc để gửi cho app (chỉ lộ 1 lần này).
async function issueRefreshToken(userId, { remember, familyId, userAgent } = {}) {
  const raw = generateRefreshToken();
  await RefreshToken.create({
    userId,
    tokenHash: hashToken(raw),
    familyId: familyId || crypto.randomUUID(),
    remember: Boolean(remember),
    expiresAt: expiryDate(remember),
    userAgent: userAgent ? String(userAgent).slice(0, 255) : null,
  });
  return raw;
}

// Đổi refresh token cũ lấy cặp mới (xoay vòng), đồng thời gia hạn thêm 30 ngày (phiên trượt).
// Mọi lý do thất bại đều trả cùng một thông báo 401 để không lộ chi tiết cho người ngoài.
async function rotateRefreshToken(rawToken, userAgent) {
  const current = await RefreshToken.findOne({ where: { tokenHash: hashToken(rawToken) } });
  if (!current) {
    throw new AppError(INVALID_REFRESH, 401);
  }

  // Token đã thu hồi mà vẫn bị đem ra dùng = có thể bị đánh cắp.
  // Thu hồi cả chuỗi phiên để kẻ cầm bản sao cũng mất quyền.
  if (current.revokedAt) {
    await RefreshToken.update(
      { revokedAt: new Date() },
      { where: { familyId: current.familyId, revokedAt: null } },
    );
    throw new AppError(INVALID_REFRESH, 401);
  }

  if (current.expiresAt.getTime() <= Date.now()) {
    throw new AppError(INVALID_REFRESH, 401);
  }

  const user = await User.findByPk(current.userId);
  if (!user) {
    throw new AppError(INVALID_REFRESH, 401);
  }

  // Thu hồi token cũ, cấp token mới cùng family. Điều kiện revokedAt = null để hai request
  // refresh cùng lúc không cùng thành công (chỉ request thắng mới được cấp token mới).
  const [changed] = await RefreshToken.update(
    { revokedAt: new Date() },
    { where: { id: current.id, revokedAt: null } },
  );
  if (changed === 0) {
    throw new AppError(INVALID_REFRESH, 401);
  }

  const refreshToken = await issueRefreshToken(user.id, {
    remember: current.remember,
    familyId: current.familyId,
    userAgent,
  });
  return { user, refreshToken };
}

// Đăng xuất: thu hồi token này. Không tìm thấy cũng không báo lỗi (gọi lại nhiều lần vẫn ổn).
// Chỉ ai giữ token gốc mới hủy được, nên không cần kiểm tra thêm danh tính.
async function revokeRefreshToken(rawToken) {
  await RefreshToken.update(
    { revokedAt: new Date() },
    { where: { tokenHash: hashToken(rawToken), revokedAt: null } },
  );
}

// Xoá các token đã hết hạn hơn 7 ngày. Gọi khi server khởi động, đủ để bảng không phình mãi.
async function purgeExpired() {
  await RefreshToken.destroy({
    where: { expiresAt: { [Op.lt]: new Date(Date.now() - 7 * DAY_MS) } },
  });
}

module.exports = {
  expiryDate,
  issueRefreshToken,
  rotateRefreshToken,
  revokeRefreshToken,
  purgeExpired,
};
