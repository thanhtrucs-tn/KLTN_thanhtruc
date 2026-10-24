const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Người già được một tài khoản (User) theo dõi.
// Trên API vẫn gọi là "relatives" để giữ đúng đường dẫn app Flutter đang dùng.
const Relative = sequelize.define(
  'Relative',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    userId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    name: {
      type: DataTypes.STRING(255),
      allowNull: false,
    },
    avatar: {
      type: DataTypes.STRING(255),
    },
    age: {
      type: DataTypes.INTEGER,
      validate: { min: 0, max: 150 },
    },
    address: {
      type: DataTypes.STRING(255),
    },
    // Tọa độ "nhà" để vẽ vùng an toàn trên bản đồ. Null = chưa đặt nhà.
    safeZoneLat: {
      type: DataTypes.DOUBLE,
    },
    safeZoneLng: {
      type: DataTypes.DOUBLE,
    },
    // Bán kính vùng an toàn, đơn vị mét
    safeZoneRadius: {
      type: DataTypes.DOUBLE,
      allowNull: false,
      defaultValue: 500,
    },
  },
  {
    tableName: 'relatives',
  },
);

module.exports = Relative;
