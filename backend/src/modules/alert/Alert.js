const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Cảnh báo hiển thị trong app: SOS, té ngã, chỉ số sức khỏe bất thường, ra khỏi vùng an toàn,
// hoặc cảnh báo người dùng tự tạo.
const Alert = sequelize.define(
  'Alert',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    // Tài khoản nhận cảnh báo
    userId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    // Người già liên quan (có thể null với cảnh báo tạo tay)
    relativeId: {
      type: DataTypes.INTEGER,
    },
    // Thiết bị gửi cảnh báo (null với cảnh báo tạo tay)
    deviceId: {
      type: DataTypes.INTEGER,
    },
    type: {
      type: DataTypes.STRING(20),
      allowNull: false,
      validate: { isIn: [['sos', 'fall', 'vital', 'geofence', 'manual']] },
    },
    urgency: {
      type: DataTypes.STRING(20),
      allowNull: false,
      validate: { isIn: [['critical', 'warning']] },
    },
    message: {
      type: DataTypes.TEXT,
      allowNull: false,
    },
    locationName: {
      type: DataTypes.STRING(255),
    },
    latitude: {
      type: DataTypes.DOUBLE,
    },
    longitude: {
      type: DataTypes.DOUBLE,
    },
    timestamp: {
      type: DataTypes.DATE,
      allowNull: false,
    },
    // Người dùng đã bấm "xác nhận đã xử lý"
    acknowledged: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
    },
    // Trong JS và JSON tên là "read" (app Flutter đọc key này),
    // nhưng cột trong DB tên is_read vì "read" trùng từ khóa SQL.
    read: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_read',
    },
  },
  {
    tableName: 'alerts',
  },
);

module.exports = Alert;
