const path = require('path');
const fs = require('fs');
const multer = require('multer');

// Nơi lưu ảnh avatar: <project>/public/uploads/avatars
// app.js đã mở /uploads ra ngoài, nên ảnh xem được tại http://host:PORT/uploads/avatars/<tên file>
const AVATAR_DIR = path.join(__dirname, '..', '..', 'public', 'uploads', 'avatars');
fs.mkdirSync(AVATAR_DIR, { recursive: true });

// Phần mở rộng lưu xuống đĩa chỉ lấy từ danh sách này (không lấy tùy ý từ tên file người dùng gửi),
// để không ai upload được file .html/.js rồi mở lại từ /uploads.
// Cố ý không có SVG: SVG có thể chứa script và app cũng không hiển thị được.
const MIME_EXT = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
  'image/gif': '.gif',
  'image/bmp': '.bmp',
  'image/heic': '.heic',
  'image/heif': '.heif',
  'image/tiff': '.tiff',
  'image/avif': '.avif',
};
const IMAGE_EXTENSIONS = new Set([
  '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.heic', '.heif', '.tif', '.tiff', '.avif',
]);

const normalizeMime = (mime) => (mime || '').split(';')[0].trim().toLowerCase();

// Một số trình chọn ảnh trên Android gửi application/octet-stream,
// nên vẫn nhận nếu phần mở rộng của file là ảnh.
function isImage(file) {
  const mime = normalizeMime(file.mimetype);
  if (MIME_EXT[mime]) return true;
  if (mime === 'application/octet-stream') {
    return IMAGE_EXTENSIONS.has(path.extname(file.originalname || '').toLowerCase());
  }
  return false;
}

function pickExtension(file) {
  const fromMime = MIME_EXT[normalizeMime(file.mimetype)];
  if (fromMime) return fromMime;
  const fromName = path.extname(file.originalname || '').toLowerCase();
  return IMAGE_EXTENSIONS.has(fromName) ? fromName : '.jpg';
}

const storage = multer.diskStorage({
  destination: AVATAR_DIR,
  // Tên file: <userId>_<relativeId>_<thời gian>.<đuôi>
  // Ảnh đại diện của chính tài khoản (PUT /api/auth/avatar, không có :id): <userId>_me_<thời gian>.<đuôi>
  // Tiền tố userId để lúc xóa avatar kiểm tra được file có phải của chính tài khoản đó không.
  // userId lấy từ JWT, relativeId đã được idParam kiểm tra là số nguyên.
  filename: (req, file, cb) => {
    cb(null, `${req.user.id}_${req.params.id || 'me'}_${Date.now()}${pickExtension(file)}`);
  },
});

function fileFilter(req, file, cb) {
  if (isImage(file)) {
    cb(null, true);
  } else {
    cb(new multer.MulterError('LIMIT_UNEXPECTED_FILE', file.fieldname));
  }
}

const uploadAvatar = multer({
  storage,
  fileFilter,
  limits: { fileSize: 5 * 1024 * 1024, files: 1 }, // tối đa 5MB
}).single('avatar'); // app Flutter gửi ảnh trong field tên "avatar"

module.exports = { uploadAvatar, AVATAR_DIR };
