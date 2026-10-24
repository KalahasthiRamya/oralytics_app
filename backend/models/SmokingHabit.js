const mongoose = require('mongoose');

const smokingHabitSchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  count: { type: Number, required: true, default: 1 },
  trigger: { type: String, default: 'Stress' },
  cravingLevel: { type: String, default: 'Moderate' },
  loggedAt: { type: Date, default: Date.now },
}, { timestamps: true });

module.exports = mongoose.models.SmokingHabit || mongoose.model('SmokingHabit', smokingHabitSchema);
