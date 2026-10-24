const { successResponse, errorResponse } = require('../utils/apiResponse');
const AIService = require('../services/aiService');
const dbStore = require('../data/dbStore');
const HealthAssessment = require('../models/HealthAssessment');
const { isDbConnected } = require('../config/db');

const submitAssessment = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const data = req.body || {};

    const aiReport = AIService.generateOralHealthReport({
      cigarettesPerDay: data.cigarettesPerDay || 5,
      drinksPerWeek: data.alcoholDrinksPerWeek || 3,
      symptoms: data.oralSymptoms || ['Dry mouth'],
    });

    const assessmentPayload = {
      userId,
      smokingDuration: data.smokingDuration || '2-5 years',
      cigarettesPerDay: data.cigarettesPerDay !== undefined ? data.cigarettesPerDay : 5,
      smokingTriggers: data.smokingTriggers || ['Stress'],
      alcoholDrinksPerWeek: data.alcoholDrinksPerWeek !== undefined ? data.alcoholDrinksPerWeek : 3,
      alcoholFrequency: data.alcoholFrequency || 'Weekly',
      waterIntakeLiters: data.waterIntakeLiters !== undefined ? data.waterIntakeLiters : 2.0,
      sleepHours: data.sleepHours || 'Great (7-8 hrs)',
      brushingFrequency: data.brushingFrequency || 'Twice Daily',
      flossing: typeof data.flossing === 'string' ? (data.flossing !== 'never' && data.flossing !== 'false') : (data.flossing !== undefined ? Boolean(data.flossing) : true),
      mouthwashUsage: typeof data.mouthwashUsage === 'string' ? (data.mouthwashUsage !== 'never' && data.mouthwashUsage !== 'false') : (data.mouthwashUsage !== undefined ? Boolean(data.mouthwashUsage) : false),
      oralSymptoms: data.oralSymptoms || ['Dry mouth'],
      toothStainingLevel: data.toothStainingLevel || 'Mild Stains',
      oralHealthScore: aiReport.oralHealthScore || 85,
      riskBreakdown: aiReport.riskBreakdown || { gumBleedingRisk: 45, enamelStainRisk: 65, dryMouthRisk: 30 },
      createdAt: new Date().toISOString(),
    };

    // Save to dbStore JSON database
    dbStore.saveAssessment(assessmentPayload);

    // Save to Mongoose MongoDB model if connected
    if (isDbConnected()) {
      try {
        await HealthAssessment.findOneAndUpdate(
          { userId },
          assessmentPayload,
          { upsert: true, new: true }
        );
      } catch (dbErr) {
        console.warn("MongoDB Assessment Save warning:", dbErr.message);
      }
    }

    return successResponse(res, 201, 'Health assessment submitted and saved successfully', {
      assessment: assessmentPayload,
      aiReport,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to submit health assessment: ' + err.message);
  }
};

const getAssessmentSummary = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';

    // Try MongoDB first if connected
    if (isDbConnected()) {
      try {
        const mongoRecord = await HealthAssessment.findOne({ userId });
        if (mongoRecord) {
          return successResponse(res, 200, 'Latest health assessment retrieved', mongoRecord);
        }
      } catch (_) {}
    }

    // Fallback to dbStore JSON database
    const localRecord = dbStore.getAssessmentByUserId(userId);
    return successResponse(res, 200, 'Latest health assessment retrieved', localRecord || {
      userId,
      smokingDuration: '2-5 years',
      cigarettesPerDay: 5,
      smokingTriggers: ['Stress'],
      alcoholDrinksPerWeek: 3,
      alcoholFrequency: 'Weekly',
      waterIntakeLiters: 2.0,
      sleepHours: 'Great (7-8 hrs)',
      brushingFrequency: 'Twice Daily',
      flossing: true,
      mouthwashUsage: false,
      oralSymptoms: ['Dry mouth'],
      toothStainingLevel: 'Mild Stains',
      oralHealthScore: 85,
    });
  } catch (err) {
    return errorResponse(res, 500, err.message);
  }
};

module.exports = {
  submitAssessment,
  getAssessmentSummary,
};
