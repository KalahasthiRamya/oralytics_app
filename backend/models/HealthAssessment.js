const mongoose = require('mongoose');

const healthAssessmentSchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  smokingDuration: { type: String, default: '2-5 years' },
  cigarettesPerDay: { type: Number, default: 5 },
  smokingTriggers: [{ type: String }],
  alcoholDrinksPerWeek: { type: Number, default: 3 },
  alcoholFrequency: { type: String, default: 'Weekly' },
  waterIntakeLiters: { type: Number, default: 2.0 },
  sleepHours: { type: String, default: 'Great (7-8 hrs)' },
  brushingFrequency: { type: String, default: 'Twice Daily' },
  flossing: { type: mongoose.Schema.Types.Mixed, default: true },
  mouthwashUsage: { type: mongoose.Schema.Types.Mixed, default: false },
  oralSymptoms: [{ type: String }],
  toothStainingLevel: { type: String, default: 'Mild Stains' },
  oralHealthScore: { type: Number, default: 85 },
  riskBreakdown: { type: mongoose.Schema.Types.Mixed, default: {} },
  summaryText: { type: String },
  source: { type: String, default: 'clinical-fallback-engine' },
  isMachineLearning: { type: Boolean, default: false },
}, { timestamps: true });

module.exports = mongoose.models.HealthAssessment || mongoose.model('HealthAssessment', healthAssessmentSchema);
