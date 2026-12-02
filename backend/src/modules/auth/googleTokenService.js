const config = require('../../config/config');
const AppError = require('../../utils/AppError');

// Google kiểm tra chữ ký và hạn của ID token giúp mình qua endpoint này,
// nên backend không phải thêm thư viện hay tự tải khóa công khai của Google.
const TOKENINFO_URL = 'https://oauth2.googleapis.com/tokeninfo';
const GOOGLE_ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];
const TIMEOUT_MS = 8000;

const INVALID_TOKEN = 'Không xác thực được tài khoản Google, vui lòng thử lại';

// Kiểm tra ID token do app gửi lên. Trả về { email, name } nếu hợp lệ.
// options.clientId / options.fetchImpl chỉ để test thay thế.
async function verifyGoogleIdToken(idToken, options = {}) {
  const clientId = options.clientId !== undefined ? options.clientId : config.googleClientId;
  const fetchImpl = options.fetchImpl || fetch;

  if (!clientId) {
    throw new AppError('Máy chủ chưa cấu hình đăng nhập Google', 503);
  }

  let response;
  try {
    response = await fetchImpl(`${TOKENINFO_URL}?id_token=${encodeURIComponent(idToken)}`, {
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
  } catch (_) {
    throw new AppError('Không kết nối được tới Google, vui lòng thử lại', 502);
  }
  // Token sai, hết hạn hoặc bị sửa: Google trả 400
  if (!response.ok) {
    throw new AppError(INVALID_TOKEN, 401);
  }
  const data = await response.json();

  // aud phải đúng client ID của app mình, nếu không thì token cấp cho app khác cũng đăng nhập được
  const valid =
    data.aud === clientId &&
    GOOGLE_ISSUERS.includes(data.iss) &&
    String(data.email_verified) === 'true' &&
    typeof data.email === 'string' &&
    data.email.length > 0;
  if (!valid) {
    throw new AppError(INVALID_TOKEN, 401);
  }

  return { email: data.email.trim().toLowerCase(), name: data.name || '' };
}

module.exports = { verifyGoogleIdToken };
