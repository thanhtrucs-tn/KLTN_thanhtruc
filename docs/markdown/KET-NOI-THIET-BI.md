# Nối thiết bị thật với SOS Care

Có hai đường. Hộp SOS ESP32 hiện dùng **MQTT**.

| Đường | Tình trạng |
|---|---|
| ESP32 → REST (HTTP) → backend | Dùng được |
| ESP32 → MQTT (`broker.hivemq.com`) → backend | Dùng được (`backend/src/modules/device/mqttBridge.js`) |

Repo chưa lưu mã Arduino cho ESP32.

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
- Nếu có đặt `DEVICE_TOKEN` thì gửi thêm header `X-Device-Token`.

Thử trước bằng laptop, chưa cần board (thay `ELDERLY-001` bằng mã đã ghép):

```powershell
$body = @{ deviceId = "ELDERLY-001"; timestamp = (Get-Date).ToUniversalTime().ToString("o"); latitude = 10.762622; longitude = 106.660172 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://localhost:8081/api/sos -ContentType "application/json" -Body $body
```

App đang đăng nhập đúng tài khoản sẽ nhận cảnh báo ngay. Kết quả trả về có `delivered: false` nghĩa là mã chưa ghép với người thân nào.

## 3. Cách B: MQTT (đang dùng)

Cấu hình trong `backend/.env.production`:

```ini
DEVICE_MQTT_URL=mqtt://broker.hivemq.com:1883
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

> **Lưu ý bảo mật:** HiveMQ là broker công cộng, người khác có thể đọc tọa độ hoặc gửi SOS giả. Chỉ dùng để demo. Dùng thật thì chuyển sang Mosquitto có mật khẩu.

### Broker Mosquitto trong Docker (phương án thay thế)

- Cổng `1883` (TCP) và `9001` (WebSocket), không cho đăng nhập ẩn danh. Tài khoản tạo bằng `npm run mqtt:setup`.
- Phân quyền topic ở `backend/mosquitto/config/acl`. Muốn dùng phải thêm quyền ghi `esp32/sos/vitri` cho thiết bị, và cho cầu nối đăng nhập bằng tài khoản `backend` (hiện cầu nối chỉ nhận địa chỉ trong `DEVICE_MQTT_URL`, ví dụ `mqtt://backend:<mật khẩu>@mosquitto:1883`).
- Trang giả lập hộp SOS dùng broker này: `http://localhost:8081/simulator/`.
