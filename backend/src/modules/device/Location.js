const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Một lần thiết bị gửi vị trí GPS. Bảng này tăng liên tục.
const Location = sequelize.define(
  'Location',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    deviceId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    latitude: {
      type: DataTypes.DOUBLE,
      allowNull: false,
      validate: { min: -90, max: 90 },
    },
    longitude: {
      type: DataTypes.DOUBLE,
      allowNull: false,
      validate: { min: -180, max: 180 },
    },
    // Thời điểm thiết bị đo (do thiết bị gửi lên), khác created_at là lúc server lưu
    timestamp: {
      type: DataTypes.DATE,
      allowNull: false,
    },
  },
  {
    tableName: 'locations',
    updatedAt: false, // vị trí đã lưu thì không bao giờ sửa, không cần updated_at
  },
);

module.exports = Location;
