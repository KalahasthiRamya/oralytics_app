const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const SmokingHabit = require('../models/SmokingHabit');
const AlcoholHabit = require('../models/AlcoholHabit');
const WaterTracking = require('../models/WaterTracking');
const BrushingTracking = require('../models/BrushingTracking');
const HealthAssessment = require('../models/HealthAssessment');
const AIChatHistory = require('../models/AIChatHistory');
const dbStore = require('../data/dbStore');
const dbConfig = require('../config/db');
const firebaseAuthService = require('../services/firebaseAuthService');

const isDbConnected = () => dbConfig.isDbConnected();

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
    const userId = req.user && req.user.id ? String(req.user.id).trim() : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    const dbOnline = isDbConnected();
    if (process.env.REQUIRE_MONGODB === 'true' && !dbOnline) {
      return errorResponse(
        res,
        503,
        'Database Unavailable: MongoDB Atlas connection required under REQUIRE_MONGODB=true.'
      );
    }

    // 1. Fetch existing user record before mutating any profile fields
    let existingMongoUser = null;
    if (dbOnline) {
      try {
        const findQuery = User.findById(userId);
        existingMongoUser =
          findQuery && typeof findQuery.select === 'function'
            ? await findQuery.select('-password')
            : await findQuery;
      } catch (lookupErr) {
        return errorResponse(res, 500, 'Database lookup failed: ' + lookupErr.message);
      }
    }

    const existingLocalUser = dbStore.getUserById(userId);
    const existingUser = existingMongoUser || existingLocalUser;
    if (!existingUser) {
      return errorResponse(res, 404, 'User profile not found in database.');
    }

    const existingEmail =
      typeof existingUser.email === 'string' ? existingUser.email.trim().toLowerCase() : '';

    const { name, email, phone, age, gender, dentalProfile, privacySettings } = req.body || {};

    // 2. Enforce Firebase as the sole source of truth for email identity
    if (email !== undefined && email !== null) {
      if (typeof email !== 'string') {
        return errorResponse(res, 400, 'Invalid email format.');
      }
      const trimmedIncomingEmail = email.trim().toLowerCase();
      if (trimmedIncomingEmail.length > 0 && trimmedIncomingEmail !== existingEmail) {
        return errorResponse(
          res,
          400,
          'Email address cannot be modified directly. Email changes must be completed through verified Firebase Authentication.'
        );
      }
    }

    const updateFields = {};
    if (typeof name === 'string' && name.trim()) updateFields.name = name.trim();
    if (typeof phone === 'string' && phone.trim()) updateFields.phone = phone.trim();
    if (age !== undefined && age !== null && String(age).trim()) {
      updateFields.age = String(age).trim();
    }
    if (typeof gender === 'string' && gender.trim()) updateFields.gender = gender.trim();
    if (dentalProfile !== undefined) updateFields.dentalProfile = dentalProfile;
    if (privacySettings !== undefined) updateFields.privacySettings = privacySettings;

    let updatedMongoUser = null;

    // 3. Write to MongoDB first when connected; never fall through to dbStore on MongoDB error
    if (dbOnline) {
      try {
        const updateQuery = User.findByIdAndUpdate(
          userId,
          { $set: updateFields },
          { new: true, runValidators: true }
        );
        updatedMongoUser =
          updateQuery && typeof updateQuery.select === 'function'
            ? await updateQuery.select('-password')
            : await updateQuery;
      } catch (dbErr) {
        if (dbErr && dbErr.code === 11000) {
          return errorResponse(
            res,
            409,
            'Another account already uses one of the submitted unique profile fields.'
          );
        }
        if (dbErr && dbErr.name === 'ValidationError') {
          return errorResponse(res, 400, 'Profile validation failed: ' + dbErr.message);
        }
        return errorResponse(res, 500, 'Database write failed: ' + dbErr.message);
      }

      if (!updatedMongoUser) {
        return errorResponse(res, 404, 'User profile not found in database.');
      }
    }

    // 4. Sync allowed profile fields to dbStore while strictly preserving verified email & flag
    const localUser = existingLocalUser
      ? { ...existingLocalUser }
      : {
          id: userId,
          name: existingUser.name,
          email: existingUser.email,
          isEmailVerified: Boolean(existingUser.isEmailVerified),
        };
    if (updateFields.name !== undefined) localUser.name = updateFields.name;
    if (updateFields.phone !== undefined) localUser.phone = updateFields.phone;
    if (updateFields.age !== undefined) localUser.age = updateFields.age;
    if (updateFields.gender !== undefined) localUser.gender = updateFields.gender;
    if (dentalProfile !== undefined) localUser.dentalProfile = dentalProfile;
    if (privacySettings !== undefined) localUser.privacySettings = privacySettings;
    localUser.email = existingUser.email;
    localUser.isEmailVerified = Boolean(existingUser.isEmailVerified);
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
      isEmailVerified: Boolean(resultUser.isEmailVerified),
      isPhoneVerified: Boolean(resultUser.isPhoneVerified),
      oralHealthScore: resultUser.oralHealthScore ?? 78,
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
    const userId = req.user && req.user.id ? String(req.user.id).trim() : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    const dbOnline = isDbConnected();
    if (process.env.REQUIRE_MONGODB === 'true' && !dbOnline) {
      return errorResponse(
        res,
        503,
        'Database Unavailable: MongoDB Atlas connection required under REQUIRE_MONGODB=true.'
      );
    }

    let mongoUser = null;
    if (dbOnline) {
      const userQuery = User.findById(userId);
      mongoUser =
        userQuery && typeof userQuery.select === 'function'
          ? await userQuery.select('_id firebaseUid email')
          : await userQuery;
    }

    const localUser = dbStore.getUserById(userId);
    const existingUser = mongoUser || localUser;

    if (!existingUser) {
      return errorResponse(res, 404, 'User account not found.');
    }

    const resolvedFirebaseUid =
      (req.user && typeof req.user.firebaseUid === 'string' && req.user.firebaseUid.trim()) ||
      (mongoUser && typeof mongoUser.firebaseUid === 'string' && mongoUser.firebaseUid.trim()) ||
      (localUser && typeof localUser.firebaseUid === 'string' && localUser.firebaseUid.trim()) ||
      '';

    // Delete Firebase Auth user FIRST so local/MongoDB data is preserved if Firebase deletion fails.
    if (resolvedFirebaseUid) {
      const fbDeleteRes = await firebaseAuthService.deleteUserByUid(resolvedFirebaseUid);
      if (!fbDeleteRes || fbDeleteRes.deleted !== true) {
        const statusCode = fbDeleteRes && fbDeleteRes.statusCode ? fbDeleteRes.statusCode : 502;
        const message =
          (fbDeleteRes && fbDeleteRes.message) ||
          'Failed to delete Firebase authentication account. Local data was preserved.';
        return errorResponse(res, statusCode, message);
      }

      if (typeof firebaseAuthService.deleteUserFirestoreData === 'function') {
        const fsDeleteRes = await firebaseAuthService.deleteUserFirestoreData(resolvedFirebaseUid);
        if (!fsDeleteRes || fsDeleteRes.deleted !== true) {
          console.warn(
            `[DELETE ACCOUNT] Best-effort Firestore cleanup did not complete (${fsDeleteRes?.reason || 'UNKNOWN_ERROR'}).`
          );
        }
      }
    }

    // Purge MongoDB user and all six related collections strictly (do not mask errors).
    if (dbOnline) {
      try {
        await Promise.all([
          User.findByIdAndDelete(userId),
          SmokingHabit.deleteMany({ userId }),
          AlcoholHabit.deleteMany({ userId }),
          WaterTracking.deleteMany({ userId }),
          BrushingTracking.deleteMany({ userId }),
          HealthAssessment.deleteMany({ userId }),
          AIChatHistory.deleteMany({ userId }),
        ]);
      } catch (dbErr) {
        console.error('MongoDB account cleanup error:', dbErr.message);
        return errorResponse(
          res,
          500,
          'Failed to delete all user records from database. Please contact support to complete cleanup.'
        );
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
