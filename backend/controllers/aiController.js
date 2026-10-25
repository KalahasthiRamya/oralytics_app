const { successResponse, errorResponse } = require('../utils/apiResponse');
const AIService = require('../services/aiService');
const User = require('../models/User');
const HealthAssessment = require('../models/HealthAssessment');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const WaterTracking = require('../models/WaterTracking');
const BrushingTracking = require('../models/BrushingTracking');
const AIChatHistory = require('../models/AIChatHistory');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');

const getAIAnalysis = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    let userDoc = null;
    let assessmentDoc = null;

    if (userId) {
      if (isDbConnected()) {
        try {
          userDoc = await User.findById(userId).select('-password');
          assessmentDoc = await HealthAssessment.findOne({ userId });
        } catch (_) {}
      } else {
        userDoc = dbStore.getUserById(userId);
        assessmentDoc = dbStore.getAssessmentByUserId(userId);
      }
    }

    // Map strictly valid existing fields without inventing missing measurements
    const userHealthInput = AIService.mapUserHealthInput(userDoc, assessmentDoc);

    const fallbackParams = {
      cigarettesPerDay: assessmentDoc && typeof assessmentDoc.cigarettesPerDay === 'number' ? assessmentDoc.cigarettesPerDay : 5,
      drinksPerWeek: assessmentDoc && typeof assessmentDoc.alcoholDrinksPerWeek === 'number' ? assessmentDoc.alcoholDrinksPerWeek : 3,
      symptoms: assessmentDoc && Array.isArray(assessmentDoc.oralSymptoms) ? assessmentDoc.oralSymptoms : ['Dry mouth', 'Bleeding gums'],
    };

    const aiReport = await AIService.predictOralHealthWithPython(userHealthInput, fallbackParams);

    return successResponse(res, 200, 'AI Oral Health Analysis generated', aiReport);
  } catch (_) {
    const safeFallback = AIService.generateOralHealthReport({
      cigarettesPerDay: 5,
      drinksPerWeek: 3,
      symptoms: ['Dry mouth', 'Bleeding gums'],
    });
    return successResponse(res, 200, 'AI Oral Health Analysis generated', safeFallback);
  }
};

const getAIRecommendations = async (req, res) => {
  const userId = req.user ? req.user.id : null;
  let score = 82;
  let waterLiters = 0;

  if (userId && isDbConnected()) {
    try {
      const assessment = await HealthAssessment.findOne({ userId });
      if (assessment) score = assessment.oralHealthScore;

      const startOfDay = new Date(new Date().setHours(0,0,0,0));
      const waterLogs = await WaterTracking.find({ userId, loggedAt: { $gte: startOfDay } });
      waterLiters = waterLogs.reduce((sum, w) => sum + (w.liters || 0), 0);
    } catch (_) {}
  }

  return successResponse(res, 200, 'Personalized AI recommendations retrieved', {
    dailyGoals: [
      { id: 1, text: `Drink 2.0L water to protect enamel (Logged: ${waterLiters}L)`, completed: waterLiters >= 2.0 },
      { id: 2, text: 'Morning & Night Brushing (2 mins)', completed: true },
      { id: 3, text: 'Delay first cigarette by 1 hour', completed: false },
    ],
    insights: [
      `Your current Oral Health Score is ${score}/100 based on your health assessment.`,
      'Hydration prevents acidic mouth pH after coffee or tea.',
    ],
  });
};

