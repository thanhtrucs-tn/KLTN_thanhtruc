# MQTT – Arduino IDE – thiết bị IoT của SOS Care

Tài liệu này giải thích đường đi của một tin nhắn từ **hộp SOS ESP32** (nạp bằng Arduino IDE) qua **MQTT** tới **backend** và **app**, cùng các bước nạp code, thử và sửa lỗi. Đọc kèm [KET-NOI-THIET-BI.md](KET-NOI-THIET-BI.md) (bảng REST/MQTT) và [TRIEN-KHAI-SERVER.md](TRIEN-KHAI-SERVER.md) (cấu hình server).

> **Lưu ý về mã Arduino:** repo **chưa lưu** sketch đang nạp vào hộp (nằm ngoài repo: `iot/sos_box_tls/sos_box_tls.ino`). Đoạn code ở mục 5 là **bản mẫu viết theo đúng giao thức của backend** để hiểu và làm lại, chân GPIO và thư viện cảm biến phải chỉnh theo mạch thật. Nên chép sketch thật vào repo khi có dịp.

## 1. Bức tranh tổng thể

```
 ┌───────────────────┐   MQTT + TLS (cổng 8883)    ┌──────────────────────┐
 │ Hộp SOS (ESP32)   │ ─────────────────────────▶  │ Mosquitto            │
 │ nạp bằng Arduino  │   publish: canhbao, vitri   │ mqtt.thanhtruc10     │
 │ IDE               │ ◀─────────────────────────  │ .id.vn (AWS)         │
 │ nút SOS, GPS, còi │   subscribe: lenh (ON/OFF) └──────────┬───────────┘
 └───────────────────┘                                        │ cổng 1883, chỉ trong mạng Docker
                                                              ▼
                                         ┌─────────────────────────────────┐
                                         │ Backend Node.js                  │
                                         │ modules/device/mqttBridge.js     │
                                         │ kiểm tra JSON → lưu PostgreSQL   │
                                         └──────────────┬──────────────────┘
                                                        │ Socket.IO room user:<id>
                                                        ▼
                                         App Flutter (cảnh báo, bản đồ, nút còi)
```

Vai trò từng bên:

| Thành phần | Vai trò |
|---|---|
| ESP32 + Arduino IDE | Đọc nút SOS/GPS, **publish** tin lên broker, **subscribe** topic lệnh để bật/tắt còi |
| Mosquitto (broker) | Trạm trung chuyển tin, kiểm tra mật khẩu và quyền theo topic (ACL) |
| `mqttBridge.js` | Backend đăng ký nghe topic của thiết bị, kiểm tra tin, lưu DB và đẩy realtime lên app |
| App Flutter | Hiện cảnh báo SOS, vị trí, trạng thái pin/kết nối; gửi lệnh bật còi qua REST |

MQTT hoạt động theo kiểu **publish/subscribe**: thiết bị không gọi thẳng backend. Nó gửi tin vào một *topic* trên broker, ai đăng ký topic đó (backend) thì nhận được.

## 2. Ba topic dùng chung cho mọi hộp

| Topic | Ai gửi → ai nhận | Nội dung (JSON hoặc chữ) |
|---|---|---|
| `esp32/sos/canhbao` | ESP32 → backend | `{"device_id":"SOS_BOX_01","status":"EMERGENCY_SOS","lat":10.76,"lng":106.66,"gps_fix":true}` |
| `esp32/sos/vitri` | ESP32 → backend, **mỗi 5 giây** | `{"device_id":"SOS_BOX_01","gps_fix":false}`; có GPS thì thêm `lat`, `lng`; đo được pin thì thêm `battery` (0–100) |
| `esp32/sos/lenh` | backend → ESP32 | chữ `ON` (bật còi) hoặc `OFF` (tắt còi) |

Quy tắc backend áp dụng khi nhận tin (xem `mqttBridge.js`):

