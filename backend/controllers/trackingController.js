const { successResponse, errorResponse } = require('../utils/apiResponse');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const WaterTracking = require('../models/WaterTracking');
const BrushingTracking = require('../models/BrushingTracking');

const getUserTrackingState = async (userId) => {
  let cigarettes = 0;
  let drinks = 0;
  let water = 0.0;
  let brushingAM = false;
  let brushingPM = false;

  const startOfDay = new Date(new Date().setHours(0,0,0,0));
  const todayStr = new Date().toISOString().split('T')[0];

  // 1. Try Primary MongoDB Database FIRST
  if (isDbConnected()) {
    try {
      const smokeDocs = await SmokingHabit.find({ userId, loggedAt: { $gte: startOfDay } });
      smokeDocs.forEach(s => cigarettes += (s.count || 1));

      const alcoholDocs = await AlcoholHabit.find({ userId, loggedAt: { $gte: startOfDay } });
      alcoholDocs.forEach(a => drinks += (a.count || 1));

      const waterDocs = await WaterTracking.find({ userId, loggedAt: { $gte: startOfDay } });
      waterDocs.forEach(w => water += (w.liters || 0.25));

      const brushingDoc = await BrushingTracking.findOne({ userId, loggedDate: todayStr });
      if (brushingDoc) {
        brushingAM = brushingDoc.morning || false;
        brushingPM = brushingDoc.night || false;
      }

      return {
        userId,
        cigarettesLoggedToday: cigarettes,
        drinksLoggedToday: drinks,
        waterIntakeLiters: Math.min(5.0, Math.round(water * 100) / 100),
        brushingAM,
        brushingPM,
        flossing: true,
      };
    } catch (_) {}
  }

  // 2. Fallback to dbStore JSON database store if MongoDB offline
  const userHabits = dbStore.getHabitsByUserId(userId);
  const todayHabits = userHabits.filter(h => h.createdAt && h.createdAt.startsWith(todayStr));

  todayHabits.forEach(h => {
    if (h.type === 'smoke') cigarettes += (h.data?.count || 1);
    if (h.type === 'alcohol') drinks += (h.data?.count || 1);
    if (h.type === 'water') water += (h.data?.liters || 0.25);
    if (h.type === 'brushing') {
      if (h.data?.morning !== undefined) brushingAM = h.data.morning;
      if (h.data?.night !== undefined) brushingPM = h.data.night;
    }
  });

  return {
    userId,
    cigarettesLoggedToday: cigarettes,
    drinksLoggedToday: drinks,
    waterIntakeLiters: Math.min(5.0, Math.round(water * 100) / 100),
    brushingAM,
    brushingPM,
    flossing: true,
  };
};

const logSmoking = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const { count = 1, trigger = 'Stress' } = req.body;

    let mongoRecord = null;
    if (isDbConnected()) {
      try {
        mongoRecord = await SmokingHabit.create({ userId, count, trigger });
      } catch (dbErr) {
        console.warn("MongoDB Smoking log warning:", dbErr.message);
      }
    }

    const localRecord = dbStore.saveHabit({ userId, type: 'smoke', data: { count, trigger } });
    const state = await getUserTrackingState(userId);

    return successResponse(res, 200, `Logged ${count} cigarette(s) (${trigger} trigger)`, {
      record: mongoRecord || localRecord,
      summary: state,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Database error logging smoking: ' + err.message);
  }
};

const logAlcohol = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const countVal = req.body.count !== undefined ? req.body.count : req.body.units;
    const count = countVal !== undefined ? parseInt(countVal) : 1;
    const drinkType = req.body.drinkType || req.body.beverageType || 'Beer';

    let mongoRecord = null;
    if (isDbConnected()) {
      try {
        mongoRecord = await AlcoholHabit.create({ userId, count, drinkType });
      } catch (dbErr) {
        console.warn("MongoDB Alcohol log warning:", dbErr.message);
      }
    }

    const localRecord = dbStore.saveHabit({ userId, type: 'alcohol', data: { count, drinkType } });
    const state = await getUserTrackingState(userId);

    return successResponse(res, 200, `Logged ${count} ${drinkType}(s)`, {
      record: mongoRecord || localRecord,
      summary: state,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Database error logging alcohol: ' + err.message);
  }
};

const logWater = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const rawVal = req.body.liters !== undefined ? req.body.liters : req.body.amount;
    const liters = rawVal !== undefined ? parseFloat(rawVal) : 0.25;

    let mongoRecord = null;
    if (isDbConnected()) {
      try {
        mongoRecord = await WaterTracking.create({ userId, liters, glasses: Math.ceil(liters / 0.25) });
      } catch (dbErr) {
        console.warn("MongoDB Water log warning:", dbErr.message);
      }
    }

    const localRecord = dbStore.saveHabit({ userId, type: 'water', data: { liters } });
    const state = await getUserTrackingState(userId);

    return successResponse(res, 200, `Logged ${liters}L water intake`, {
      record: mongoRecord || localRecord,
      summary: state,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Database error logging water: ' + err.message);
  }
};

const logBrushing = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const { morning, night } = req.body;
    const todayStr = new Date().toISOString().split('T')[0];

    let mongoRecord = null;
    if (isDbConnected()) {
      try {
        mongoRecord = await BrushingTracking.findOneAndUpdate(
          { userId, loggedDate: todayStr },
          { userId, loggedDate: todayStr, morning: !!morning, night: !!night },
          { upsert: true, new: true }
        );
      } catch (dbErr) {
        console.warn("MongoDB Brushing log warning:", dbErr.message);
      }
    }

    const localRecord = dbStore.saveHabit({ userId, type: 'brushing', data: { morning, night } });
    const state = await getUserTrackingState(userId);

    return successResponse(res, 200, 'Brushing routine updated in database', {
      record: mongoRecord || localRecord,
      summary: state,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Database error logging brushing: ' + err.message);
  }
};

const getDailySummary = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : 'demo_user';
    const state = await getUserTrackingState(userId);
    return successResponse(res, 200, 'Daily habit tracking summary', state);
  } catch (err) {
    return errorResponse(res, 500, err.message);
  }
};

module.exports = {
  logSmoking,
  logAlcohol,
  logWater,
  logBrushing,
  getDailySummary,
};
