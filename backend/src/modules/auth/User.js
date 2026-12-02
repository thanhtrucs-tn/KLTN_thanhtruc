const { DataTypes } = require('sequelize');
const { sequelize } = require('../../config/database');

// Tài khoản người chăm sóc (caregiver) hoặc admin, dùng để đăng nhập app.
const User = sequelize.define(
  'User',
  {
    id: {
      type: DataTypes.INTEGER,
      primaryKey: true,
      autoIncrement: true,
    },
    email: {
      type: DataTypes.STRING(255),
      allowNull: false,
      unique: true,
      validate: { isEmail: true },
    },
    passwordHash: {
      type: DataTypes.STRING(255),
      allowNull: false,
    },
    role: {
      type: DataTypes.STRING(20),
      allowNull: false,
      defaultValue: 'caregiver',
      validate: { isIn: [['admin', 'caregiver']] },
    },
    name: {
      type: DataTypes.STRING(100),
    },
    phone: {
      type: DataTypes.STRING(20),
    },
    avatarUrl: {
      type: DataTypes.STRING(255),
    },
  },
  {
    tableName: 'users',
    // Mặc định mọi câu query User đều KHÔNG lấy cột password_hash,
    // kể cả khi User được include trong model khác. Nhờ vậy không bao giờ lỡ trả mật khẩu ra API.
    defaultScope: {
      attributes: { exclude: ['passwordHash'] },
    },
    // Chỉ lúc đăng nhập mới cần so mật khẩu:
    //   User.scope('withPassword').findOne({ where: { email } })
    scopes: {
      withPassword: { attributes: { include: ['passwordHash'] } },
    },
  },
);

module.exports = User;
