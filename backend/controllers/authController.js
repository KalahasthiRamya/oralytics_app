const { generateAccessToken, generateRefreshToken, verifyRefreshToken } = require('../utils/generateToken');
const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const dbStore = require('../data/dbStore');
const { isDbConnected, getDbStatus } = require('../config/db');
const firebaseAuthService = require('../services/firebaseAuthService');

const EMAIL_ONLY_AUTH_MESSAGE =
  'Only registered email address and password login via Firebase Authentication is supported.';
const FIREBASE_MANAGED_PASSWORD_MESSAGE =
  'Password reset, password update, and email verification are handled by Firebase Authentication.';

function extractIdToken(req) {
  const bodyToken = req.body && typeof req.body.idToken === 'string' ? req.body.idToken.trim() : '';
  if (bodyToken) return bodyToken;

  const authHeader = req.headers && typeof req.headers.authorization === 'string'
    ? req.headers.authorization
    : '';
  if (authHeader.startsWith('Bearer ')) {
    return authHeader.slice(7).trim();
  }
  return '';
}

function formatUserResponse(userDoc, fallbackId) {
  return {
    id: userDoc._id ? userDoc._id.toString() : (userDoc.id || fallbackId),
    firebaseUid: userDoc.firebaseUid || undefined,
    name: userDoc.name,
    email: userDoc.email,
    phone: userDoc.phone || '',
    age: userDoc.age || '25',
    gender: userDoc.gender || 'Other',
    isEmailVerified: Boolean(userDoc.isEmailVerified),
    isPhoneVerified: Boolean(userDoc.isPhoneVerified),
    oralHealthScore: userDoc.oralHealthScore ?? 78,
    dentalProfile: userDoc.dentalProfile || {},
    privacySettings: userDoc.privacySettings || {
      shareDataWithDentist: true,
      anonymousAnalytics: true,
      publicRecoveryStories: false,
    },
    createdAt: userDoc.createdAt,
    updatedAt: userDoc.updatedAt,
  };
}

function buildStorageMeta() {
  const dbStatus = getDbStatus();
  return {
    engine: dbStatus.connected ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
    isStaging: Boolean(dbStatus.isStaging),
    isProductionCluster: Boolean(dbStatus.isProductionCluster),
    warning: dbStatus.connected
      ? null
      : 'Operating in degraded offline mode. Data is NOT synced to MongoDB Atlas cluster.',
  };
}

async function verifyFirebaseRequest(req, res) {
  const idToken = extractIdToken(req);
  if (!idToken) {
    errorResponse(res, 401, 'Firebase ID token is required.');
    return null;
  }

  const tokenResult = await firebaseAuthService.verifyIdToken(idToken);
  if (!tokenResult || !tokenResult.valid) {
    const statusCode = tokenResult && tokenResult.statusCode === 403 ? 403 : 401;
    const reason = tokenResult && tokenResult.reason ? tokenResult.reason : 'INVALID_TOKEN';
    let message = 'Invalid Firebase authentication token. Please sign in again.';
    if (reason === 'TOKEN_EXPIRED') {
      message = 'Your Firebase session has expired. Please sign in again.';
    } else if (reason === 'TOKEN_REVOKED') {
      message = 'Your Firebase session has been revoked. Please sign in again.';
    } else if (reason === 'USER_DISABLED') {
      message = 'This account has been disabled. Please contact support.';
    } else if (reason === 'NO_TOKEN') {
      message = 'Firebase ID token is required.';
    }
    errorResponse(res, statusCode, message);
    return null;
  }

  if (tokenResult.signInProvider && tokenResult.signInProvider !== 'password') {
    errorResponse(res, 403, EMAIL_ONLY_AUTH_MESSAGE);
    return null;
  }

  const firebaseUid = tokenResult.uid ? String(tokenResult.uid).trim() : '';
  const verifiedEmail = tokenResult.email ? String(tokenResult.email).trim().toLowerCase() : '';
  if (!firebaseUid || !verifiedEmail) {
    errorResponse(res, 401, 'Verified Firebase token must include a valid UID and email address.');
    return null;
  }

  // CRITICAL SECURITY GUARD:
  // Never issue tokens, link existing MongoDB profiles, or create sessions unless email_verified === true.
  if (tokenResult.emailVerified !== true) {
    errorResponse(
      res,
      403,
      'Email verification required. Please click the verification link sent to your email address, then refresh to continue.',
      {
        code: 'EMAIL_NOT_VERIFIED',
        emailVerified: false,
        verificationRequired: true,
      }
    );
    return null;
  }

  return {
    firebaseUid,
    verifiedEmail,
    emailVerified: true,
    tokenName: tokenResult.payload && typeof tokenResult.payload.name === 'string'
      ? tokenResult.payload.name.trim()
      : '',
  };
}

