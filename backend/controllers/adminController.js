const mongoose = require('mongoose');
const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const HealthAssessment = require('../models/HealthAssessment');
const SmokingHabit = require('../models/SmokingHabit');
const dbStore = require('../data/dbStore');

const getDashboardStats = async (req, res) => {
  const dbConnected = mongoose.connection.readyState === 1;
  if (!dbConnected && process.env.REQUIRE_MONGODB === 'true') {
    return errorResponse(res, 503, 'Database unavailable');
  }

  if (!dbConnected) {
    const users = dbStore.getUsers();
    const assessments = dbStore.data.assessments || [];
    const assessmentScores = assessments
      .map((a) => Number(a.oralHealthScore))
      .filter((s) => Number.isFinite(s));
    let averageOralHealthScore = 0;
    if (assessmentScores.length > 0) {
      const avg = assessmentScores.reduce((sum, s) => sum + s, 0) / assessmentScores.length;
      averageOralHealthScore = Math.round(avg * 10) / 10;
    } else if (users.length > 0) {
      const userScores = users
        .map((u) => Number(u.oralHealthScore))
        .filter((s) => Number.isFinite(s));
      if (userScores.length > 0) {
        const avg = userScores.reduce((sum, s) => sum + s, 0) / userScores.length;
        averageOralHealthScore = Math.round(avg * 10) / 10;
      }
    }

    return successResponse(res, 200, 'Admin Dashboard Statistics', {
      totalUsers: users.length,
      activeUsersToday: users.length,
      totalAssessmentsCompleted: assessments.length,
      averageOralHealthScore,
      smokeFreeDaysLoggedTotal: 0,
    });
  }

  try {
    const twentyFourHoursAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);

    const [
      totalUsers,
      activeUsersToday,
      totalAssessmentsCompleted,
      assessmentAvgAgg,
      latestSmokeLogsByUser,
    ] = await Promise.all([
      User.countDocuments(),
      User.countDocuments({ updatedAt: { $gte: twentyFourHoursAgo } }),
      HealthAssessment.countDocuments(),
      HealthAssessment.aggregate([
        { $group: { _id: null, avgScore: { $avg: '$oralHealthScore' } } },
      ]),
      SmokingHabit.aggregate([
        { $group: { _id: '$userId', latestLoggedAt: { $max: '$loggedAt' } } },
      ]),
    ]);

    let rawAvgScore =
      Array.isArray(assessmentAvgAgg) &&
      assessmentAvgAgg.length > 0 &&
      assessmentAvgAgg[0].avgScore != null
        ? Number(assessmentAvgAgg[0].avgScore)
        : null;

    if (rawAvgScore === null && totalUsers > 0) {
      const userAvgAgg = await User.aggregate([
        { $group: { _id: null, avgScore: { $avg: '$oralHealthScore' } } },
      ]);
      if (
        Array.isArray(userAvgAgg) &&
        userAvgAgg.length > 0 &&
        userAvgAgg[0].avgScore != null
      ) {
        rawAvgScore = Number(userAvgAgg[0].avgScore);
      }
    }

    const averageOralHealthScore =
      rawAvgScore !== null && Number.isFinite(rawAvgScore)
        ? Math.round(rawAvgScore * 10) / 10
        : 0;

    const nowMs = Date.now();
    const smokeFreeDaysLoggedTotal = Array.isArray(latestSmokeLogsByUser)
      ? latestSmokeLogsByUser.reduce((sum, entry) => {
          if (!entry || !entry.latestLoggedAt) return sum;
          const latestMs = new Date(entry.latestLoggedAt).getTime();
          if (Number.isNaN(latestMs)) return sum;
          return sum + Math.max(0, Math.floor((nowMs - latestMs) / 86400000));
        }, 0)
      : 0;

    return successResponse(res, 200, 'Admin Dashboard Statistics', {
      totalUsers,
      activeUsersToday,
      totalAssessmentsCompleted,
      averageOralHealthScore,
      smokeFreeDaysLoggedTotal,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to fetch admin dashboard statistics: ' + err.message);
  }
};

const getAllUsers = async (req, res) => {
  const dbConnected = mongoose.connection.readyState === 1;
  if (!dbConnected && process.env.REQUIRE_MONGODB === 'true') {
    return errorResponse(res, 503, 'Database unavailable');
  }

  if (!dbConnected) {
    const users = dbStore.getUsers().map((u) => ({
      id: u.id,
      name: u.name,
      email: u.email,
      phone: u.phone,
      age: u.age,
      gender: u.gender,
      createdAt: u.createdAt,
    }));
    return successResponse(res, 200, 'All registered database table entries', users);
  }

  try {
    const rawUsers = await User.find()
      .select('_id name email phone age gender createdAt')
      .sort({ createdAt: -1 })
      .lean();

    const users = rawUsers.map((u) => ({
      id: String(u._id),
      name: u.name,
      email: u.email,
      phone: u.phone,
      age: u.age,
      gender: u.gender,
      createdAt: u.createdAt,
    }));

    return successResponse(res, 200, 'All registered database table entries', users);
  } catch (err) {
    return errorResponse(res, 500, 'Failed to retrieve users: ' + err.message);
  }
};

module.exports = {
  getDashboardStats,
  getAllUsers,
};
