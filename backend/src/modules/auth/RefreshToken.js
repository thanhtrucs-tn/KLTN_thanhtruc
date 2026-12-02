const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Một phiên đăng nhập dài hạn. Refresh token gốc chỉ nằm ở máy người dùng,
// DB chỉ giữ bản băm SHA-256 (tokenHash).
const RefreshToken = sequelize.define(
  'RefreshToken',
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
    tokenHash: {
      type: DataTypes.STRING(64),
      allowNull: false,
      unique: true,
    },
    familyId: {
      type: DataTypes.STRING(36),
      allowNull: false,
    },
    remember: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
    },
    expiresAt: {
      type: DataTypes.DATE,
      allowNull: false,
    },
    revokedAt: {
      type: DataTypes.DATE,
    },
    userAgent: {
      type: DataTypes.STRING(255),
    },
  },
  {
    tableName: 'refresh_tokens',
  },
);

module.exports = RefreshToken;
