// config phải được require đầu tiên để nạp file .env
const config = require('./config/config');
const http = require('http');
const app = require('./app');
const { sequelize, testConnection } = require('./config/database');
const { initSocket } = require('./sockets/socketHandler');

async function startServer() {
  // Kết nối được PostgreSQL rồi mới mở server.
  // Không kết nối được thì testConnection() dừng chương trình luôn.
  await testConnection();

  // Tạo HTTP server từ Express app. Socket.IO cần chính server này
  // để chạy chung một cổng với REST API.
  const server = http.createServer(app);

  // Gắn Socket.IO vào chính server này (sockets/socketHandler.js)
  const io = initSocket(server);

  server.listen(config.port, () => {
    console.log(`Server đang chạy tại http://localhost:${config.port}`);
  });

  // Docker gửi SIGTERM khi `docker compose down/stop`: đóng gọn gàng thay vì bị kill sau 10 giây
  let shuttingDown = false;
  async function shutdown(signal) {
    if (shuttingDown) return;
    shuttingDown = true;
    console.log(`Nhận ${signal}, đang tắt server...`);
    // Ép thoát nếu có kết nối treo quá lâu
    setTimeout(() => process.exit(1), 8000).unref();
    io.close(); // đóng Socket.IO (cũng đóng luôn HTTP server)
    await sequelize.close();
    process.exit(0);
  }
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}

startServer();
