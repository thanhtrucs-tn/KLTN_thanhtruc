const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');

// Một lần thiết bị gửi trạng thái: pin, nhịp tim, SpO2, online/offline.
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
    batteryPercent: {
      type: DataTypes.SMALLINT,
      allowNull: false,
      validate: { min: 0, max: 100 },
    },
    heartRateBpm: {
      type: DataTypes.SMALLINT,
    },
    spo2Percent: {
      type: DataTypes.SMALLINT,
      validate: { min: 0, max: 100 },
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