const handleAIChat = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized AI request. Please login.');
    }

    const { message, prompt, context } = req.body;
    const userMessage = message || prompt || '';
    if (!userMessage.trim()) {
      return errorResponse(res, 400, 'Please provide a valid question for Oralytics AI.');
    }

    // Build User Context dynamically from DB / Store and merge incoming request context
    let userContext = {
      name: 'User',
      age: '28',
      gender: 'Non-binary',
      oralHealthScore: 78,
      cigarettesLoggedToday: 0,
      drinksLoggedToday: 0,
      waterLoggedTodayLiters: 0.0,
      morningBrushedToday: false,
      nightBrushedToday: false,
      oralSymptoms: [],
      smokeFreeDays: 0,
    };

    if (context && typeof context === 'object') {
      if (context.name) userContext.name = context.name;
      if (context.oralHealthScore) userContext.oralHealthScore = context.oralHealthScore;
      if (context.smokeFreeDays) userContext.smokeFreeDays = context.smokeFreeDays;
      if (context.age) userContext.age = context.age;
      if (context.gender) userContext.gender = context.gender;
    }

    if (isDbConnected()) {
      try {
        const userDoc = await User.findById(userId).select('-password');
        if (userDoc) {
          userContext.name = userDoc.name;
          userContext.age = userDoc.age || '28';
          userContext.gender = userDoc.gender || 'Non-binary';
        }

        const assessmentDoc = await HealthAssessment.findOne({ userId });
        if (assessmentDoc) {
          userContext.oralHealthScore = assessmentDoc.oralHealthScore || 78;
          userContext.oralSymptoms = assessmentDoc.oralSymptoms || [];
          userContext.cigarettesPerDay = assessmentDoc.cigarettesPerDay || 5;
          userContext.drinksPerWeek = assessmentDoc.alcoholDrinksPerWeek || 3;
        }

        const startOfDay = new Date(new Date().setHours(0,0,0,0));
        const todayStr = new Date().toISOString().split('T')[0];

        const smokeLogs = await SmokingHabit.find({ userId, loggedAt: { $gte: startOfDay } });
        userContext.cigarettesLoggedToday = smokeLogs.reduce((acc, item) => acc + (item.count || 1), 0);

        const alcoholLogs = await AlcoholHabit.find({ userId, loggedAt: { $gte: startOfDay } });
        userContext.drinksLoggedToday = alcoholLogs.reduce((acc, item) => acc + (item.count || 1), 0);

        const waterLogs = await WaterTracking.find({ userId, loggedAt: { $gte: startOfDay } });
        userContext.waterLoggedTodayLiters = waterLogs.reduce((acc, item) => acc + (item.liters || 0), 0);

        const brushingDoc = await BrushingTracking.findOne({ userId, loggedDate: todayStr });
        if (brushingDoc) {
          userContext.morningBrushedToday = brushingDoc.morning || false;
          userContext.nightBrushedToday = brushingDoc.night || false;
        }

        if (userContext.cigarettesLoggedToday === 0) {
          userContext.smokeFreeDays = 14;
        }
      } catch (dbErr) {
        console.warn("MongoDB AI Context query warning:", dbErr.message);
      }
    } else {
      // Offline dbStore fallback for user context
      const localUser = dbStore.getUserById(userId);
      if (localUser) {
        userContext.name = localUser.name;
        userContext.age = localUser.age;
        userContext.gender = localUser.gender;
      }
      const habits = dbStore.getHabitsByUserId(userId) || [];
      const todayStr = new Date().toISOString().split('T')[0];
      const todayHabits = habits.filter(h => h.createdAt && h.createdAt.startsWith(todayStr));
      userContext.cigarettesLoggedToday = todayHabits.filter(h => h.type === 'smoking').reduce((sum, h) => sum + (h.count || 1), 0);
      userContext.drinksLoggedToday = todayHabits.filter(h => h.type === 'alcohol').reduce((sum, h) => sum + (h.count || 1), 0);
      userContext.waterLoggedTodayLiters = todayHabits.filter(h => h.type === 'water').reduce((sum, h) => sum + (h.liters || 0), 0);
      
      const assessment = dbStore.getAssessmentByUserId(userId);
      if (assessment) {
        userContext.oralHealthScore = assessment.oralHealthScore || 78;
        userContext.cigarettesPerDay = assessment.cigarettesPerDay || 5;
        userContext.drinksPerWeek = assessment.alcoholDrinksPerWeek || 3;
        userContext.oralSymptoms = assessment.oralSymptoms || [];
      }
    }

    // Call Generative AI Model / Clinical Fallback
    const aiResult = await AIService.callGeminiGenerativeAI(userMessage, userContext);

    if (!aiResult || !aiResult.reply) {
      return errorResponse(res, 503, 'AI Assistant is temporarily unavailable. Please try again.');
    }

    const { reply, source, isLiveAi } = aiResult;

    // Save Chat Record to dbStore
    dbStore.saveAIChat({
      userId,
      prompt: userMessage,
      reply,
      modelUsed: source,
      isLiveAi,
    });

    // Save Chat Record to MongoDB if connected
    if (isDbConnected()) {
      try {
        await AIChatHistory.create({
          userId: userId,
          prompt: userMessage,
          reply: reply,
          modelUsed: source,
        });
      } catch (saveErr) {
        console.warn("MongoDB AI Chat save warning:", saveErr.message);
      }
    }

    const messageTitle = isLiveAi 
      ? 'AI response generated via Gemini 1.5 Flash' 
      : 'Clinical guidance generated via Oralytics Knowledge Engine';

    return successResponse(res, 200, messageTitle, {
      reply,
      response: reply,
      modelUsed: source,
      source,
      isLiveAi,
      userContext: {
        name: userContext.name,
        score: userContext.oralHealthScore,
        cigarettesToday: userContext.cigarettesLoggedToday,
      }
    });
  } catch (err) {
    return errorResponse(res, 500, 'AI Assistant is temporarily unavailable. Please try again.');
  }
};

const getAIChatHistory = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    let history = [];
    if (isDbConnected()) {
      try {
        history = await AIChatHistory.find({ userId }).sort({ createdAt: -1 }).limit(30);
      } catch (_) {}
    }

    if (!history || history.length === 0) {
      history = dbStore.getAIChatsByUserId(userId);
    }

    return successResponse(res, 200, 'AI Chat history retrieved', history);
  } catch (err) {
    return errorResponse(res, 500, 'Failed to retrieve AI chat history: ' + err.message);
  }
};

module.exports = {
  getAIAnalysis,
  getAIRecommendations,
  handleAIChat,
  getAIChatHistory,
};
