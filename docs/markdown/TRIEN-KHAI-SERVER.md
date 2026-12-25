# Triển khai SOS Care lên server (AWS)

Tài liệu cho người và cho Claude Code trong VS Code. **Không chứa mật khẩu hay khóa.** Bí mật nằm ở chỗ nêu trong mục 7.

## 1. Hiện trạng

| Thành phần | Chạy ở đâu | Địa chỉ |
|---|---|---|
| Web (Flutter web, file tĩnh) | Caddy trên EC2, sau Cloudflare | https://thanhtruc10.id.vn (và www) |
| Backend API + Socket.IO | Container `sos-care-api`, sau Cloudflare và Caddy | https://api.thanhtruc10.id.vn |
| PostgreSQL 16 | Container `sos-care-db` | chỉ trong mạng Docker |
| MQTT (Mosquitto) | Container `sos-care-mqtt` | `mqtt.thanhtruc10.id.vn:8883` (TLS), cổng 1883 chỉ nội bộ Docker |
| Hộp SOS ESP32 `SOS_BOX_01` | Ở nhà, nối thẳng vào broker trên | sketch ngoài repo |

- Máy chủ: AWS EC2 `soscare-api`, Ubuntu 24.04, t3.micro, vùng **Sydney (ap-southeast-2)**, Elastic IP `13.239.90.75`. Gói miễn phí tính theo tín dụng (100 USD, hết hạn 17/06/2027). **Không bấm Nâng cấp (Upgrade).**
- Tên miền `thanhtruc10.id.vn` mua ở PA Việt Nam, DNS quản lý ở **Cloudflare** (sửa bản ghi thì vào Cloudflare). `@`, `www`, `api` đi qua proxy Cloudflare rồi mới tới EC2. `mqtt` phải để **DNS only** (trỏ thẳng IP trên), vì proxy của Cloudflare không chuyển tiếp cổng 8883.
- SSH: `ssh -i $HOME\.ssh\soscare-key.pem ubuntu@13.239.90.75`. Security Group mở: 80, 443, 8883 (mọi nơi) và 22 (chỉ IP nhà).
- Thư mục dự án trên server: `~/backend` (chứa `docker-compose.yml`, `docker-compose.prod.yml`, `.env.production`, `web/`, `deploy/`, `mosquitto/prod/`). Server **không có git**: mã được đưa lên bằng `scp`/`tar`.

## 2. Hai môi trường tách biệt
- **Server (công khai):** database riêng, Mosquitto riêng, hộp SOS thật nối vào đây.
- **Máy lùn (dev):** `npm run docker:up`, `.env.production` cục bộ, database riêng. Hai bên không chia sẻ dữ liệu.

## 3. Quy tắc cho Claude Code (bắt buộc)
1. **Hỏi người dùng trước** khi chạy lệnh trên server (`ssh`, `scp`) hay thay đổi bất cứ thứ gì công khai. Chỉ chạy khi được yêu cầu triển khai.
2. **Không đọc, in, hay gửi** nội dung `.env*`, `*.pem`, `mosquitto/prod/passwd`, `mosquitto/prod/certs/*.key`. Không đưa bí mật vào chat, log, commit hay PR.
3. **Không** chạy `docker compose down -v`, `docker volume rm`, `docker system prune --volumes` trên server (mất database).
4. Lệnh `docker compose` trên server luôn có đủ: `-f docker-compose.yml -f docker-compose.prod.yml --env-file .env.production`.
5. Mỗi lần chỉ đổi một thứ, chạy kiểm tra ở mục 6 sau khi đổi.
6. Không commit: `.env*`, `*.pem`, `web/`, `*.tgz`, `mosquitto/prod/passwd`, `mosquitto/prod/certs/`.

## 4. Quy trình triển khai

Đặt `$key = "$HOME\.ssh\soscare-key.pem"` trong PowerShell trên Windows. `<ip>` = `13.239.90.75`, user `ubuntu`.

### 4.1 Sửa giao diện (app Flutter)
```powershell
cd frontend
flutter analyze
flutter build web --release --dart-define=API_URL=https://api.thanhtruc10.id.vn --dart-define=GOOGLE_CLIENT_ID=<Web client ID, không phải bí mật>
tar -czf web.tgz -C build\web .
scp -i $key web.tgz ubuntu@<ip>:~/
ssh -i $key ubuntu@<ip> "cd ~/backend && rm -rf web/* && tar -xzf ~/web.tgz -C web && rm ~/web.tgz && ls -l web/main.dart.js"
```
Sau đó xoá cache theo thứ tự:
1. **Cloudflare:** chọn tên miền, vào Caching → Configuration → Purge Everything. Bỏ qua bước này thì Cloudflare có thể vẫn trả `main.dart.js` bản cũ dù server đã có bản mới.
2. **Trình duyệt** (F12 > Application > Clear site data, hoặc Ctrl+Shift+R hai lần), vì service worker của Flutter giữ bản cũ.
Thiếu `--dart-define=API_URL` thì app gọi nhầm `localhost`.

