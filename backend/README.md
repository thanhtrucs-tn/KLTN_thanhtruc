# SOS Care: backend

Node.js 20+, Express, PostgreSQL 16, Sequelize, Socket.IO, Mosquitto (MQTT), Docker.

Cài đặt lần đầu: xem [README ở thư mục gốc](../README.md). Backend luôn đọc `.env.production` (file này không có trên git). [.env.dev](.env.dev) là file mẫu liệt kê biến cần khai báo, nên không điền bí mật vào đó.

## Lệnh

Chạy trong thư mục `backend`.

| Lệnh | Việc làm |
|---|---|
| `npm run docker:up` | Chạy backend, PostgreSQL, broker; tự tạo bảng; đợi tới khi sẵn sàng (đọc `.env.production`) |
| `npm run docker:prod:up` / `docker:prod:down` / `docker:prod:logs` | Bản chạy thật: thêm `docker-compose.prod.yml` (Caddy lo HTTPS, Mosquitto TLS cổng 8883, không mở cổng DB). Dùng trên server, xem `docs/markdown/TRIEN-KHAI-SERVER.md` |
| `npm run docker:migrate` | Chạy migration trong container |
| `npm run docker:logs` | Xem log backend |
| `npm run docker:down` | Tắt, giữ nguyên dữ liệu |
| `npm run docker:reset` | Tắt và **xóa sạch dữ liệu** |
| `npm run db:up` rồi `npm run db:migrate` rồi `npm run dev` | Chạy backend ngoài Docker (DB vẫn trong Docker) |
| `npm run mqtt:setup` | Tạo lại file mật khẩu broker |
| `npm run mqtt:up` / `mqtt:logs` / `mqtt:sub` | Chạy broker / xem log / nghe topic `esp32/#` |
| `npm run test:unit` | Test nghiệp vụ, không cần DB. File test mới phải thêm vào script này |
| `npm run test:e2e` | Test đầu-cuối, chỉ chạy trên DB thử |
| `npm run seed:health` | Tạo số đo sức khỏe mẫu |
| `npm run try:facilities` | Thử tìm cơ sở y tế |

Sửa code trong `src/` thì server trong Docker tự khởi động lại. Server ở cổng 8081.

PostgreSQL chỉ mở trên máy thật (cổng theo `DB_PORT`). Ở bản dev, broker mở `1883` và `9001` ra mạng LAN. Ở bản chạy thật, chỉ Caddy (80, 443) và Mosquitto (8883, TLS) mở ra Internet.

## API

Mọi phản hồi có dạng `{ success, data, message, errors }`.

| Nhóm | Endpoint | Cần đăng nhập |
|---|---|---|
| Hệ thống | `GET /health` | Không |
| Tài khoản | `POST /api/auth/register`, `/login`, `/google`, `/refresh`, `/logout` | Không |
| Hồ sơ | `GET/PUT /api/auth/profile`, `PUT /api/auth/avatar` | Có |
| Người thân | `GET/POST /api/relatives`, `GET/PUT/DELETE /api/relatives/:id`, `PUT /api/relatives/:id/avatar`, `GET /api/relatives/:id/health` | Có |
| Cảnh báo | `GET/POST /api/alerts`, `PATCH /api/alerts/:id/acknowledge`, `PATCH /api/alerts/:id/read`, `POST /api/alerts/mark-all-read` | Có |
| Cơ sở y tế | `GET /api/facilities/nearby?lat=&lng=&radius=` | Có |
| Trợ lý AI | `POST /api/chat`, `GET /api/chat/conversations`, `GET/DELETE /api/chat/conversations/:id` | Có |
| Thiết bị | `POST /api/sos`, `/api/events`, `/api/location`, `/api/device/status`, `/api/device/battery` | Không có JWT; cần `X-Device-Token` nếu đặt `DEVICE_TOKEN` (server thật đã đặt, máy dev để trống) |
| Còi từ xa | `POST /api/relatives/:id/siren` | Có |

Đăng nhập: gửi `Authorization: Bearer <access token>`. Access token sống ngắn; app dùng refresh token để lấy token mới.

## Realtime (Socket.IO, cùng cổng)

App kết nối kèm JWT ở `auth.token` và được đưa vào phòng `user:<id>`.

| Sự kiện | Khi nào |
|---|---|
| `sos:alert` | Thiết bị bấm SOS |
| `event:fall` | Té ngã |
| `event:heart_rate` | Nhịp tim hoặc SpO2 bất thường |
| `device:location` | Có vị trí mới |
| `device:status` | Có trạng thái mới (pin, kết nối) |

## Cấu trúc

```text
src/
  config/       Đọc file môi trường, kết nối database
  modules/      auth, relative, alert, device, facility, chat, health
  models/       Nạp model và khai báo quan hệ giữa các bảng
  middleware/   Kiểm tra dữ liệu, upload, xử lý lỗi
  sockets/      Socket.IO
  utils/        response, AppError, token
  routes.js     Gắn route của các module
  app.js        Cấu hình Express
  server.js     Điểm khởi động
migrations/     Tạo và đổi bảng
mosquitto/      Cấu hình broker (config/ cho dev, prod/ cho server thật)
deploy/         Caddyfile, script tạo chứng chỉ MQTT, script thử Overpass/Nominatim
web/            Bản web Flutter được Caddy phục vụ (chỉ có trên server)
public/         Trang giả lập hộp SOS và ảnh người dùng tải lên
scripts/        Script chạy tay
tests/          e2e.js và unit/
```

Luồng một request: `routes` → middleware (đăng nhập, kiểm tra dữ liệu) → controller → model → PostgreSQL. Lỗi ở bất kỳ đâu đi vào `errorMiddleware`.

## Test đầu-cuối

Test này tạo dữ liệu thật nên **chỉ chạy trên database thử**. Hướng dẫn từng bước nằm ở đầu file [tests/e2e.js](tests/e2e.js).

## Chạy production

```bash
docker build --build-arg NODE_ENV=production -t sos-care-backend .
```

Trên server dùng `npm run docker:prod:up` (hoặc lệnh đầy đủ trong `docker-compose.prod.yml`). Cần `.env.production` riêng với mật khẩu và `JWT_SECRET` khác bản phát triển, `CORS_ORIGIN` cụ thể và `DEVICE_TOKEN`. HTTPS do Caddy tự cấp.
