# SOS Care Backend v2

Backend cho hệ thống SOS Care, viết lại từ backend cũ `sos_care_backend` (MySQL/XAMPP). Bản cũ đã xoá khỏi dự án, mã nguồn còn trong tag git `backend-mysql-cu`.

- Node.js + Express 4
- PostgreSQL 16 + Sequelize (migration)
- JWT cho người dùng, `X-Device-Token` (tùy chọn) cho thiết bị
- Socket.IO cho cảnh báo realtime, mỗi tài khoản một phòng riêng `user:<id>`
- Đóng gói Docker: backend và PostgreSQL chạy bằng một lệnh

## Chạy bằng Docker (cách chính)

Cần cài Docker Desktop và mở nó lên trước.

```bash
# lần đầu: tạo file .env.dev, khai báo các biến ở mục "Biến môi trường" bên dưới
npm install                   # lần đầu, chỉ để chạy được các lệnh npm run bên dưới
npm run docker:up             # build + chạy backend và PostgreSQL, tự tạo bảng, đợi đến khi healthy
```

Mở `http://localhost:8081/health`, thấy `"success": true` là server đã chạy.
Bảng được tạo tự động bằng migration mỗi lần container backend khởi động, không cần chạy tay.

| Lệnh | Làm gì |
|---|---|
| `npm run docker:up` | Build image rồi chạy backend + PostgreSQL, đợi đến khi cả hai healthy |
| `npm run docker:logs` | Xem log backend (Ctrl+C để thoát, container vẫn chạy) |
| `npm run docker:down` | Tắt cả 2 container. Dữ liệu DB vẫn giữ trong volume `postgres_data` |
| `npm run docker:reset` | Tắt và **XÓA SẠCH dữ liệu** PostgreSQL (xóa volume) |
| `npm run docker:migrate` | Chạy lại migration trong container (thường không cần, đã tự chạy khi khởi động) |
| `npm run db:up` | Chỉ chạy PostgreSQL (khi muốn chạy backend bằng `npm run dev` ngoài Docker) |

- Sửa code trong `src/` thì backend trong container tự khởi động lại (nodemon). Sửa `package.json` thì chạy lại `npm run docker:up` để build lại image.
- PostgreSQL mở ra máy thật ở `127.0.0.1:<DB_PORT>` (mặc định **5433**, vì máy cài sẵn PostgreSQL thường chiếm 5432) để xem bằng pgAdmin / DBeaver.
- Ảnh upload lưu ở `public/uploads/` trên máy thật (gắn volume), xóa container không mất ảnh.
- Container có tên `sos_care_v2_api` và `sos_care_v2_db` để không trùng với container cũ `sos_care_backend` / `sos_care_mysql` của bản MySQL.
- Mọi lệnh `docker compose` phải có `--env-file .env.dev` (các script npm đã có sẵn). Thiếu biến thì compose báo lỗi rõ ràng thay vì chạy sai.

## Chạy không cần Docker cho backend

```bash
npm install
npm run db:up        # PostgreSQL vẫn chạy bằng Docker (hoặc dùng PostgreSQL cài sẵn rồi npm run db:create)
npm run db:migrate
npm run dev
```

Hai file môi trường, đều nằm trong `.gitignore` (không commit):

| File | Khi nào được đọc |
|---|---|
| `.env.dev` | `npm run dev`, `npm run docker:*` |
| `.env.production` | khi biến hệ thống `NODE_ENV=production` |

Biến cần khai báo:

```text
PORT, NODE_ENV, CORS_ORIGIN
DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD
JWT_SECRET, JWT_EXPIRES_IN
DEVICE_TOKEN
AI_API_KEY, AI_BASE_URL, AI_MODEL, AI_TIMEOUT_MS (chatbot, không bắt buộc; mặc định dùng Groq)
```

