const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Một lần thiết bị gửi trạng thái: pin, nhịp tim, SpO2, nhiệt độ, online/offline.
const DeviceStatus = sequelize.define(
  'DeviceStatus',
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
    // null: thiết bị không đo được pin (API REST vẫn bắt buộc gửi, xem deviceValidation.js)
    batteryPercent: {
      type: DataTypes.SMALLINT,
      allowNull: true,
      validate: { min: 0, max: 100 },
    },
    heartRateBpm: {
      type: DataTypes.SMALLINT,
    },
    spo2Percent: {
      type: DataTypes.SMALLINT,
      validate: { min: 0, max: 100 },
    },
    // Nhiệt độ cơ thể °C (null: thiết bị không có cảm biến nhiệt)
    temperatureC: {
      type: DataTypes.REAL,
      validate: { min: 30, max: 45 },
    },
    isOnline: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
    },
    timestamp: {
      type: DataTypes.DATE,
      allowNull: false,
    },
  },
  {
    tableName: 'device_statuses',
    updatedAt: false,
  },
);

module.exports = DeviceStatus;
