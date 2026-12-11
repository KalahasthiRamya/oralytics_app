const jwt = require('jsonwebtoken');
const { JWT_SECRET, getJwtSecret } = require('../utils/generateToken');
const { errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');
const firebaseAuthService = require('../services/firebaseAuthService');

const protect = async (req, res, next) => {
  if (!req.headers.authorization || !req.headers.authorization.startsWith('Bearer ')) {
    return errorResponse(res, 401, 'Not authorized, no authentication token provided');
  }

  const token = req.headers.authorization.split(' ')[1];
  if (!token || !token.trim()) {
    return errorResponse(res, 401, 'Not authorized, no authentication token provided');
  }

  // 1. Verify Oralytics session JWT (issued strictly after verified Firebase ID token verification)
  try {
    const secret = typeof getJwtSecret === 'function' ? getJwtSecret() : JWT_SECRET;
    const decoded = jwt.verify(token.trim(), secret);
    if (decoded && decoded.id) {
      let verifiedUser = null;
      if (isDbConnected()) {
        try {
          verifiedUser = await User.findById(decoded.id).select('_id firebaseUid email isEmailVerified');
        } catch (_) {}
      }
      if (!verifiedUser) {
        verifiedUser = dbStore.getUserById(decoded.id);
      }

      if (!verifiedUser) {
        return errorResponse(res, 401, 'Not authorized, user account no longer exists');
      }

      if (verifiedUser.isEmailVerified !== true) {
        return errorResponse(
          res,
          403,
          'Email verification required to access protected Oralytics data.',
          { code: 'EMAIL_NOT_VERIFIED', emailVerified: false, verificationRequired: true }
        );
      }

      req.user = {
        id: verifiedUser._id ? verifiedUser._id.toString() : verifiedUser.id,
        firebaseUid: verifiedUser.firebaseUid || undefined,
        email: verifiedUser.email || undefined,
      };
      return next();
    }
  } catch (_) {
    // Fall through to Firebase ID token verification
  }

  // 2. Verify Firebase ID token directly via Firebase Admin SDK
  const fbResult = await firebaseAuthService.verifyIdToken(token.trim());
  if (fbResult.valid && fbResult.uid) {
    if (fbResult.signInProvider && fbResult.signInProvider !== 'password') {
      return errorResponse(
        res,
        403,
        'Only registered email address and password authentication is supported.'
      );
    }

    // CRITICAL SECURITY GUARD: never link or authorize an unverified Firebase email account.
    if (fbResult.emailVerified !== true) {
      return errorResponse(
        res,
        403,
        'Email verification required to access protected Oralytics data.',
        { code: 'EMAIL_NOT_VERIFIED', emailVerified: false, verificationRequired: true }
      );
    }

    let resolvedUser = null;

    if (isDbConnected()) {
      try {
        resolvedUser = await User.findOne({ firebaseUid: fbResult.uid }).select(
          '_id firebaseUid email isEmailVerified'
        );
        if (!resolvedUser && fbResult.email) {
          const emailMatch = await User.findOne({ email: fbResult.email }).select(
            '_id firebaseUid email isEmailVerified'
          );
          if (emailMatch) {
            if (emailMatch.firebaseUid && emailMatch.firebaseUid !== fbResult.uid) {
              return errorResponse(
                res,
                403,
                'This email address is linked to another Firebase identity.'
              );
            }
            emailMatch.firebaseUid = fbResult.uid;
            emailMatch.isEmailVerified = true;
            await emailMatch.save();
            resolvedUser = emailMatch;
          }
        }
      } catch (_) {}
    }

    if (!resolvedUser) {
      let localUser = dbStore.findUserByFirebaseUid(fbResult.uid);
      if (!localUser && fbResult.email) {
        const localEmailMatch = dbStore.findUserByEmailOrPhone(fbResult.email, '');
        if (localEmailMatch) {
          if (localEmailMatch.firebaseUid && localEmailMatch.firebaseUid !== fbResult.uid) {
            return errorResponse(
              res,
              403,
              'This email address is linked to another Firebase identity.'
            );
          }
          localEmailMatch.firebaseUid = fbResult.uid;
          localEmailMatch.isEmailVerified = true;
          dbStore.saveUser(localEmailMatch);
          localUser = localEmailMatch;
        }
      }
      resolvedUser = localUser;
    }

    if (!resolvedUser) {
      return errorResponse(res, 401, 'Not authorized, user profile not found for this Firebase account');
    }

    if (resolvedUser.isEmailVerified !== true) {
      return errorResponse(
        res,
        403,
        'Email verification required to access protected Oralytics data.',
        { code: 'EMAIL_NOT_VERIFIED', emailVerified: false, verificationRequired: true }
      );
    }

    req.user = {
      id: resolvedUser._id ? resolvedUser._id.toString() : resolvedUser.id,
      firebaseUid: fbResult.uid,
      email: fbResult.email || null,
    };
    return next();
  }

  if (fbResult.statusCode === 403) {
    return errorResponse(res, 403, 'Not authorized, Firebase account has been disabled');
  }

  return errorResponse(res, 401, 'Not authorized, invalid or expired token');
};

const admin = async (req, res, next) => {
  if (req.user && req.user.id) {
    try {
      const user = await User.findById(req.user.id);
      if (user && user.role === 'admin') {
        return next();
      }
    } catch (_) {}
  }
  return errorResponse(res, 403, 'Access denied. Administrator privileges required.');
};

module.exports = { protect, admin };
