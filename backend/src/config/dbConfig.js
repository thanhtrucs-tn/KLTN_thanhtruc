// Cấu hình cho sequelize-cli (các lệnh db:create, db:migrate).
// sequelize-cli không dùng database.js mà cần một object chia theo môi trường.
// File này lấy giá trị từ config.js, nên app và sequelize-cli luôn trỏ vào cùng một database.
const config = require('./config');

const dbOptions = {
  username: config.db.user,
  password: config.db.password,
  database: config.db.name,
  host: config.db.host,
  port: config.db.port,
  dialect: 'postgres',
};

module.exports = {
  development: dbOptions, // npm run db:migrate          → đọc .env.dev
  production: dbOptions,  // NODE_ENV=production ...      → đọc .env.production
};
