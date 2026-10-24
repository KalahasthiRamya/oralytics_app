const mongoose = require('mongoose');

const waterTrackingSchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  liters: { type: Number, required: true, default: 0.25 },
  glasses: { type: Number, default: 1 },
  loggedAt: { type: Date, default: Date.now },
}, { timestamps: true });

module.exports = mongoose.models.WaterTracking || mongoose.model('WaterTracking', waterTrackingSchema);
