# Nối thiết bị thật với SOS Care

Có hai đường. Hộp SOS ESP32 hiện dùng **MQTT** qua broker Mosquitto của dự án.

| Đường | Tình trạng |
|---|---|
| ESP32 → MQTT (Mosquitto, `mqtt.thanhtruc10.id.vn:8883`, TLS) → backend | **Đang dùng** với hộp `SOS_BOX_01` (`backend/src/modules/device/mqttBridge.js`) |
| ESP32 / thiết bị giả lập → REST (HTTP) → backend | Dùng được; trên server thật cần header `X-Device-Token` |
| ESP32 → MQTT (`broker.hivemq.com`) → backend | Chỉ để demo, không bảo mật |

Repo chưa lưu mã Arduino cho ESP32. Sketch đang nạp vào hộp nằm ngoài repo (`iot/sos_box_tls/sos_box_tls.ino`): nối Wi-Fi 2.4 GHz, kết nối TLS tới cổng 8883 và nhúng `ca.crt` của broker.

## 1. Chuẩn bị chung

1. Chạy backend (`npm run docker:up` trong thư mục `backend`).
2. ESP32 và laptop cùng một mạng Wi-Fi (ESP32 chỉ dùng Wi-Fi 2.4 GHz).
3. Lấy địa chỉ IPv4 của laptop:

```powershell
ipconfig
```

4. Cho phép cổng 8081 (REST) và 1883 (MQTT) trong Windows Firewall.
5. Trong app, thêm người thân và nhập **mã thiết bị** trùng với mã thiết bị sẽ gửi lên.

## 2. Cách A: gửi bằng REST (dùng được ngay)

| Việc | Đường dẫn | Dữ liệu bắt buộc |
|---|---|---|
| Bấm nút SOS | `POST /api/sos` | `deviceId`, `timestamp`, `latitude`, `longitude` |
| Té ngã, chỉ số bất thường | `POST /api/events` | như trên và `type`: `FALL_DETECTED`, `HEART_RATE_ALERT` hoặc `SPO2_ALERT` |
| Gửi vị trí | `POST /api/location` | `deviceId`, `timestamp`, `latitude`, `longitude` |
| Gửi trạng thái | `POST /api/device/status` | `deviceId`, `timestamp`, `batteryPercent` |
| Gửi riêng mức pin | `POST /api/device/battery` | `deviceId`, `timestamp`, `batteryPercent` |

Lưu ý:

- `timestamp` theo chuẩn ISO, ví dụ `2026-12-02T10:30:00Z`. ESP32 cần đồng bộ giờ qua NTP.
- Mã thiết bị mà backend dùng để ghép là `elderlyId`; không gửi `elderlyId` thì dùng `deviceId`.
- Nếu có đặt `DEVICE_TOKEN` thì gửi thêm header `X-Device-Token`. **Server thật đã đặt** nên bắt buộc gửi, thiếu thì 401. Máy dev thường để trống nên không cần.

Thử trước bằng laptop, chưa cần board (thay `ELDERLY-001` bằng mã đã ghép):

```powershell
$body = @{ deviceId = "ELDERLY-001"; timestamp = (Get-Date).ToUniversalTime().ToString("o"); latitude = 10.762622; longitude = 106.660172 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://localhost:8081/api/sos -ContentType "application/json" -Body $body
```

App đang đăng nhập đúng tài khoản sẽ nhận cảnh báo ngay. Kết quả trả về có `delivered: false` nghĩa là mã chưa ghép với người thân nào.

## 3. Cách B: MQTT (đang dùng)

Cấu hình trong `backend/.env.production`. Trên server thật backend nối vào Mosquitto trong mạng Docker, kèm tài khoản `backend` (mật khẩu chỉ nằm trong file đó):

```ini
DEVICE_MQTT_URL=mqtt://backend:<mật khẩu>@mosquitto:1883
MQTT_TOPIC_ALERT=esp32/sos/canhbao
MQTT_TOPIC_LOC=esp32/sos/vitri
MQTT_TOPIC_CMD=esp32/sos/lenh
```

