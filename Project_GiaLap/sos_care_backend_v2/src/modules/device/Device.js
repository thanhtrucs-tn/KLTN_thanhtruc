const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Đồng hồ / thiết bị đeo của người già.
const Device = sequelize.define(
  'Device',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    // Mã thiết bị gửi lên trong mỗi request, ví dụ "ELDERLY-001".
    // App Flutter gọi mã này là deviceElderlyId / wearableDevice.
    deviceCode: {
      type: DataTypes.STRING(100),
      allowNull: false,
      unique: true,
    },
    // Người già đang đeo thiết bị này. Null = chưa ghép với ai.
    // unique: mỗi người già chỉ ghép được 1 thiết bị.
    relativeId: {
      type: DataTypes.INTEGER,
      unique: true,
    },
    status: {
      type: DataTypes.STRING(20),
      allowNull: false,
      defaultValue: 'active',
      validate: { isIn: [['active', 'inactive', 'lost']] },
    },
    // Lần cuối thiết bị gửi dữ liệu lên
    lastSeenAt: {
      type: DataTypes.DATE,
    },
  },
  {
    tableName: 'devices',
  },
);

module.exports = Device;
