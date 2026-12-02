const { Sequelize } = require('sequelize');
const config = require('./config');

// Một đối tượng Sequelize dùng chung cho cả project.
// Các model ở Phase 5 đều import "sequelize" từ file này.
const sequelize = new Sequelize(config.db.name, config.db.user, config.db.password, {
  host: config.db.host,
  port: config.db.port,
  dialect: 'postgres',
  logging: false, // đổi thành console.log nếu muốn xem câu SQL mà Sequelize sinh ra
  define: {
    underscored: true, // thuộc tính camelCase (userId) ↔ cột snake_case (user_id)
    timestamps: true,  // tự thêm created_at, updated_at
  },
});

// Thử kết nối tới PostgreSQL. Gọi một lần trong server.js trước khi mở cổng.
async function testConnection() {
  try {
    await sequelize.authenticate();
    console.log(`Đã kết nối PostgreSQL: database "${config.db.name}" tại ${config.db.host}:${config.db.port}`);
  } catch (err) {
    console.error('Không kết nối được PostgreSQL:', err.message);
    process.exit(1);
  }
}

module.exports = { sequelize, testConnection };
