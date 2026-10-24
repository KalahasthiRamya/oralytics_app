const mongoose = require('mongoose');

const alcoholHabitSchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  count: { type: Number, required: true, default: 1 },
  drinkType: { type: String, default: 'Beer' },
  loggedAt: { type: Date, default: Date.now },
}, { timestamps: true });

module.exports = mongoose.models.AlcoholHabit || mongoose.model('AlcoholHabit', alcoholHabitSchema);
