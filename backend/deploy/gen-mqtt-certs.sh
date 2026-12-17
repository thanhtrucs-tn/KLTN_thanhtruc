#!/usr/bin/env bash
# Tạo CA riêng + chứng chỉ cho broker MQTT. Chạy MỘT lần trên server, trong thư mục backend:
#   bash deploy/gen-mqtt-certs.sh mqtt.thanhtruc10.id.vn
# Kết quả nằm trong mosquitto/prod/certs/. ESP32 chỉ cần file ca.crt (công khai).
# KHÔNG đưa ca.key và server.key lên git hoặc gửi ra ngoài.
set -euo pipefail
DOMAIN="${1:-mqtt.thanhtruc10.id.vn}"
OUT="mosquitto/prod/certs"
if [ -f "$OUT/ca.key" ]; then
  echo "Đã có chứng chỉ trong $OUT. Muốn tạo lại thì xoá thư mục đó trước (ESP32 sẽ phải nạp lại ca.crt)."
  exit 1
fi
mkdir -p "$OUT"
cd "$OUT"
openssl genrsa -out ca.key 4096
openssl req -x509 -new -key ca.key -sha256 -days 3650 -subj "/CN=SOS Care MQTT CA" -out ca.crt
openssl genrsa -out server.key 2048
openssl req -new -key server.key -subj "/CN=$DOMAIN" -out server.csr
printf "subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\n" "$DOMAIN" > san.ext
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out server.crt -days 3650 -sha256 -extfile san.ext
rm -f server.csr san.ext ca.srl
chmod 600 ca.key
chmod 644 ca.crt server.crt
# Mosquitto trong container chạy bằng uid 1883, cần đọc được server.key
chmod 640 server.key
sudo chown 1883:1883 server.key
echo "Xong. Nội dung ca.crt (dán vào sketch Arduino):"
cat ca.crt
