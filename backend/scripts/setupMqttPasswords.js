// Tạo (lại) file mosquitto/config/passwd từ các biến trong .env.production.
//   npm run mqtt:setup
//
// Chạy sau khi clone repo, hoặc sau khi đổi MQTT_PASSWORD / MQTT_DEVICE_PASSWORD.
// File passwd chứa mật khẩu đã băm nên không commit (xem .gitignore), vì vậy máy mới
// phải chạy lệnh này một lần trước npm run docker:up, nếu không Mosquitto sẽ thoát
// vì không tìm thấy password_file.
const { execFileSync } = require('child_process');
const path = require('path');
const fs = require('fs');

require('dotenv').config({ path: path.join(__dirname, '..', '.env.production'), quiet: true });

const IMAGE = 'eclipse-mosquitto:2';
const configDir = path.join(__dirname, '..', 'mosquitto', 'config');
const passwdPath = path.join(configDir, 'passwd');

const users = [
  [process.env.MQTT_USERNAME || 'backend', process.env.MQTT_PASSWORD],
  [process.env.MQTT_DEVICE_CODE || 'SOS_BOX_01', process.env.MQTT_DEVICE_PASSWORD],
];

const missing = users.filter(([, password]) => !password).map(([user]) => user);
if (missing.length > 0) {
  console.error(`Thiếu mật khẩu cho user: ${missing.join(', ')}. Khai báo MQTT_PASSWORD / MQTT_DEVICE_PASSWORD trong .env.production`);
  process.exit(1);
}

fs.mkdirSync(configDir, { recursive: true });
if (fs.existsSync(passwdPath)) fs.rmSync(passwdPath); // tạo lại từ đầu, không cộng dồn user cũ

// Gắn thư mục cấu hình vào container để chạy mosquitto_passwd (đi kèm image broker).
const mount = `type=bind,source=${configDir},target=/mosquitto/config`;
const docker = (args) => execFileSync('docker', args, { stdio: 'inherit' });

users.forEach(([user, password], index) => {
  // -c ở user đầu tiên để tạo file mới, các user sau ghi thêm vào file đó
  const flags = index === 0 ? ['-b', '-c'] : ['-b'];
  docker(['run', '--rm', '--entrypoint', 'mosquitto_passwd', '--mount', mount, IMAGE, ...flags, '/mosquitto/config/passwd', user, password]);
});

// Mosquitto trong container chạy bằng user mosquitto (không phải root) nên file phải đọc được
docker(['run', '--rm', '--mount', mount, 'alpine', 'chmod', '644', '/mosquitto/config/passwd']);

console.log('\nĐã tạo mosquitto/config/passwd với các user:');
users.forEach(([user]) => console.log(`  - ${user}`));
console.log('Khởi động lại broker để nạp mật khẩu mới: docker compose --env-file .env.production restart mosquitto');
