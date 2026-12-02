// Xử lý đăng ký, đăng nhập (mật khẩu hoặc Google), làm mới phiên, đăng xuất và hồ sơ.
const fs = require('fs');
const path = require('path');
const bcrypt = require('bcryptjs');
const { User } = require('../../models');
const { signToken } = require('../../utils/token');
const {
  issueRefreshToken,
  rotateRefreshToken,
  revokeRefreshToken,
} = require('./refreshTokenService');
const { verifyGoogleIdToken } = require('./googleTokenService');
const AppError = require('../../utils/AppError');
const { success } = require('../../utils/response');
const { AVATAR_DIR } = require('../../middleware/uploadMiddleware');

const AVATAR_URL_PREFIX = '/uploads/avatars/';

// Số vòng băm của bcrypt. Càng lớn càng khó dò mật khẩu nhưng càng chậm. 10 là mức phổ biến.
// Tài khoản cũ băm bằng 12 vòng vẫn đăng nhập bình thường (số vòng nằm trong chính chuỗi hash).
const SALT_ROUNDS = 10;

// Khi email không tồn tại vẫn băm so một lần với hash này,
// để thời gian phản hồi không tiết lộ email nào đã đăng ký.
const DUMMY_HASH = bcrypt.hashSync('dummy-password-for-timing', SALT_ROUNDS);

const INVALID_CREDENTIALS = 'Email hoặc mật khẩu không đúng';

// Chuyển 1 user thành đúng dạng JSON app Flutter đọc (auth_service.dart → _toProfile).
// register, login, getProfile, updateProfile đều trả user theo dạng này.
// Chỉ lấy đúng các field này, không bao giờ trả passwordHash.
function toUserResponse(user) {
  return {
    id: user.id,
    email: user.email,
    role: user.role,
    name: user.name,
    phone: user.phone,
    avatarUrl: user.avatarUrl,
  };
}

// '' (app xóa trường) được lưu thành null
function emptyToNull(value) {
  return value === '' ? null : value;
}

// POST /api/auth/register   body: { email, password, name, phone }
async function register(req, res, next) {
  try {
    const { email, password, name, phone } = req.body;

    const existing = await User.findOne({ where: { email } });
    if (existing) {
      throw new AppError('Email đã được sử dụng', 409);
    }

    const passwordHash = await bcrypt.hash(password, SALT_ROUNDS);
    // Ghi rõ role: 'caregiver', không lấy role từ req.body
    const user = await User.create({
      email,
      passwordHash,
      name: emptyToNull(name),
      phone: emptyToNull(phone),
      role: 'caregiver',
    });

    const token = signToken(user);
    const refreshToken = await issueRefreshToken(user.id, {
      remember: req.body.remember,
      userAgent: req.get('user-agent'),
    });
    return success(res, { user: toUserResponse(user), token, refreshToken }, 'Đăng ký thành công', 201);
  } catch (err) {
    next(err);
  }
}

// POST /api/auth/login   body: { email, password }
async function login(req, res, next) {
  try {
    const { email, password } = req.body;

    // Phải dùng scope này, vì mặc định model User không lấy cột passwordHash
    const user = await User.scope('withPassword').findOne({ where: { email } });

    // Không có user và sai mật khẩu dùng CHUNG một câu thông báo,
    // để người ngoài không dò được email nào đã đăng ký.
    const ok = await bcrypt.compare(password, user ? user.passwordHash : DUMMY_HASH);
    if (!user || !ok) {
      throw new AppError(INVALID_CREDENTIALS, 401);
    }

    const token = signToken(user);
    const refreshToken = await issueRefreshToken(user.id, {
      remember: req.body.remember,
      userAgent: req.get('user-agent'),
    });
    return success(res, { user: toUserResponse(user), token, refreshToken }, 'Đăng nhập thành công');
  } catch (err) {
    next(err);
  }
}