- `device_id` bắt buộc, tối đa 100 ký tự; `status` của tin cảnh báo phải đúng `EMERGENCY_SOS`. Sai định dạng thì tin bị bỏ qua và ghi log `bỏ qua tin sai định dạng`.
- `gps_fix: false` thì **không lưu tọa độ**, kể cả khi có `lat`/`lng` (đó chỉ là giá trị mặc định của module GPS).
- SOS lặp lại trong **30 giây** khi cảnh báo trước chưa xác nhận thì bỏ qua (chống bấm dồn).
- Nhận được tin `vitri` thì thiết bị **đang kết nối**; im lặng quá **30 giây** thì **mất kết nối**. Vì vậy thiết bị phải gửi `vitri` đều đặn, kể cả khi chưa có GPS.
- Tin **retained** bị bỏ qua. Không publish retained.
- **`device_id` phải trùng mã thiết bị đã nhập cho người thân trong app** (ví dụ `SOS_BOX_01`). Chưa ghép thì backend ghi log `chưa ghép với người thân nào` và không báo cho ai.

## 3. Thông số kết nối trên server thật

| Mục | Giá trị |
|---|---|
| Host | `mqtt.thanhtruc10.id.vn` |
| Cổng | `8883` (TLS 1.2). Cổng `1883` không mã hoá chỉ dành cho backend trong Docker, **không** mở ra Internet |
| Tài khoản | `SOS_BOX_01` (mật khẩu nằm trong sketch và trên server, **không** ghi vào tài liệu hay đưa lên git) |
| Chứng chỉ | CA tự ký, tạo bằng `backend/deploy/gen-mqtt-certs.sh` trên server; nội dung `ca.crt` được dán vào sketch |
| Quyền (ACL) | `SOS_BOX_01` chỉ **ghi** `canhbao`, `vitri` và chỉ **đọc** `lenh` (`backend/mosquitto/prod/acl`) |

Vì sao cần TLS và `ca.crt`: Wi-Fi công cộng có thể bị nghe lén. TLS mã hoá tin, còn `ca.crt` trong sketch giúp ESP32 chắc rằng đang nói chuyện với đúng broker của dự án chứ không phải kẻ giả mạo.

## 4. Chuẩn bị Arduino IDE

