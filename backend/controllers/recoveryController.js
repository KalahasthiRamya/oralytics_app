const { successResponse } = require('../utils/apiResponse');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const HealthAssessment = require('../models/HealthAssessment');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');

const getSmokingRecovery = async (req, res) => {
  const userId = req.user ? req.user.id : null;
  let smokeFreeDays = 0;
  let moneySaved = 0.0;
  let cigarettesAvoided = 0;
  let cravingsResisted = 0;
  let baselineCigsPerDay = 5;

  if (userId) {
    if (isDbConnected()) {
      try {
        const assessment = await HealthAssessment.findOne({ userId });
        if (assessment && assessment.cigarettesPerDay) {
          baselineCigsPerDay = assessment.cigarettesPerDay;
        }

        const smokeLogs = await SmokingHabit.find({ userId }).sort({ loggedAt: -1 });
        if (smokeLogs.length === 0) {
          smokeFreeDays = 0;
          cigarettesAvoided = 0;
          cravingsResisted = 0;
        } else {
          const latestLog = smokeLogs[0];
          const daysDiff = Math.floor((Date.now() - new Date(latestLog.loggedAt).getTime()) / (1000 * 60 * 60 * 24));
          smokeFreeDays = Math.max(0, daysDiff);
          cravingsResisted = smokeLogs.length;
          const totalLogged = smokeLogs.reduce((sum, s) => sum + (s.count || 1), 0);
          cigarettesAvoided = Math.max(0, (baselineCigsPerDay * (smokeFreeDays + 1)) - totalLogged);
        }
      } catch (_) {}
    } else {
      const habits = dbStore.getHabitsByUserId(userId) || [];
      const smokeHabits = habits.filter(h => h.type === 'smoke');
      if (smokeHabits.length === 0) {
        smokeFreeDays = 0;
        cigarettesAvoided = 0;
        cravingsResisted = 0;
      } else {
        cravingsResisted = smokeHabits.length;
        smokeFreeDays = 0;
        cigarettesAvoided = 0;
      }
    }
  }

  moneySaved = Math.round(cigarettesAvoided * 0.75 * 100) / 100;

  return successResponse(res, 200, 'Smoking recovery details calculated from database', {
    smokeFreeDays,
    moneySaved,
    cigarettesAvoided,
    cravingsResisted,
    recoveryStage: smokeFreeDays >= 14 ? 'Action Stage (Week 2+)' : 'Initial Recovery Stage',
    substitutions: [
      'Chew sugar-free xylitol gum when urge strikes',
      'Practice 4-7-8 deep breathing exercise',
      'Drink a glass of cold iced water',
    ],
    achievements: [
      { id: 1, title: '24 Hours Smoke-Free', unlocked: smokeFreeDays >= 1, icon: 'shield' },
      { id: 2, title: '7 Days Streak', unlocked: smokeFreeDays >= 7, icon: 'star' },
      { id: 3, title: 'Clean Breath Master', unlocked: smokeFreeDays >= 30, icon: 'emoji_events' },
    ],
  });
};

const getAlcoholRecovery = async (req, res) => {
  const userId = req.user ? req.user.id : null;
  let alcoholFreeDays = 0;
  let unitsSaved = 0;

  if (userId) {
    if (isDbConnected()) {
      try {
        const alcoholLogs = await AlcoholHabit.find({ userId }).sort({ loggedAt: -1 });
        if (alcoholLogs.length === 0) {
          alcoholFreeDays = 0;
          unitsSaved = 0;
        } else {
          const latestLog = alcoholLogs[0];
          const daysDiff = Math.floor((Date.now() - new Date(latestLog.loggedAt).getTime()) / (1000 * 60 * 60 * 24));
          alcoholFreeDays = Math.max(0, daysDiff);
          unitsSaved = alcoholFreeDays * 2;
        }
      } catch (_) {}
    } else {
      alcoholFreeDays = 0;
      unitsSaved = 0;
    }
  }

  return successResponse(res, 200, 'Alcohol recovery details calculated from database', {
    alcoholFreeDays,
    unitsSaved,
    alternativeDrinks: [
      'Sparkling Mint Limeade',
      'Cucumber Ginger Mocktail',
      'Hibiscus Iced Tea',
    ],
    achievements: [
      { id: 1, title: 'First Dry Weekend', unlocked: alcoholFreeDays >= 2 },
      { id: 2, title: 'Hydration Hero', unlocked: alcoholFreeDays >= 7 },
    ],
  });
};

module.exports = {
  getSmokingRecovery,
  getAlcoholRecovery,
};
