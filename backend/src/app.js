// Cấu hình Express: file tĩnh, bảo mật, ghi log, gắn route và xử lý lỗi. Server được mở ở server.js.
const path = require('path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');

const config = require('./config/config');
const routes = require('./routes');
const errorMiddleware = require('./middleware/errorMiddleware');
const { error } = require('./utils/response');

const app = express();

// Chỉ ghi đường dẫn, không ghi query string (tránh lộ ?token=... của Socket.IO vào log)
morgan.token('path', (req) => req.originalUrl.split('?')[0]);

const corsMiddleware = cors({
  origin: config.corsOrigin === '*' ? true : config.corsOrigin.split(','),
});

// Ảnh avatar đã upload: GET /uploads/avatars/<tên file>
// Đặt trước helmet để helmet không chặn app tải ảnh.
// Có CORS để bản web (Chrome) tải được ảnh; app điện thoại không cần nhưng vẫn không sao.
app.use('/uploads', corsMiddleware, express.static(path.join(__dirname, '..', 'public', 'uploads')));

// Trang giả lập nút SOS (public/simulator/index.html): mở http://localhost:8081/simulator/
// Đặt trước helmet để CSP mặc định của helmet không chặn kết nối WebSocket tới broker MQTT.
app.use('/simulator', express.static(path.join(__dirname, '..', 'public', 'simulator')));

app.use(helmet());                                   // thêm các header bảo mật cơ bản
app.use(corsMiddleware);
app.use(express.json());                             // đọc body JSON vào req.body
app.use(morgan(':method :path :status :response-time ms')); // in mỗi request ra console: GET /health 200 3 ms

app.use('/', routes);

// Không route nào khớp → 404
app.use((req, res) => error(res, 'Không tìm thấy đường dẫn', 404));

// Luôn đặt cuối cùng
app.use(errorMiddleware);

module.exports = app;