1. Cài **Arduino IDE 2.x**.
2. Thêm board ESP32: *File → Preferences → Additional boards manager URLs*, dán URL gói board của Espressif (lấy ở tài liệu chính thức của Espressif), rồi *Tools → Board → Boards Manager*, tìm `esp32` và cài.
3. Cài thư viện: *Tools → Manage Libraries*, tìm và cài **PubSubClient** (tác giả Nick O'Leary). `WiFi`, `WiFiClientSecure` đã có sẵn trong gói ESP32.
4. Chọn board đúng loại đang dùng (ví dụ *ESP32 Dev Module*), chọn đúng cổng COM ở *Tools → Port*. Nếu không thấy cổng COM, cài driver chip USB (CP210x hoặc CH340 tuỳ board).
5. ESP32 chỉ nối được Wi-Fi **2.4 GHz**, không nối được 5 GHz.

## 5. Sketch mẫu (làm theo giao thức của backend)

Chỗ cần điền riêng được đánh dấu `TODO`. **Không commit** sketch có mật khẩu Wi-Fi và mật khẩu MQTT thật lên git.

```cpp
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <PubSubClient.h>
#include <time.h>

// ---------- Cấu hình (TODO: điền theo thiết bị thật) ----------
const char* WIFI_SSID     = "TEN_WIFI_2.4GHZ";
const char* WIFI_PASSWORD = "MAT_KHAU_WIFI";

const char* MQTT_HOST     = "mqtt.thanhtruc10.id.vn";
const int   MQTT_PORT     = 8883;
const char* MQTT_USER     = "SOS_BOX_01";
const char* MQTT_PASSWORD = "MAT_KHAU_MQTT";     // lấy từ lùn, không đưa lên git
const char* DEVICE_ID     = "SOS_BOX_01";        // phải trùng mã thiết bị trong app

const char* TOPIC_ALERT = "esp32/sos/canhbao";
const char* TOPIC_LOC   = "esp32/sos/vitri";
const char* TOPIC_CMD   = "esp32/sos/lenh";

// Dán toàn bộ nội dung file ca.crt (từ server) vào giữa hai dấu ngoặc
const char* CA_CERT = R"EOF(
-----BEGIN CERTIFICATE-----
...nội dung ca.crt...
-----END CERTIFICATE-----
)EOF";

// Chân GPIO: chỉ là ví dụ, sửa theo mạch thật
const int PIN_BUTTON = 4;    // nút SOS, nối xuống GND, dùng INPUT_PULLUP
const int PIN_BUZZER = 5;    // còi

const unsigned long LOCATION_INTERVAL_MS = 5000;  // backend coi >30 giây im lặng là mất kết nối

WiFiClientSecure secureClient;
PubSubClient mqtt(secureClient);

bool sirenOn = false;
unsigned long lastLocationMs = 0;
unsigned long lastReconnectMs = 0;

// ---------- Nhận lệnh từ backend ----------
void onMessage(char* topic, byte* payload, unsigned int length) {
  String msg;
  for (unsigned int i = 0; i < length; i++) msg += (char)payload[i];
  msg.trim();
  if (msg == "ON")  sirenOn = true;
  if (msg == "OFF") sirenOn = false;
}

// ---------- Kết nối ----------
void connectWifi() {
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) delay(500);
}

// TLS kiểm tra hạn chứng chỉ nên ESP32 cần có giờ đúng (NTP) trước khi nối MQTT
void syncTime() {
  configTime(0, 0, "pool.ntp.org", "time.google.com");
  time_t now = time(nullptr);
  while (now < 1700000000) { delay(500); now = time(nullptr); }
}

bool connectMqtt() {
  if (!mqtt.connect(DEVICE_ID, MQTT_USER, MQTT_PASSWORD)) return false;
  mqtt.subscribe(TOPIC_CMD, 1);
  return true;
}

// ---------- Gửi tin ----------
// hasFix = false khi GPS chưa bắt được vị trí
void sendAlert(bool hasFix, double lat, double lng) {
  char buf[160];
  if (hasFix) {
    snprintf(buf, sizeof(buf),
      "{\"device_id\":\"%s\",\"status\":\"EMERGENCY_SOS\",\"lat\":%.6f,\"lng\":%.6f,\"gps_fix\":true}",
      DEVICE_ID, lat, lng);
  } else {
    snprintf(buf, sizeof(buf),
      "{\"device_id\":\"%s\",\"status\":\"EMERGENCY_SOS\",\"gps_fix\":false}", DEVICE_ID);
  }
  mqtt.publish(TOPIC_ALERT, buf);   // KHÔNG đặt retain
}

void sendLocation(bool hasFix, double lat, double lng, int batteryPercent /* -1 nếu không đo */) {
  char buf[200];
  int n = snprintf(buf, sizeof(buf), "{\"device_id\":\"%s\",\"gps_fix\":%s",
                   DEVICE_ID, hasFix ? "true" : "false");
  if (hasFix) n += snprintf(buf + n, sizeof(buf) - n, ",\"lat\":%.6f,\"lng\":%.6f", lat, lng);
  if (batteryPercent >= 0) n += snprintf(buf + n, sizeof(buf) - n, ",\"battery\":%d", batteryPercent);
  snprintf(buf + n, sizeof(buf) - n, "}");
  mqtt.publish(TOPIC_LOC, buf);
}

void setup() {
  Serial.begin(115200);   // để xem log trong Serial Monitor
  pinMode(PIN_BUTTON, INPUT_PULLUP);
  pinMode(PIN_BUZZER, OUTPUT);

  connectWifi();
  syncTime();

  secureClient.setCACert(CA_CERT);          // xác thực broker bằng ca.crt
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(onMessage);
}

void loop() {
  // Tự nối lại khi rớt Wi-Fi hoặc MQTT, không dùng delay dài để còi và nút vẫn phản hồi
  if (WiFi.status() != WL_CONNECTED) connectWifi();
  if (!mqtt.connected() && millis() - lastReconnectMs > 3000) {
    lastReconnectMs = millis();
    connectMqtt();
  }
  mqtt.loop();

  // TODO: đọc GPS thật (TinyGPS++ ...). Ở đây giả sử chưa có fix.
  bool hasFix = false;
  double lat = 0, lng = 0;

  // Nút SOS (chống dội phím đơn giản)
  if (digitalRead(PIN_BUTTON) == LOW) {
    delay(30);
    if (digitalRead(PIN_BUTTON) == LOW) {
      if (mqtt.connected()) sendAlert(hasFix, lat, lng);
      sirenOn = true;                         // còi tại chỗ
      while (digitalRead(PIN_BUTTON) == LOW) delay(10);
    }
  }

  // Gửi vị trí/trạng thái định kỳ để backend biết hộp còn sống
  if (mqtt.connected() && millis() - lastLocationMs >= LOCATION_INTERVAL_MS) {
    lastLocationMs = millis();
    sendLocation(hasFix, lat, lng, -1);       // -1: chưa có mạch đo pin
  }

  digitalWrite(PIN_BUZZER, sirenOn ? HIGH : LOW);
}
```

Mấy điểm đáng nhớ trong sketch:

- **`syncTime()` là bắt buộc.** Không có giờ đúng thì TLS coi chứng chỉ chưa hợp lệ và không nối được.
- **`client id` = `DEVICE_ID`.** Hai thiết bị cùng client id sẽ đá nhau liên tục. Hộp thứ hai phải có id và user riêng.
- **Không dùng `delay()` dài trong `loop()`**, nếu không `mqtt.loop()` bị chặn, kết nối bị broker cắt và lệnh `ON` tới trễ.
- Bộ đệm mặc định của PubSubClient là 256 byte, đủ cho các tin trên. Tin dài hơn thì gọi `mqtt.setBufferSize(512)`.
- Hộp thật chỉ gửi SOS và vị trí qua MQTT. Té ngã, nhịp tim đi đường REST (xem `KET-NOI-THIET-BI.md`).

## 6. Các bước nạp và chạy thử

1. Cắm ESP32 vào laptop bằng cáp USB **có truyền dữ liệu** (cáp chỉ sạc sẽ không hiện cổng COM).
2. Mở sketch, điền Wi-Fi, mật khẩu MQTT, dán `ca.crt`.
3. Bấm **Upload** (mũi tên →). Một số board phải giữ nút BOOT trong lúc nó báo `Connecting...`.
4. Mở *Tools → Serial Monitor* (115200 baud) để xem log. Nên thêm `Serial.println` ở các bước nối Wi-Fi/MQTT khi gỡ lỗi.
5. Trong app, thêm người thân với **mã thiết bị `SOS_BOX_01`**, giữ app đang đăng nhập.
6. Bấm nút SOS trên hộp. App phải hiện cảnh báo trong vài giây; mở bản đồ thấy trạng thái thiết bị chuyển sang đang kết nối sau tin `vitri` đầu tiên.
7. Trong app bấm bật còi từ xa: backend gửi `ON` tới `esp32/sos/lenh`, hộp kêu. Bấm xác nhận cảnh báo SOS thì backend gửi `OFF`.

### Thử không cần board

Dùng `mosquitto_pub` (cài kèm Mosquitto) giả làm hộp, ví dụ trên máy dev có broker chạy ở `localhost:1883`:

```bash
mosquitto_pub -h localhost -p 1883 -u SOS_BOX_01 -P "<mật khẩu>" \
  -t esp32/sos/canhbao \
  -m '{"device_id":"SOS_BOX_01","status":"EMERGENCY_SOS","lat":10.762622,"lng":106.660172,"gps_fix":true}'
```

Nghe thử tin hộp đang gửi: `npm run mqtt:sub` trong `backend` (cần biến `MQTT_PASSWORD` trong shell). Máy dev còn có trang giả lập hộp SOS ở `http://localhost:8081/simulator/`.

## 7. Cấu hình phía backend

Trong `backend/.env.production` (không đưa lên git, trên server sửa bằng `nano`):

```ini
DEVICE_MQTT_URL=mqtt://backend:<mật khẩu>@mosquitto:1883
MQTT_TOPIC_ALERT=esp32/sos/canhbao
MQTT_TOPIC_LOC=esp32/sos/vitri
MQTT_TOPIC_CMD=esp32/sos/lenh
```

- Cầu nối chỉ bật khi `DEVICE_MQTT_URL` có giá trị. Để trống thì backend không nghe MQTT.
- Backend nối vào cổng 1883 **bên trong Docker** bằng tài khoản `backend`. Chỉ ESP32 mới đi cổng 8883.
- Log khi chạy đúng: `MQTT: đã nối mqtt://***@..., đang nghe esp32/sos/canhbao và esp32/sos/vitri` (mật khẩu được che).

## 8. Thêm một hộp SOS thứ hai

1. Tạo user mới cho hộp trong `mosquitto/prod/passwd` trên server.
2. Thêm mục `user <tên>` trong `mosquitto/prod/acl` giống mục `SOS_BOX_01`.
3. Khởi động lại Mosquitto trên server.
4. Trong sketch của hộp mới: đổi `DEVICE_ID`, `MQTT_USER`, `MQTT_PASSWORD`. Trong app, nhập mã thiết bị mới cho người thân tương ứng.

Hạn chế hiện tại: mọi hộp cùng nghe `esp32/sos/lenh`, nên lệnh bật còi làm **tất cả** hộp kêu. Muốn tách phải đổi topic lệnh theo từng thiết bị (ví dụ `esp32/sos/<device_id>/lenh`) và sửa cả `mqttBridge.js`, ACL, sketch.

## 9. Gặp lỗi thì xem đây

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| Không thấy cổng COM | Cáp chỉ sạc, thiếu driver | Đổi cáp, cài driver CP210x/CH340 |
| Upload kẹt ở `Connecting...` | Board cần vào chế độ nạp | Giữ nút BOOT khi bắt đầu upload |
| Không nối được Wi-Fi | Wi-Fi 5 GHz, sai mật khẩu | Dùng mạng 2.4 GHz |
| `mqtt.state()` = -2 | Không tới được broker hoặc TLS lỗi | Kiểm tra giờ NTP, `ca.crt` dán đủ, host/cổng 8883, tên miền khớp chứng chỉ |
| `mqtt.state()` = 4 hoặc 5 | Sai tên/mật khẩu, không được phép | Kiểm tra `passwd` và `acl` trên server |
| Nối được nhưng app không có cảnh báo | `device_id` chưa ghép với người thân; JSON sai; ghi vào topic không có quyền | Xem log backend (`npm run docker:logs` hoặc log trên server): tìm `chưa ghép` hoặc `sai định dạng` |
| Thiết bị cứ hiện mất kết nối | Gửi `vitri` thưa hơn 30 giây hoặc `loop()` bị chặn | Giữ chu kỳ 5 giây, bỏ `delay()` dài |
| Bấm SOS lần hai không có cảnh báo mới | Trong 30 giây và cảnh báo trước chưa xác nhận | Đúng thiết kế; xác nhận cảnh báo cũ rồi thử lại |
| Bật còi từ xa bị từ chối | Backend coi thiết bị đang mất kết nối | Kiểm tra hộp có đang gửi `vitri` |
| Hộp tự tắt còi mỗi lần nối lại | Có ai publish `OFF` với retain | Xoá tin retained trên topic lệnh, không bao giờ publish `OFF` retained |

## 10. Bảo mật, đừng quên

- Mật khẩu Wi-Fi, mật khẩu MQTT, `.pem`, `.env*` **không** đưa lên git hay dán vào chat. Sketch có mật khẩu thật thì để ngoài repo hoặc tách ra file cấu hình riêng đã `.gitignore`.
- Không dùng broker công cộng (`broker.hivemq.com`) cho bản thật: ai cũng đọc được tọa độ và gửi SOS giả. Chỉ dùng khi demo.
- Mỗi hộp một user riêng và quyền tối thiểu trong `acl`.