// POST /api/auth/google   body: { idToken, remember }
// Google chỉ dùng để ĐĂNG NHẬP: email phải đã đăng ký bằng form trước, không tự tạo tài khoản.
async function googleLogin(req, res, next) {
  try {
    const { email } = await verifyGoogleIdToken(req.body.idToken);

    const user = await User.findOne({ where: { email } });
    if (!user) {
      throw new AppError('Email này chưa có tài khoản, hãy đăng ký', 404);
    }

    const token = signToken(user);
    const refreshToken = await issueRefreshToken(user.id, {
      remember: req.body.remember,
      userAgent: req.get('user-agent'),
    });
    return success(res, { user: toUserResponse(user), token, refreshToken }, 'Đăng nhập thành công');
  } catch (err) {
    next(err);
  }
}

// POST /api/auth/refresh   body: { refreshToken }
// Trả access token mới + refresh token mới (token cũ bị thu hồi ngay, chỉ dùng được 1 lần).
async function refresh(req, res, next) {
  try {
    const { user, refreshToken } = await rotateRefreshToken(
      req.body.refreshToken,
      req.get('user-agent'),
    );
    return success(res, { token: signToken(user), refreshToken }, 'Đã làm mới phiên đăng nhập');
  } catch (err) {
    next(err);
  }
}

// POST /api/auth/logout   body: { refreshToken }
async function logout(req, res, next) {
  try {
    await revokeRefreshToken(req.body.refreshToken);
    return success(res, null, 'Đã đăng xuất');
  } catch (err) {
    next(err);
  }
}

// GET /api/auth/profile   (chạy sau authMiddleware nên có req.user.id)
async function getProfile(req, res, next) {
  try {
    const user = await User.findByPk(req.user.id);
    // Tài khoản đã bị xóa nhưng token còn hạn
    if (!user) {
      throw new AppError('Không tìm thấy tài khoản', 404);
    }
    // data là user luôn, KHÔNG bọc trong { user }. App đọc thẳng data['name']
    return success(res, toUserResponse(user));
  } catch (err) {
    next(err);
  }
}

// PUT /api/auth/profile   body: { name, phone, avatarUrl } (field nào có mới gửi)
async function updateProfile(req, res, next) {
  try {
    const user = await User.findByPk(req.user.id);
    if (!user) {
      throw new AppError('Không tìm thấy tài khoản', 404);
    }

    // req.body đã qua updateProfileSchema nên chỉ còn name, phone, avatarUrl
    const changes = {};
    for (const field of ['name', 'phone', 'avatarUrl']) {
      if (req.body[field] !== undefined) {
        changes[field] = emptyToNull(req.body[field]);
      }
    }
    await user.update(changes);

    return success(res, toUserResponse(user), 'Đã cập nhật hồ sơ');
  } catch (err) {
    next(err);
  }
}

// Chỉ xóa ảnh đại diện cũ do chính tài khoản này upload (tên file <userId>_me_...)
function deleteOldAvatar(avatarUrl, userId) {
  if (!avatarUrl || !avatarUrl.startsWith(AVATAR_URL_PREFIX)) return;
  const filename = path.basename(avatarUrl);
  if (!filename.startsWith(`${userId}_me_`)) return;
  fs.unlink(path.join(AVATAR_DIR, filename), () => {});
}

// PUT /api/auth/avatar   (multipart/form-data, field "avatar")
// uploadMiddleware đã lưu file vào public/uploads/avatars, thông tin file nằm trong req.file
async function uploadAvatar(req, res, next) {
  const uploadedPath = req.file ? req.file.path : null;
  let saved = false;

  try {
    if (!req.file) {
      throw new AppError('Vui lòng chọn một ảnh', 400);
    }
    const user = await User.findByPk(req.user.id);
    if (!user) {
      throw new AppError('Không tìm thấy tài khoản', 404);
    }

    const oldAvatar = user.avatarUrl;
    await user.update({ avatarUrl: `${AVATAR_URL_PREFIX}${req.file.filename}` });
    saved = true;
    deleteOldAvatar(oldAvatar, user.id);

    return success(res, toUserResponse(user), 'Đã cập nhật ảnh đại diện');
  } catch (err) {
    if (uploadedPath && !saved) fs.unlink(uploadedPath, () => {});
    next(err);
  }
}

module.exports = { register, login, googleLogin, refresh, logout, getProfile, updateProfile, uploadAvatar };
