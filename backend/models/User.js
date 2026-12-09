const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema({
  name: { type: String, required: true },
  firebaseUid: { type: String, unique: true, sparse: true, trim: true },
  email: { type: String, unique: true, sparse: true, lowercase: true, trim: true },
  phone: { type: String, unique: true, sparse: true, trim: true },
  password: { type: String, required: false },
  age: { type: String, default: '25' },
  gender: { type: String, default: 'Non-binary' },
  role: { type: String, enum: ['user', 'admin'], default: 'user' },
  isVerified: { type: Boolean, default: true },
  isEmailVerified: { type: Boolean, default: false },
  isPhoneVerified: { type: Boolean, default: false },
  emailVerificationCode: { type: String },
  emailVerificationExpires: { type: Date },
  resetPasswordCode: { type: String },
  resetPasswordExpires: { type: Date },
  oralHealthScore: { type: Number, default: 78 },
  dentalProfile: { type: mongoose.Schema.Types.Mixed, default: {} },
  privacySettings: {
    type: mongoose.Schema.Types.Mixed,
    default: {
      shareDataWithDentist: true,
      anonymousAnalytics: true,
      publicRecoveryStories: false,
    },
  },
  notificationReadIds: [{ type: String }],
}, { timestamps: true });

userSchema.pre('validate', function (next) {
  if (this.firebaseUid === '' || this.firebaseUid === null) {
    this.firebaseUid = undefined;
  }
  if (this.phone === '' || this.phone === null) {
    this.phone = undefined;
  }
  if (this.email === '' || this.email === null) {
    this.email = undefined;
  }
  next();
});

userSchema.pre('save', async function (next) {
  if (!this.password || !this.isModified('password')) return next();
  const salt = await bcrypt.genSalt(10);
  this.password = await bcrypt.hash(this.password, salt);
  next();
});

userSchema.methods.matchPassword = async function (enteredPassword) {
  return await bcrypt.compare(enteredPassword, this.password);
};

module.exports = mongoose.models.User || mongoose.model('User', userSchema);
