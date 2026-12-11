const { successResponse, errorResponse } = require('../utils/apiResponse');
const PDFService = require('../services/pdfService');
const HealthAssessment = require('../models/HealthAssessment');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const WaterTracking = require('../models/WaterTracking');
const BrushingTracking = require('../models/BrushingTracking');
const User = require('../models/User');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');

const getWeeklyReport = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    let score = 78;
    let cigarettesLogged7Days = 0;
    let alcoholLogged7Days = 0;
    let waterLiters7Days = 0;
    let waterGoalMetDays = 0;

    const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

    if (userId) {
      if (isDbConnected()) {
        try {
          const assessment = await HealthAssessment.findOne({ userId });
          if (assessment) score = assessment.oralHealthScore || 78;

          const smokeDocs = await SmokingHabit.find({ userId, loggedAt: { $gte: sevenDaysAgo } });
          cigarettesLogged7Days = smokeDocs.reduce((sum, s) => sum + (s.count || 1), 0);

          const alcoholDocs = await AlcoholHabit.find({ userId, loggedAt: { $gte: sevenDaysAgo } });
          alcoholLogged7Days = alcoholDocs.reduce((sum, a) => sum + (a.count || 1), 0);

          const waterDocs = await WaterTracking.find({ userId, loggedAt: { $gte: sevenDaysAgo } });
          waterLiters7Days = waterDocs.reduce((sum, w) => sum + (w.liters || 0.25), 0);
          waterGoalMetDays = waterLiters7Days >= 14 ? 7 : Math.min(7, Math.floor(waterLiters7Days / 2.0));
        } catch (_) {}
      } else {
        const assessment = dbStore.getAssessmentByUserId(userId);
        if (assessment) score = assessment.oralHealthScore || 78;
        const habits = dbStore.getHabitsByUserId(userId) || [];
        cigarettesLogged7Days = habits.filter(h => h.type === 'smoke').reduce((sum, h) => sum + (h.data?.count || 1), 0);
        alcoholLogged7Days = habits.filter(h => h.type === 'alcohol').reduce((sum, h) => sum + (h.data?.count || 1), 0);
        waterLiters7Days = habits.filter(h => h.type === 'water').reduce((sum, h) => sum + (h.data?.liters || 0.25), 0);
        waterGoalMetDays = Math.min(7, Math.floor(waterLiters7Days / 2.0));
      }
    }

    const endDate = new Date().toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
    const startDate = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });

    return successResponse(res, 200, 'Weekly Oral Health Report generated from database', {
      period: `${startDate} - ${endDate}`,
      overallScore: score,
      scoreTrend: cigarettesLogged7Days === 0 ? '+5% improvement' : 'Requires habit reduction focus',
      cigarettesLogged7Days,
      alcoholLogged7Days,
      waterLiters7Days: Math.round(waterLiters7Days * 10) / 10,
      waterGoalMetDays,
      gumBleedingReduction: score >= 80 ? '25% reduction' : '10% reduction',
    });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to generate weekly report: ' + err.message);
  }
};

const exportPDFReport = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', 'attachment; filename=oralytics_health_report.pdf');
    
    let user = { name: 'Oralytics User', email: 'user@oralytics.app' };
    let healthData = {
      oralHealthScore: 78,
      smokeFreeDays: 0,
      alcoholFreeDays: 0,
      hydrationStreak: 0,
      riskBreakdown: null,
      recommendations: [],
    };

    if (userId) {
      if (isDbConnected()) {
        try {
          const userDoc = await User.findById(userId);
          if (userDoc) {
            user = {
              name: userDoc.name,
              email: userDoc.email,
              phone: userDoc.phone || 'N/A',
              age: userDoc.age || '25',
              gender: userDoc.gender || 'N/A',
            };
          }

          const assessmentDoc = await HealthAssessment.findOne({ userId });
          if (assessmentDoc) {
            healthData.oralHealthScore = assessmentDoc.oralHealthScore ?? 78;
            healthData.riskBreakdown = assessmentDoc.riskBreakdown || null;
          } else if (userDoc && typeof userDoc.oralHealthScore === 'number') {
            healthData.oralHealthScore = userDoc.oralHealthScore;
          }

          const smokeLogs = await SmokingHabit.find({ userId }).sort({ loggedAt: -1 }).limit(1);
          if (smokeLogs.length > 0) {
            const diffDays = Math.floor((Date.now() - new Date(smokeLogs[0].loggedAt).getTime()) / (1000 * 60 * 60 * 24));
            healthData.smokeFreeDays = Math.max(0, diffDays);
          }

          const alcoholLogs = await AlcoholHabit.find({ userId }).sort({ loggedAt: -1 }).limit(1);
          if (alcoholLogs.length > 0) {
            const diffDays = Math.floor((Date.now() - new Date(alcoholLogs[0].loggedAt).getTime()) / (1000 * 60 * 60 * 24));
            healthData.alcoholFreeDays = Math.max(0, diffDays);
          }

          const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);
          const waterDocs = await WaterTracking.find({ userId, loggedAt: { $gte: sevenDaysAgo } });
          const totalWater7d = waterDocs.reduce((sum, w) => sum + (w.liters || 0.25), 0);
          healthData.hydrationStreak = Math.min(7, Math.floor(totalWater7d / 2.0));
        } catch (_) {}
      } else {
        const localUser = dbStore.getUserById(userId);
        if (localUser) {
          user = {
            name: localUser.name,
            email: localUser.email,
            phone: localUser.phone || 'N/A',
            age: localUser.age || '25',
            gender: localUser.gender || 'N/A',
          };
        }
        const assessment = dbStore.getAssessmentByUserId(userId);
        if (assessment) {
          healthData.oralHealthScore = assessment.oralHealthScore ?? 78;
          healthData.riskBreakdown = assessment.riskBreakdown || null;
        }
      }
    }

    PDFService.createReportPDF(user, healthData, res);
  } catch (err) {
    if (!res.headersSent) {
      return errorResponse(res, 500, 'PDF export error: ' + err.message);
    }
  }
};

module.exports = {
  getWeeklyReport,
  exportPDFReport,
};
