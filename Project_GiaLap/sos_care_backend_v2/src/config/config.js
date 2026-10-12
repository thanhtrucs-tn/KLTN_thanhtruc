// Chọn file môi trường:
//   NODE_ENV=production → .env.production
//   còn lại (npm run dev) → .env.dev
// File này phải được require đầu tiên (server.js làm việc đó)
// để các file khác dùng được biến môi trường.
const envFile = process.env.NODE_ENV === 'production' ? '.env.production' : '.env.dev';
require('dotenv').config({ path: envFile, quiet: true });

// Biến bắt buộc phải có trong file môi trường. Thiếu biến nào thì dừng server và báo tên biến đó.
const requiredVars = ['PORT', 'DB_HOST', 'DB_PORT', 'DB_NAME', 'DB_USER', 'DB_PASSWORD', 'JWT_SECRET'];

const missingVars = requiredVars.filter((name) => !process.env[name]);
if (missingVars.length > 0) {
  console.error(`Thiếu biến môi trường: ${missingVars.join(', ')}. Hãy khai báo trong file ${envFile}`);
  process.exit(1);
}

const config = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT),
  corsOrigin: process.env.CORS_ORIGIN || '*',

  db: {
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT),
    name: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
  },

  // Dùng trong utils/token.js để tạo và kiểm tra token đăng nhập.
  // JWT_SECRET không có giá trị mặc định: thiếu là dừng server ở trên.
  jwt: {
    secret: process.env.JWT_SECRET,
    // Thời hạn token, ví dụ 7d, 12h, 30m. Không khai báo thì mặc định 7 ngày.
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  },

  // Token thiết bị gửi qua header X-Device-Token. Để trống = không kiểm tra.
  deviceToken: process.env.DEVICE_TOKEN || '',
};

module.exports = config;
