// Giá trị thật nằm trong .env.production (không đưa lên Git); .env.dev chỉ là file mẫu.
// File này phải được require đầu tiên (server.js làm việc đó)
// để các file khác dùng được biến môi trường.
const envFile = '.env.production';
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
    // Thời hạn access token (ngắn, vì bị lộ thì không thu hồi được), ví dụ 30m, 1h.
    // Hết hạn thì app tự đổi refresh token lấy access token mới nên người dùng không thấy gián đoạn.
    expiresIn: process.env.JWT_EXPIRES_IN || '30m',
    // Refresh token: sống 30 ngày nếu người dùng tick "Ghi nhớ đăng nhập", không tick thì 1 ngày.
    // Mỗi lần refresh sẽ cấp token mới và tính lại hạn (phiên trượt).
    refreshDays: Number(process.env.REFRESH_TOKEN_DAYS) || 30,
    refreshDaysShort: Number(process.env.REFRESH_TOKEN_DAYS_SHORT) || 1,
  },

  // Token thiết bị gửi qua header X-Device-Token. Để trống = không kiểm tra.
  deviceToken: process.env.DEVICE_TOKEN || '',

  // Cầu nối MQTT với thiết bị. Để trống DEVICE_MQTT_URL thì tắt cầu nối.
  deviceMqtt: {
    url: process.env.DEVICE_MQTT_URL || '',
    alertTopic: process.env.MQTT_TOPIC_ALERT || 'esp32/sos/canhbao',
    locationTopic: process.env.MQTT_TOPIC_LOC || 'esp32/sos/vitri',
    commandTopic: process.env.MQTT_TOPIC_CMD || 'esp32/sos/lenh',
  },

  // Web Client ID của Google (đăng nhập bằng Google). Để trống thì tính năng này báo chưa cấu hình.
  // Đây không phải bí mật; KHÔNG cần client secret.
  googleClientId: (process.env.GOOGLE_CLIENT_ID || '').trim(),

  // Chatbot AI (POST /api/chat). Dùng chuẩn "OpenAI-compatible" nên đổi nhà cung cấp
  // chỉ cần đổi 3 biến AI_* trong file môi trường, không sửa code:
  //   Groq   : AI_BASE_URL=https://api.groq.com/openai/v1  AI_MODEL=llama-3.3-70b-versatile
  //   OpenAI : AI_BASE_URL=https://api.openai.com/v1       AI_MODEL=gpt-4o-mini
  //   Ollama : AI_BASE_URL=http://localhost:11434/v1       AI_MODEL=llama3.2  (AI_API_KEY để trống được)
  // Không bắt buộc: thiếu AI_API_KEY thì server vẫn chạy, chỉ riêng /api/chat trả lỗi 503.
  ai: {
    baseUrl: process.env.AI_BASE_URL || 'https://api.groq.com/openai/v1',
    apiKey: process.env.AI_API_KEY || '',
    model: process.env.AI_MODEL || 'llama-3.3-70b-versatile',
    // App Flutter chờ tối đa 15 giây (ApiClient), nên giữ số này nhỏ hơn 15000
    timeoutMs: Number(process.env.AI_TIMEOUT_MS) || 12000,
  },
};

module.exports = config;
