const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const WaterTracking = require('../models/WaterTracking');
const BrushingTracking = require('../models/BrushingTracking');
const HealthAssessment = require('../models/HealthAssessment');
const AIChatHistory = require('../models/AIChatHistory');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');

const getProfile = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    let user = null;

    // 1. Query MongoDB Mongoose Model (Primary Source of Truth)
    if (isDbConnected()) {
      try {
        user = await User.findById(userId).select('-password');
        if (!user) {
          user = await User.findOne({ email: userId }).select('-password');
        }
      } catch (_) {}
    }

    // 2. Fallback to dbStore JSON store if MongoDB is offline or record not found
    if (!user) {
      user = dbStore.getUserById(userId);
    }

    if (!user) {
      return errorResponse(res, 404, 'User profile not found in database.');
    }

    const cleanUser = {
      id: user._id ? user._id.toString() : user.id,
      name: user.name,
      email: user.email,
      phone: user.phone || '',
      age: user.age || '25',
      gender: user.gender || 'Other',
      isEmailVerified: user.isEmailVerified || false,
      isPhoneVerified: user.isPhoneVerified || false,
      oralHealthScore: user.oralHealthScore || 78,
      dentalProfile: user.dentalProfile || {},
      privacySettings: user.privacySettings || {
        shareDataWithDentist: true,
        anonymousAnalytics: true,
        publicRecoveryStories: false,
      },
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
    };

    return successResponse(res, 200, 'User profile retrieved successfully', cleanUser);
  } catch (err) {
    return errorResponse(res, 500, 'Database query failed: ' + err.message);
  }
};

const updateProfile = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    const { name, email, phone, age, gender, dentalProfile, privacySettings } = req.body;

    let updatedMongoUser = null;

    // 1. Write to Primary MongoDB Mongoose Database FIRST
    if (isDbConnected()) {
      try {
        const updateFields = {};
        if (name) updateFields.name = name;
        if (email) updateFields.email = email;
        if (phone) updateFields.phone = phone;
        if (age) updateFields.age = age;
        if (gender) updateFields.gender = gender;
        if (dentalProfile !== undefined) updateFields.dentalProfile = dentalProfile;
        if (privacySettings !== undefined) updateFields.privacySettings = privacySettings;

        updatedMongoUser = await User.findByIdAndUpdate(
          userId,
          { $set: updateFields },
          { new: true, runValidators: true }
        ).select('-password');
      } catch (dbErr) {
        console.warn("MongoDB Profile update warning:", dbErr.message);
      }
    }

    // 2. Sync to dbStore JSON database store
    const localUser = dbStore.getUserById(userId) || { id: userId };
    if (name) localUser.name = name;
    if (email) localUser.email = email;
    if (phone) localUser.phone = phone;
    if (age) localUser.age = age;
    if (gender) localUser.gender = gender;
    if (dentalProfile !== undefined) localUser.dentalProfile = dentalProfile;
    if (privacySettings !== undefined) localUser.privacySettings = privacySettings;
    localUser.updatedAt = new Date().toISOString();
    dbStore.saveUser(localUser);

    const resultUser = updatedMongoUser || localUser;

    const cleanUser = {
      id: resultUser._id ? resultUser._id.toString() : (resultUser.id || userId),
      name: resultUser.name,
      email: resultUser.email,
      phone: resultUser.phone || '',
      age: resultUser.age || '25',
      gender: resultUser.gender || 'Other',
      isEmailVerified: resultUser.isEmailVerified || false,
      isPhoneVerified: resultUser.isPhoneVerified || false,
      oralHealthScore: resultUser.oralHealthScore || 78,
      dentalProfile: resultUser.dentalProfile || {},
      privacySettings: resultUser.privacySettings || {
        shareDataWithDentist: true,
        anonymousAnalytics: true,
        publicRecoveryStories: false,
      },
      updatedAt: resultUser.updatedAt || new Date().toISOString(),
    };

    return successResponse(res, 200, 'User profile updated successfully in database', cleanUser);
  } catch (err) {
    return errorResponse(res, 500, 'Database write failed: ' + err.message);
  }
};

const deleteAccount = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    if (isDbConnected()) {
      try {
        await User.findByIdAndDelete(userId);
        await Promise.allSettled([
          SmokingHabit.deleteMany({ userId }),
          AlcoholHabit.deleteMany({ userId }),
          WaterTracking.deleteMany({ userId }),
          BrushingTracking.deleteMany({ userId }),
          HealthAssessment.deleteMany({ userId }),
          AIChatHistory.deleteMany({ userId }),
        ]);
      } catch (dbErr) {
        console.warn("MongoDB delete account warning:", dbErr.message);
      }
    }

    // Purge from dbStore JSON store
    dbStore.deleteUser(userId);

    return successResponse(res, 200, 'User account and associated data deleted successfully.');
  } catch (err) {
    return errorResponse(res, 500, 'Failed to delete user account: ' + err.message);
  }
};

module.exports = {
  getProfile,
  updateProfile,
  deleteAccount,
};
