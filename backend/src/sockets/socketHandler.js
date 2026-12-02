const { Server } = require('socket.io');
const config = require('../config/config');
const { verifyToken } = require('../utils/token');

// Đối tượng Socket.IO dùng chung cho cả project.
// initSocket() tạo một lần lúc khởi động, emitToUser() dùng lại.
let io = null;

// Mỗi tài khoản có một "phòng" riêng tên user:<id>.
// Cảnh báo của người già nào chỉ gửi vào phòng của tài khoản đang theo dõi người đó.
function userRoom(userId) {
  return `user:${userId}`;
}

// Bước 1 của mỗi kết nối: đọc token app gửi kèm lúc kết nối.
// App Flutter kết nối 2 lần:
//   - lúc mở app, CHƯA đăng nhập: không có token
//   - sau khi đăng nhập: có token, gửi ở socket.handshake.auth.token
// Không có token hoặc token sai vẫn cho kết nối, chỉ là không vào phòng nào nên không nhận được cảnh báo.
function authenticateSocket(socket, next) {
  // Không đọc ?token= trên URL nữa vì URL hay bị ghi vào log của proxy.
  const { auth, headers } = socket.handshake;
  const token = (auth && auth.token)
    || (headers.authorization || '').replace(/^Bearer\s+/i, '');

  if (token) {
    try {
      socket.data.user = verifyToken(token);
    } catch (err) {
      // Token sai hoặc hết hạn: coi như chưa đăng nhập.
      // KHÔNG gọi next(err), vì next(err) sẽ từ chối kết nối, app báo lỗi realtime liên tục.
    }
  }
  next();
}

// Bước 2: kết nối đã được chấp nhận
function handleConnection(socket) {
  const user = socket.data.user;
  if (user && user.id) {
    socket.join(userRoom(user.id));
    console.log(`Socket ${socket.id} vào phòng ${userRoom(user.id)}`);
  } else {
    console.log(`Socket ${socket.id} kết nối, chưa đăng nhập`);
  }

  // Rời phòng là tự động khi ngắt kết nối, không cần socket.leave
  socket.on('disconnect', (reason) => console.log(`Socket ${socket.id} ngắt kết nối: ${reason}`));
}

// Gắn Socket.IO vào HTTP server (server.js gọi một lần).
// REST API và Socket.IO dùng chung một cổng: request tới /socket.io/... do Socket.IO xử lý, còn lại là Express.
function initSocket(server) {
  io = new Server(server, {
    cors: { origin: config.corsOrigin === '*' ? '*' : config.corsOrigin.split(',') },
  });

  io.use(authenticateSocket);
  io.on('connection', handleConnection);

  return io;
}

// Gửi một sự kiện tới mọi thiết bị đang đăng nhập bằng tài khoản userId.
// Controller gọi, ví dụ: emitToUser(owner.userId, 'sos:alert', { ... })
// Không có userId (thiết bị chưa ghép với người già nào) thì không gửi cho ai.
function emitToUser(userId, event, payload) {
  if (!io || !userId) return;
  io.to(userRoom(userId)).emit(event, payload);
}

module.exports = { initSocket, emitToUser };
