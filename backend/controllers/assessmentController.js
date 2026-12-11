const { successResponse, errorResponse } = require('../utils/apiResponse');
const AIService = require('../services/aiService');
const dbStore = require('../data/dbStore');
const HealthAssessment = require('../models/HealthAssessment');
const User = require('../models/User');
const { isDbConnected } = require('../config/db');

const submitAssessment = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const data = req.body || {};

    let userDoc = null;
    if (isDbConnected() && userId !== 'demo_user') {
      try {
        userDoc = await User.findById(userId).select('-password');
      } catch (_) {}
    } else if (userId !== 'demo_user') {
      userDoc = dbStore.getUserById(userId);
    }

    const tempAssessment = {
      smokingDuration: data.smokingDuration || '2-5 years',
      cigarettesPerDay: data.cigarettesPerDay !== undefined ? Number(data.cigarettesPerDay) : 5,
      alcoholDrinksPerWeek: data.alcoholDrinksPerWeek !== undefined ? Number(data.alcoholDrinksPerWeek) : 3,
      waterIntakeLiters: data.waterIntakeLiters !== undefined ? Number(data.waterIntakeLiters) : 2.0,
      sleepHours: data.sleepHours || 'Great (7-8 hrs)',
      brushingFrequency: data.brushingFrequency || 'Twice Daily',
      flossing: data.flossing,
      mouthwashUsage: data.mouthwashUsage,
      oralSymptoms: Array.isArray(data.oralSymptoms) ? data.oralSymptoms : ['Dry mouth'],
    };

    const userHealthInput = AIService.mapUserHealthInput(userDoc, tempAssessment);
    const aiReport = await AIService.predictOralHealthWithPython(userHealthInput, {
      cigarettesPerDay: tempAssessment.cigarettesPerDay,
      drinksPerWeek: tempAssessment.alcoholDrinksPerWeek,
      symptoms: tempAssessment.oralSymptoms,
    });

    const assessmentPayload = {
      userId,
      smokingDuration: tempAssessment.smokingDuration,
      cigarettesPerDay: tempAssessment.cigarettesPerDay,
      smokingTriggers: data.smokingTriggers || ['Stress'],
      alcoholDrinksPerWeek: tempAssessment.alcoholDrinksPerWeek,
      alcoholFrequency: data.alcoholFrequency || 'Weekly',
      waterIntakeLiters: tempAssessment.waterIntakeLiters,
      sleepHours: tempAssessment.sleepHours,
      brushingFrequency: tempAssessment.brushingFrequency,
      flossing: typeof data.flossing === 'string' ? (data.flossing !== 'never' && data.flossing !== 'false') : (data.flossing !== undefined ? Boolean(data.flossing) : true),
      mouthwashUsage: typeof data.mouthwashUsage === 'string' ? (data.mouthwashUsage !== 'never' && data.mouthwashUsage !== 'false') : (data.mouthwashUsage !== undefined ? Boolean(data.mouthwashUsage) : false),
      oralSymptoms: tempAssessment.oralSymptoms,
      toothStainingLevel: data.toothStainingLevel || 'Mild Stains',
      oralHealthScore: aiReport.oralHealthScore || 85,
      riskBreakdown: aiReport.riskBreakdown || { gumBleedingRisk: 45, enamelStainRisk: 65, dryMouthRisk: 30 },
      summaryText: aiReport.summaryText || '',
      source: aiReport.source || 'clinical-fallback-engine',
      isMachineLearning: Boolean(aiReport.isMachineLearning),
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
        if (userId !== 'demo_user') {
          await User.findByIdAndUpdate(userId, { oralHealthScore: assessmentPayload.oralHealthScore });
        }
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