async function resolveOrProvisionUser({
  firebaseUid,
  verifiedEmail,
  emailVerified,
  tokenName,
  profileInput = {},
}) {
  if (emailVerified !== true) {
    return {
      error: {
        statusCode: 403,
        message:
          'Email verification required before linking or accessing an Oralytics profile.',
        errors: {
          code: 'EMAIL_NOT_VERIFIED',
          emailVerified: false,
          verificationRequired: true,
        },
      },
    };
  }

  const rawName = typeof profileInput.name === 'string' ? profileInput.name.trim() : '';
  const rawPhone = typeof profileInput.phone === 'string' ? profileInput.phone.trim().replaceAll(' ', '') : '';
  const rawAge = typeof profileInput.age === 'string' ? profileInput.age.trim() : '';
  const rawGender = typeof profileInput.gender === 'string' ? profileInput.gender.trim() : '';
  const fallbackName = rawName || tokenName || verifiedEmail.split('@')[0] || 'Oralytics User';

  if (isDbConnected()) {
    let mongoUser = await User.findOne({ firebaseUid });

    if (!mongoUser) {
      mongoUser = await User.findOne({ email: verifiedEmail });
    }

    if (mongoUser) {
      if (mongoUser.firebaseUid && mongoUser.firebaseUid !== firebaseUid) {
        return {
          error: {
            statusCode: 409,
            message: 'This email address is already linked to another Firebase identity.',
          },
        };
      }

      let dirty = false;
      if (!mongoUser.firebaseUid) {
        mongoUser.firebaseUid = firebaseUid;
        dirty = true;
      }
      if (mongoUser.email !== verifiedEmail) {
        mongoUser.email = verifiedEmail;
        dirty = true;
      }
      if (emailVerified && !mongoUser.isEmailVerified) {
        mongoUser.isEmailVerified = true;
        dirty = true;
      }
      if ((!mongoUser.name || !mongoUser.name.trim()) && fallbackName) {
        mongoUser.name = fallbackName;
        dirty = true;
      }
      if ((!mongoUser.phone || !mongoUser.phone.trim()) && rawPhone) {
        mongoUser.phone = rawPhone;
        dirty = true;
      }
      if (dirty) {
        await mongoUser.save();
      }
      return { user: mongoUser, isNew: false };
    }

    try {
      const created = await User.create({
        firebaseUid,
        name: fallbackName,
        email: verifiedEmail,
        ...(rawPhone ? { phone: rawPhone } : {}),
        age: rawAge || '25',
        gender: rawGender || 'Other',
        isEmailVerified: emailVerified,
        isPhoneVerified: false,
      });
      return { user: created, isNew: true };
    } catch (createErr) {
      // Idempotent guard against concurrent duplicate requests
      if (createErr && createErr.code === 11000) {
        const racedUser =
          (await User.findOne({ firebaseUid })) || (await User.findOne({ email: verifiedEmail }));
        if (racedUser) {
          if (!racedUser.firebaseUid) {
            racedUser.firebaseUid = firebaseUid;
            await racedUser.save();
          }
          return { user: racedUser, isNew: false };
        }
      }
      throw createErr;
    }
  }

  // Offline / unit-test fallback (dbStore)
  let localUser = dbStore.findUserByFirebaseUid(firebaseUid);
  if (!localUser) {
    localUser = dbStore.findUserByEmailOrPhone(verifiedEmail, '');
  }

  if (localUser) {
    if (localUser.firebaseUid && localUser.firebaseUid !== firebaseUid) {
      return {
        error: {
          statusCode: 409,
          message: 'This email address is already linked to another Firebase identity.',
        },
      };
    }
    localUser.firebaseUid = firebaseUid;
    localUser.email = verifiedEmail;
    localUser.isEmailVerified = Boolean(localUser.isEmailVerified || emailVerified);
    if ((!localUser.name || !localUser.name.trim()) && fallbackName) {
      localUser.name = fallbackName;
    }
    if ((!localUser.phone || !localUser.phone.trim()) && rawPhone) {
      localUser.phone = rawPhone;
    }
    localUser.updatedAt = new Date().toISOString();
    dbStore.saveUser(localUser);
    return { user: localUser, isNew: false };
  }

  const createdLocal = {
    id: `user_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
    firebaseUid,
    name: fallbackName,
    email: verifiedEmail,
    phone: rawPhone,
    age: rawAge || '25',
    gender: rawGender || 'Other',
    isEmailVerified: emailVerified,
    isPhoneVerified: false,
    oralHealthScore: 78,
    dentalProfile: {},
    privacySettings: {
      shareDataWithDentist: true,
      anonymousAnalytics: true,
      publicRecoveryStories: false,
    },
    createdAt: new Date().toISOString(),
  };
  dbStore.saveUser(createdLocal);
  return { user: createdLocal, isNew: true };
}

const signup = async (req, res) => {
  try {
    const verified = await verifyFirebaseRequest(req, res);
    if (!verified) return;

    if (process.env.REQUIRE_MONGODB === 'true' && !isDbConnected()) {
      return errorResponse(
        res,
        503,
        'Database Unavailable: MongoDB Atlas connection required under REQUIRE_MONGODB=true.'
      );
    }

    const { name, phone, age, gender } = req.body || {};
    const resolution = await resolveOrProvisionUser({
      ...verified,
      profileInput: { name, phone, age, gender },
    });

    if (resolution.error) {
      return errorResponse(
        res,
        resolution.error.statusCode,
        resolution.error.message,
        resolution.error.errors || null
      );
    }

    const userRecord = resolution.user;
    const userId = userRecord._id ? userRecord._id.toString() : userRecord.id;
    const token = generateAccessToken(userId);
    const refreshToken = generateRefreshToken(userId);

    return successResponse(
      res,
      resolution.isNew ? 201 : 200,
      resolution.isNew
        ? 'Account created successfully in database'
        : 'Existing profile linked and authenticated successfully',
      {
        user: formatUserResponse(userRecord, userId),
        storage: buildStorageMeta(),
        token,
        refreshToken,
      }
    );
  } catch (err) {
    return errorResponse(res, 500, 'Database registration failed: ' + err.message);
  }
};

const login = async (req, res) => {
  try {
    const verified = await verifyFirebaseRequest(req, res);
    if (!verified) return;

    if (process.env.REQUIRE_MONGODB === 'true' && !isDbConnected()) {
      return errorResponse(
        res,
        503,
        'Database Unavailable: MongoDB Atlas connection required under REQUIRE_MONGODB=true.'
      );
    }

    const { name, phone, age, gender } = req.body || {};
    const resolution = await resolveOrProvisionUser({
      ...verified,
      profileInput: { name, phone, age, gender },
    });

    if (resolution.error) {
      return errorResponse(
        res,
        resolution.error.statusCode,
        resolution.error.message,
        resolution.error.errors || null
      );
    }

    const userRecord = resolution.user;
    const userId = userRecord._id ? userRecord._id.toString() : userRecord.id;
    const token = generateAccessToken(userId);
    const refreshToken = generateRefreshToken(userId);

    return successResponse(res, 200, 'Login successful', {
      user: formatUserResponse(userRecord, userId),
      storage: buildStorageMeta(),
      token,
      refreshToken,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Authentication failed: ' + err.message);
  }
};

const unsupportedAuthMethod = async (_req, res) => {
  return errorResponse(res, 403, EMAIL_ONLY_AUTH_MESSAGE);
};

const firebaseManagedPasswordEndpoint = async (_req, res) => {
  return errorResponse(res, 410, FIREBASE_MANAGED_PASSWORD_MESSAGE);
};

const googleAuth = unsupportedAuthMethod;
const microsoftAuth = unsupportedAuthMethod;
const appleAuth = unsupportedAuthMethod;
const phoneOtpLogin = unsupportedAuthMethod;

const sendVerificationEmail = firebaseManagedPasswordEndpoint;
const verifyEmailCode = firebaseManagedPasswordEndpoint;
const forgotPassword = firebaseManagedPasswordEndpoint;
const verifyResetPasswordCode = firebaseManagedPasswordEndpoint;
const resetPassword = firebaseManagedPasswordEndpoint;
const changePassword = firebaseManagedPasswordEndpoint;

const logout = async (_req, res) => {
  return successResponse(res, 200, 'Logged out successfully.');
};

const refreshAccessToken = async (req, res) => {
  try {
    const { refreshToken } = req.body || {};
    if (!refreshToken || typeof refreshToken !== 'string' || !refreshToken.trim()) {
      return errorResponse(res, 400, 'Refresh token is required.');
    }

    let decoded;
    try {
      decoded = verifyRefreshToken(refreshToken.trim());
    } catch (_) {
      return errorResponse(res, 401, 'Invalid or expired refresh token. Please sign in again.');
    }

    const userId = decoded && decoded.id ? String(decoded.id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Invalid refresh token payload.');
    }

    let existingUser = null;
    if (isDbConnected()) {
      try {
        existingUser = await User.findById(userId).select('_id isEmailVerified');
      } catch (_) {}
    }
    if (!existingUser) {
      existingUser = dbStore.getUserById(userId);
    }

    if (!existingUser) {
      return errorResponse(res, 401, 'User account associated with this session no longer exists.');
    }

    if (existingUser.isEmailVerified !== true) {
      return errorResponse(
        res,
        403,
        'Email verification required before refreshing session.',
        { code: 'EMAIL_NOT_VERIFIED', emailVerified: false, verificationRequired: true }
      );
    }

    const newAccessToken = generateAccessToken(userId);
    const newRefreshToken = generateRefreshToken(userId);

    return successResponse(res, 200, 'Token refreshed successfully', {
      token: newAccessToken,
      refreshToken: newRefreshToken,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to refresh access token: ' + err.message);
  }
};

module.exports = {
  signup,
  login,
  sendVerificationEmail,
  verifyEmailCode,
  googleAuth,
  microsoftAuth,
  appleAuth,
  phoneOtpLogin,
  forgotPassword,
  verifyResetPasswordCode,
  resetPassword,
  changePassword,
  refreshAccessToken,
  logout,
};