`JWT_SECRET` bắt buộc, thiếu là server không chạy. Tạo bằng:
`node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"`, mỗi file `.env` một chuỗi khác nhau.
Để trống `DEVICE_TOKEN` thì không kiểm tra thiết bị (simulator hiện chưa gửi header này).

Image production (không cài nodemon): `docker build --build-arg NODE_ENV=production -t sos-care-backend .`

## Chuyển dữ liệu từ MySQL (XAMPP) sang PostgreSQL

Script `scripts/migrate-from-mysql.js` chỉ **đọc** MySQL, ghi vào PostgreSQL trong một transaction, từ chối chạy nếu DB đích đã có dữ liệu.

```bash
# 1. Bật MySQL của XAMPP (cổng 3306, database project_app), PostgreSQL phải đang chạy và đã có bảng
npm run import:mysql -- --dry-run     # chạy thử, in báo cáo, không ghi gì
npm run import:mysql                  # chạy thật
```

Tham số: `--mysql-host --mysql-port --mysql-user --mysql-db`, mật khẩu MySQL qua biến môi trường `MYSQL_PASSWORD`,
`--uploads-from=<thư mục public/uploads của bản cũ>` (ảnh avatar được **sao chép** sang `public/uploads/`), `--wipe` để xóa DB đích rồi nhập lại.

Những gì script xử lý khi chuyển:

- Bỏ bản ghi đã xóa mềm (`deleted_at`), vì bản mới xóa thật.
- `devices.id` từ UUID sang số nguyên, `elderly_id` thành `device_code`; việc ghép thiết bị lấy từ `relatives.device_elderly_id` (bản cũ có thể quên gắn `devices.relative_id`).
- Tọa độ nhà `(0, 0)` nghĩa là chưa đặt nhà, chuyển thành `NULL`.
- Avatar `http://localhost:8081/uploads/...` thành `/uploads/...` (đường dẫn tương đối).
- Email viết thường, giữ nguyên mật khẩu bcrypt nên đăng nhập vẫn dùng mật khẩu cũ.
- Bảng thô `sos_alerts` và `events` không có ở bản mới; các cảnh báo sinh ra từ chúng đã nằm trong `alerts`.
- Đặt lại bộ đếm id tự tăng.

JWT cũ ký bằng secret khác nên mất hiệu lực: app tự về màn đăng nhập, đăng nhập lại là được.

## API

Mọi response có dạng `{ success, data, message, errors }` (Flutter `ApiClient` chỉ lấy phần `data`).

| Nhóm | Endpoint | Ghi chú |
|---|---|---|
| Hệ thống | `GET /health` | Không cần đăng nhập |
| Tài khoản | `POST /api/auth/register`, `POST /api/auth/login`, `GET/PUT /api/auth/profile` | Đăng ký luôn là `caregiver`, không nhận `role` từ client |
| Người thân | `GET/POST /api/relatives`, `GET/PUT/DELETE /api/relatives/:id`, `PUT /api/relatives/:id/avatar` | Cần JWT, chỉ thấy người thân của chính mình. Ghép thiết bị qua `deviceElderlyId` (rỗng = bỏ ghép, thiết bị đã ghép người khác = 409) |
| Cảnh báo | `GET/POST /api/alerts`, `PATCH /api/alerts/:id/acknowledge`, `PATCH /api/alerts/:id/read`, `POST /api/alerts/mark-all-read` | Cần JWT |
| Thiết bị | `POST /api/sos`, `/api/events`, `/api/location`, `/api/device/status`, `/api/device/battery` | Không cần JWT; qua `X-Device-Token` nếu có đặt `DEVICE_TOKEN`. Thiết bị chưa ghép: trả 201 `delivered:false`, không tạo cảnh báo |

Socket.IO (cùng cổng): app kết nối kèm JWT (`auth.token` hoặc `?token=`), vào phòng `user:<id>` và nhận
`sos:alert`, `event:fall`, `event:heart_rate`, `device:location`, `device:status`. Không token hoặc token sai vẫn kết nối được nhưng không nhận gì.

