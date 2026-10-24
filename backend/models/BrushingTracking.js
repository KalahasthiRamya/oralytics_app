const mongoose = require('mongoose');

const brushingTrackingSchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  loggedDate: { type: String, index: true },
  morning: { type: Boolean, default: false },
  night: { type: Boolean, default: false },
  durationSeconds: { type: Number, default: 120 },
  loggedAt: { type: Date, default: Date.now },
}, { timestamps: true });

module.exports = mongoose.models.BrushingTracking || mongoose.model('BrushingTracking', brushingTrackingSchema);
