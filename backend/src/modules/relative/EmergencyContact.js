const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Số điện thoại cần gọi khi người già gặp nguy hiểm.
const EmergencyContact = sequelize.define(
  'EmergencyContact',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    relativeId: {
      type: DataTypes.INTEGER,
      allowNull: false,
    },
    name: {
      type: DataTypes.STRING(100),
      allowNull: false,
    },
    phone: {
      type: DataTypes.STRING(20),
      allowNull: false,
    },
    // Quan hệ với người già, ví dụ "Con trai"
    relationship: {
      type: DataTypes.STRING(50),
    },
  },
  {
    tableName: 'emergency_contacts',
  },
);

module.exports = EmergencyContact;