| Topic | Ai gửi | Nội dung |
|---|---|---|
| `esp32/sos/canhbao` | ESP32 | `{"device_id":"SOS_BOX_01","status":"EMERGENCY_SOS","lat":10.76,"lng":106.66,"gps_fix":true}` |
| `esp32/sos/vitri` | ESP32, mỗi 5 giây | `{"device_id":"SOS_BOX_01","gps_fix":false}`, thêm `lat`, `lng` khi có GPS, `battery` (0–100) nếu đo được pin |
| `esp32/sos/lenh` | backend | `ON` (bật còi từ xa), `OFF` (tắt còi, cũng gửi khi người dùng xác nhận cảnh báo SOS) |

Backend xử lý:

- `gps_fix: false` thì không lưu tọa độ.
- SOS lặp lại trong 30 giây khi cảnh báo trước chưa xác nhận thì bỏ qua.
- Nhận tin `vitri` thì thiết bị **đang kết nối**; im lặng quá 30 giây thì **mất kết nối**. Nếu backend khởi động lại đúng lúc thiết bị đã tắt, trạng thái cũ được giữ tới khi thiết bị gửi lại.
- Tin retained bị bỏ qua. Không publish `OFF` dạng retained, vì thiết bị sẽ tự tắt còi mỗi lần nối lại.

Báo động từ xa: app gọi `POST /api/relatives/:id/siren` với `{"on": true}` hoặc `{"on": false}`. Thiết bị mất kết nối thì lệnh bật bị từ chối. Thiết bị chưa gửi phản hồi, nên app không biết người đeo đã tự tắt còi hay chưa. Mọi thiết bị nghe chung topic lệnh đều kêu.

Hàm `mqttCallback` trên ESP32 cần xử lý lệnh `ON`:

```cpp
if (message == "ON") {
  sosAlert = true;       // loop() sẽ hú còi và nháy đèn
  hasTriggered = false;  // bấm nút 1 cái là tắt
}
```

Mã thiết bị của người thân trong app phải trùng `device_id` (ví dụ `SOS_BOX_01`).

> **Lưu ý bảo mật:** broker công cộng như HiveMQ (`mqtt://broker.hivemq.com:1883`) cho phép người khác đọc tọa độ hoặc gửi SOS giả, chỉ dùng để demo. Bản chạy thật dùng Mosquitto có mật khẩu và TLS.

### Broker Mosquitto của dự án

**Server thật** (`backend/mosquitto/prod/`): hai listener. Cổng `1883` không mã hoá, chỉ trong mạng Docker (backend dùng). Cổng `8883` có TLS, mở ra Internet cho ESP32. Chứng chỉ tự ký, tạo trên server bằng `backend/deploy/gen-mqtt-certs.sh`; `ca.crt` được dán vào sketch. Người dùng MQTT: `backend` (đọc `esp32/#`, ghi `esp32/sos/lenh`) và `SOS_BOX_01` (ghi `canhbao`, `vitri`, đọc `lenh`). Thêm hộp mới thì tạo user trong `passwd` và thêm mục trong `acl`. Chi tiết xem [TRIEN-KHAI-SERVER.md](TRIEN-KHAI-SERVER.md).

**Máy dev** (`backend/mosquitto/config/`):

- Cổng `1883` (TCP) và `9001` (WebSocket), không cho đăng nhập ẩn danh. Tài khoản tạo bằng `npm run mqtt:setup`.
- Phân quyền topic ở `backend/mosquitto/config/acl`, giống bản trên server: `SOS_BOX_01` được ghi `canhbao`, `vitri` và đọc `lenh`.
- Muốn cầu nối của backend dùng broker này thì đặt tài khoản `backend` ngay trong `DEVICE_MQTT_URL`, ví dụ `mqtt://backend:<mật khẩu>@mosquitto:1883`.
- Trang giả lập hộp SOS dùng broker này: `http://localhost:8081/simulator/` (chỉ máy dev).

### Hạn chế còn lại

- Mọi hộp nghe chung topic `esp32/sos/lenh`, nên lệnh bật còi làm tất cả hộp cùng kêu. Chưa có topic riêng cho từng thiết bị.
- Hộp thật chỉ gửi SOS và vị trí qua MQTT. Té ngã và nhịp tim chỉ đi qua REST.