## Kiểm thử

`tests/e2e.js` kiểm thử đầu-cuối 48 tình huống qua REST + Socket.IO: đăng ký/đăng nhập, phân quyền theo tài khoản, CRUD người thân, ghép thiết bị, upload avatar (kể cả file giả mạo, path traversal), dữ liệu thiết bị, cảnh báo, và việc cảnh báo chỉ tới đúng chủ qua socket.

**Chỉ chạy trên DB thử** vì test tạo dữ liệu thật:

```bash
docker exec sos_care_v2_db psql -U <DB_USER> -d postgres -c "CREATE DATABASE sos_care_test"
DB_NAME=sos_care_test npm run db:migrate
DB_NAME=sos_care_test PORT=8090 node src/server.js      # cửa sổ khác
npm run test:e2e                                         # BASE_URL mặc định http://localhost:8090
```

Đặt thêm `MIGRATED_EMAIL` / `MIGRATED_PASSWORD` (tài khoản đã nhập từ MySQL vào DB thử, đã đặt mật khẩu thử) để chạy thêm 5 test kiểm tra dữ liệu đã chuyển.

## Cấu trúc

```text
src/
├── config/          Đọc .env.dev / .env.production, cấu hình database
├── modules/         Mỗi nghiệp vụ một thư mục, chứa đủ routes, controller, validation, model, service của nó
│   ├── auth/        Đăng ký, đăng nhập, hồ sơ: authRoutes, authController, authValidation, authMiddleware (kiểm tra JWT), User
│   ├── relative/    Người thân + liên hệ khẩn cấp: relativeRoutes, relativeController, relativeValidation, Relative, EmergencyContact
│   ├── alert/       Cảnh báo: alertRoutes, alertController, alertValidation, Alert
│   ├── device/      Dữ liệu thiết bị gửi lên: deviceRoutes, deviceController, deviceValidation, deviceAuthMiddleware,
│   │                deviceDataService, Device, Location, DeviceStatus
│   ├── chat/        Trợ lý AI: chatRoutes, chatController, chatValidation, aiService
│   └── facility/    Cơ sở y tế gần đây: facilityService (chưa có route)
├── models/index.js  Nạp model từ các module về một chỗ và khai báo quan hệ giữa các bảng
├── middleware/      Middleware dùng chung: validate, upload, idParam, errorMiddleware
├── sockets/         Socket.IO
├── utils/           Hàm nhỏ dùng nhiều nơi (response, AppError, token)
├── routes.js        Gắn route của từng module vào đường dẫn /api/...
├── app.js           Tạo Express app, gắn middleware + routes
└── server.js        Điểm khởi động: kết nối DB, mở cổng, gắn Socket.IO, tắt gọn khi nhận SIGTERM
migrations/          Tạo bảng trong PostgreSQL
scripts/             Script chạy tay (chuyển dữ liệu từ MySQL, thử facilityService)
seeders/             Dữ liệu mẫu (tùy chọn)
tests/               e2e.js (REST + Socket.IO), unit/ (facilityService)
```

Quy ước trong một module: tên file camelCase theo module (`authController.js`, `authRoutes.js`), model PascalCase (`User.js`).
Controller và model luôn lấy model qua `require('../../models')` để có sẵn quan hệ đã khai báo, không require thẳng file model.

Một request đi qua:

```text
server.js → app.js (helmet, cors, json, morgan) → routes → middleware (auth, validate) → controller → model → PostgreSQL
                                                                         lỗi ở bất kỳ đâu → errorMiddleware
```

## Tiến độ

- [x] Skeleton, kết nối PostgreSQL, đóng gói Docker
- [x] Models + migrations (7 bảng)
- [x] Routes + controllers, xác thực JWT, xác thực thiết bị
- [x] Socket.IO realtime theo phòng tài khoản
- [x] Chuyển dữ liệu từ MySQL (XAMPP) sang PostgreSQL
