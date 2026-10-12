const { sequelize } = require('../config/database');

const User = require('./User');
const Relative = require('./Relative');
const EmergencyContact = require('./EmergencyContact');
const Device = require('./Device');
const Location = require('./Location');
const DeviceStatus = require('./DeviceStatus');
const Alert = require('./Alert');

// Quan hệ giữa các bảng.
// hasMany / hasOne đặt ở phía "cha", belongsTo đặt ở phía "con" (bảng có cột khóa ngoại).
// "as" là tên dùng khi include, ví dụ: Relative.findAll({ include: ['contacts', 'device'] })

// 1 User có nhiều Relative
User.hasMany(Relative, { foreignKey: 'userId', as: 'relatives' });
Relative.belongsTo(User, { foreignKey: 'userId', as: 'user' });

// 1 Relative có nhiều EmergencyContact
Relative.hasMany(EmergencyContact, { foreignKey: 'relativeId', as: 'contacts' });
EmergencyContact.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

// 1 Relative có tối đa 1 Device
Relative.hasOne(Device, { foreignKey: 'relativeId', as: 'device' });
Device.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

// 1 Device có nhiều Location và nhiều DeviceStatus
Device.hasMany(Location, { foreignKey: 'deviceId', as: 'locations' });
Location.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

Device.hasMany(DeviceStatus, { foreignKey: 'deviceId', as: 'statuses' });
DeviceStatus.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

// Alert thuộc về 1 User, có thể gắn với 1 Relative và 1 Device
User.hasMany(Alert, { foreignKey: 'userId', as: 'alerts' });
Alert.belongsTo(User, { foreignKey: 'userId', as: 'user' });

Relative.hasMany(Alert, { foreignKey: 'relativeId', as: 'alerts' });
Alert.belongsTo(Relative, { foreignKey: 'relativeId', as: 'relative' });

Device.hasMany(Alert, { foreignKey: 'deviceId', as: 'alerts' });
Alert.belongsTo(Device, { foreignKey: 'deviceId', as: 'device' });

module.exports = {
  sequelize,
  User,
  Relative,
  EmergencyContact,
  Device,
  Location,
  DeviceStatus,
  Alert,
};