### 4.2 Sửa backend
Mã backend **nằm trong image Docker** (prod không gắn `./src`), nên phải `--build`.
```powershell
cd backend
scp -i $key -r src ubuntu@<ip>:~/backend/            # hoặc chỉ các file đã sửa
scp -i $key -r migrations ubuntu@<ip>:~/backend/     # nếu có migration mới
ssh -i $key ubuntu@<ip> "cd ~/backend && docker compose -f docker-compose.yml -f docker-compose.prod.yml --env-file .env.production up -d --build backend"
```
Migration tự chạy khi backend khởi động (`npx sequelize-cli db:migrate`).

### 4.3 Đổi cấu hình compose, Caddy, Mosquitto
- `docker-compose.prod.yml`: `scp` lên `~/backend/` rồi `up -d <service>`.
- `deploy/Caddyfile`: `scp` lên `~/backend/deploy/` rồi `docker compose ... restart caddy`.
- `mosquitto/prod/mosquitto.conf` hoặc `acl`: `scp` lên `~/backend/mosquitto/prod/` rồi `docker compose ... restart mosquitto`.

### 4.4 Đổi biến môi trường trên server
Sửa trực tiếp trên server bằng `nano ~/backend/.env.production` (không `scp` đè file này, vì file ở máy dev khác). Sau đó `up -d --force-recreate backend`.

## 5. Điều đặc biệt cần nhớ
- Docker trên server **không có IPv6**: backend chạy với `NODE_OPTIONS=--dns-result-order=ipv4first --no-network-family-autoselection` (đã đặt trong `docker-compose.prod.yml`), nếu không các lệnh gọi ra ngoài (Overpass, Google, Groq) bị `ETIMEDOUT`.
- Cơ sở y tế gần nhất (`facilityService.js`): thử Overpass (3 máy chủ, tối đa 8 giây), hỏng hết thì dùng Nominatim. App chờ tối đa 15 giây, nên đừng tăng thời gian chờ.
- MQTT: backend nghe qua `DEVICE_MQTT_URL=mqtt://backend:<mật khẩu>@mosquitto:1883` (trong `.env.production` trên server). Thiết bị dùng chung topic `esp32/sos/{canhbao,vitri,lenh}`, lệnh chuông gửi cho mọi hộp. `acl` phải cho `SOS_BOX_01` ghi `canhbao` và `vitri`.
- Màn khẩn cấp: nút X và Back chỉ đánh dấu **đã đọc** (`AppState.dismissAlert`). Chỉ nút "Xác nhận đã nhận cảnh báo" mới xác nhận xử lý (`acknowledgeAlert`).
- `DEVICE_TOKEN` trên server đã đặt (17/12/2026): các API REST của thiết bị (`/api/sos`, `/events`, `/location`, `/device/*`) cần header `X-Device-Token`, thiếu thì 401. Hộp SOS thật đi qua MQTT nên không dùng. Để đổi token: `nano ~/backend/.env.production` rồi `up -d --force-recreate backend`. Khi sửa `.env.production` bằng lệnh, nhớ sao lưu file trước và xoá bản sao lưu sau khi xong (nó chứa bí mật).
- Mã đăng nhập (access token) hết hạn 30 phút, app tự gọi `refresh`. Thấy một lần 401 rồi `refresh` trong Network là bình thường.

## 6. Kiểm tra sau triển khai
```powershell
ssh -i $key ubuntu@<ip> "cd ~/backend && docker compose -f docker-compose.yml -f docker-compose.prod.yml --env-file .env.production ps"
```
`sos-care-api`, `sos-care-db`, `sos-care-mqtt` phải `healthy`. Thêm:
- `https://api.thanhtruc10.id.vn/health` trả `{"success":true,...}`.
- Log backend: `docker logs sos-care-api --tail 30` (có dòng `MQTT: đã nối mqtt://***@mosquitto:1883`).
- Mở web, Ctrl+F5, thử đúng tính năng vừa sửa. Vẫn thấy bản cũ thì xoá cache Cloudflare (mục 4.1).

## 7. Bí mật nằm ở đâu (không có giá trị ở đây)
`.env.production` trên server (`DB_PASSWORD`, `JWT_SECRET`, `MQTT_PASSWORD`, `DEVICE_TOKEN`, `AI_API_KEY`...), `mosquitto/prod/passwd` và `certs/` trên server, khóa SSH `.pem` ở máy lùn, mật khẩu `SOS_BOX_01` trong sketch Arduino.

## 8. Sao lưu và dọn dẹp
- Database nằm trong volume `sos-care-postgres-data`, ảnh trong `sos-care-uploads`. Sao lưu: `docker exec sos-care-db pg_dump -U <DB_USER> <DB_NAME> > backup.sql` (lấy `DB_USER`, `DB_NAME` từ `.env.production` trên server), rồi `scp` file về máy.
- Xoá file tạm sau khi triển khai: `web.tgz`, `soscare-backend.tgz` (cả ở máy dev lẫn trên server), và `.env.production.bak` nếu có.
- **Chưa làm:** `pg_dump` định kỳ, sao lưu khoá `.pem`, giám sát khi server dừng.
