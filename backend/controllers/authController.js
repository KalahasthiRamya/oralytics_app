const crypto = require('crypto');
const { generateAccessToken, generateRefreshToken } = require('../utils/generateToken');
const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const dbStore = require('../data/dbStore');
const { isDbConnected } = require('../config/db');
const bcrypt = require('bcryptjs');
const emailService = require('../services/emailService');
const firebaseAuthService = require('../services/firebaseAuthService');

/**
 * Generate a secure 6-digit numeric verification/reset code
 */
const generate6DigitCode = () => {
  return Math.floor(100000 + Math.random() * 900000).toString();
};

const signup = async (req, res) => {
  try {
    const { name, email, phone, password, confirmPassword, age, gender } = req.body;

    if (!name || name.trim() === '') {
      return errorResponse(res, 400, 'Full Name is required.');
    }
    if (!email || !email.includes('@')) {
      return errorResponse(res, 400, 'Please enter a valid email address.');
    }
    if (!password || password.length < 6) {
      return errorResponse(res, 400, 'Password must be at least 6 characters.');
    }
    if (confirmPassword && password !== confirmPassword) {
      return errorResponse(res, 400, 'Passwords do not match.');
    }

    const normEmail = email.trim().toLowerCase();
    const normPhone = phone ? phone.trim().replaceAll(' ', '') : '';

    // Check duplicate user in MongoDB
    if (isDbConnected()) {
      const existingMongoUser = await User.findOne({
        $or: [{ email: normEmail }, ...(normPhone ? [{ phone: normPhone }] : [])]
      });
      if (existingMongoUser) {
        return errorResponse(res, 400, 'An account with this email or phone already exists. Please sign in.');
      }
    }

    const existingLocalUser = dbStore.findUserByEmailOrPhone(normEmail, normPhone);
    if (existingLocalUser) {
      return errorResponse(res, 400, 'An account with this email already exists. Please sign in.');
    }

    const verificationCode = generate6DigitCode();
    const verificationExpires = new Date(Date.now() + 15 * 60 * 1000); // 15-minute expiry

    let createdUserId = 'user_' + Date.now() + '_' + Math.floor(Math.random() * 1000);
    let mongoUserDoc = null;

    // 1. Write to Primary MongoDB Mongoose Database FIRST
    if (isDbConnected()) {
      try {
        mongoUserDoc = await User.create({
          name: name.trim(),
          email: normEmail,
          ...(normPhone ? { phone: normPhone } : {}),
          password: password, // Mongoose pre-save hook handles bcrypt hashing
          age: age || '25',
          gender: gender || 'Other',
          isEmailVerified: false,
          isPhoneVerified: false,
          emailVerificationCode: verificationCode,
          emailVerificationExpires: verificationExpires,
        });
        createdUserId = mongoUserDoc._id.toString();
      } catch (dbErr) {
        console.warn("MongoDB User Signup warning:", dbErr.message);
      }
    }

    const salt = await bcrypt.genSalt(10);
    const hashedPassword = await bcrypt.hash(password, salt);

    const newUserPayload = {
      id: createdUserId,
      name: name.trim(),
      email: normEmail,
      phone: normPhone,
      password: hashedPassword,
      age: age || '25',
      gender: gender || 'Other',
      isEmailVerified: false,
      isPhoneVerified: false,
      emailVerificationCode: verificationCode,
      emailVerificationExpires: verificationExpires.toISOString(),
      createdAt: new Date().toISOString(),
    };

    // 2. Sync to dbStore JSON database store
    dbStore.saveUser(newUserPayload);

    // 3. Dispatch real verification email if SMTP is configured
    const emailResult = await emailService.sendVerificationEmail(normEmail, verificationCode);

    const token = generateAccessToken(createdUserId);
    const refreshToken = generateRefreshToken(createdUserId);

    return successResponse(res, 201, 'Account created successfully in database', {
      user: {
        id: createdUserId,
        name: newUserPayload.name,
        email: newUserPayload.email,
        phone: newUserPayload.phone,
        age: newUserPayload.age,
        gender: newUserPayload.gender,
        isEmailVerified: false,
        isPhoneVerified: false,
        createdAt: mongoUserDoc ? mongoUserDoc.createdAt : newUserPayload.createdAt,
      },
      storage: {
        engine: isDbConnected() ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
        isProductionCluster: isDbConnected(),
        warning: isDbConnected() ? null : 'Operating in degraded offline mode. Data is NOT synced to MongoDB Atlas cluster.',
      },
      emailSent: emailResult.success,
      emailMessage: emailResult.success
        ? 'Verification code sent to your email.'
        : 'Account created, but verification email could not be sent. SMTP server configuration required in environment.',
      token,
      refreshToken,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Database registration failed: ' + err.message);
  }
};

const login = async (req, res) => {
  try {
    const { identifier, password } = req.body;

    if (!identifier || !password) {
      return errorResponse(res, 400, 'Email and password are required.');
    }

    const normInput = identifier.trim().replaceAll(' ', '').toLowerCase();
    let user = null;
    let userId = null;

    // 1. Try Primary MongoDB Database FIRST
    if (isDbConnected()) {
      try {
        const mongoUser = await User.findOne({
          $or: [{ email: normInput }, { phone: normInput }]
        });
        if (mongoUser) {
          const isMatch = await mongoUser.matchPassword(password);
          if (!isMatch) {
            return errorResponse(res, 401, 'Invalid credentials. Incorrect password.');
          }
          user = {
            id: mongoUser._id.toString(),
            name: mongoUser.name,
            email: mongoUser.email,
            phone: mongoUser.phone,
            age: mongoUser.age,
            gender: mongoUser.gender,
            isEmailVerified: mongoUser.isEmailVerified || false,
            isPhoneVerified: mongoUser.isPhoneVerified || false,
            createdAt: mongoUser.createdAt,
          };
          userId = mongoUser._id.toString();
        }
      } catch (_) {}
    }

    // 2. Fallback to dbStore JSON store if MongoDB not matched or offline
    if (!user) {
      const localUser = dbStore.findUserByEmailOrPhone(normInput, normInput);
      if (localUser) {
        let isMatch = false;
        if (localUser.password && (localUser.password.startsWith('$2a$') || localUser.password.startsWith('$2b$'))) {
          isMatch = await bcrypt.compare(password, localUser.password);
        } else {
          isMatch = (localUser.password === password);
        }
        if (!isMatch) {
          return errorResponse(res, 401, 'Invalid credentials. Incorrect password.');
        }
        user = {
          id: localUser.id,
          name: localUser.name,
          email: localUser.email,
          phone: localUser.phone,
          age: localUser.age,
          gender: localUser.gender,
          isEmailVerified: localUser.isEmailVerified || false,
          isPhoneVerified: localUser.isPhoneVerified || false,
          createdAt: localUser.createdAt,
        };
        userId = localUser.id;
      }
    }

    if (!user) {
      return errorResponse(res, 404, 'Account not found. Please sign up first.');
    }

    const token = generateAccessToken(userId);
    const refreshToken = generateRefreshToken(userId);

    return successResponse(res, 200, 'Login successful', {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        age: user.age,
        gender: user.gender,
        isEmailVerified: user.isEmailVerified,
        isPhoneVerified: user.isPhoneVerified,
        createdAt: user.createdAt,
      },
      storage: {
        engine: isDbConnected() ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
        isProductionCluster: isDbConnected(),
        warning: isDbConnected() ? null : 'Operating in degraded offline mode. Data is NOT synced to MongoDB Atlas cluster.',
      },
      token,
      refreshToken,
    });
  } catch (err) {
    return errorResponse(res, 500, err.message);
  }
};

const sendVerificationEmail = async (req, res) => {
  try {
    const email = req.body.email || (req.user ? req.user.email : null);
    if (!email || !email.includes('@')) {
      return errorResponse(res, 400, 'Valid email address is required.');
    }

    const normEmail = email.trim().toLowerCase();
    let user = null;

    if (isDbConnected()) {
      user = await User.findOne({ email: normEmail });
    }
    if (!user) {
      user = dbStore.findUserByEmailOrPhone(normEmail, '');
    }

    if (!user) {
      return errorResponse(res, 404, 'User account not found with this email.');
    }

    const verificationCode = generate6DigitCode();
    const verificationExpires = new Date(Date.now() + 15 * 60 * 1000);

    if (isDbConnected() && user.save) {
      user.emailVerificationCode = verificationCode;
      user.emailVerificationExpires = verificationExpires;
      await user.save();
    } else {
      user.emailVerificationCode = verificationCode;
      user.emailVerificationExpires = verificationExpires.toISOString();
      dbStore.saveUser(user);
    }

    const emailResult = await emailService.sendVerificationEmail(normEmail, verificationCode);

    if (emailResult.success) {
      return successResponse(res, 200, 'Verification code sent successfully to email.', {
        email: normEmail,
        emailSent: true,
      });
    } else {
      return successResponse(res, 200, 'Verification code generated on server, but email could not be sent because SMTP credentials (SMTP_HOST, SMTP_USER, SMTP_PASS) are missing in environment configuration.', {
        email: normEmail,
        emailSent: false,
        reason: emailResult.reason || 'SMTP_NOT_CONFIGURED',
      });
    }
  } catch (err) {
    return errorResponse(res, 500, 'Failed to process email verification code: ' + err.message);
  }
};

const verifyEmailCode = async (req, res) => {
  try {
    const { email, code } = req.body;
    if (!email || !code) {
      return errorResponse(res, 400, 'Email address and verification code are required.');
    }

    const normEmail = email.trim().toLowerCase();
    const normCode = code.toString().trim();

    let user = null;
    if (isDbConnected()) {
      user = await User.findOne({ email: normEmail });
    }
    if (!user) {
      user = dbStore.findUserByEmailOrPhone(normEmail, '');
    }

    if (!user) {
      return errorResponse(res, 404, 'Account not found for this email address.');
    }

    if (user.isEmailVerified) {
      return successResponse(res, 200, 'Email is already verified.', { isEmailVerified: true });
    }

    const storedCode = user.emailVerificationCode;
    const storedExpires = user.emailVerificationExpires ? new Date(user.emailVerificationExpires) : null;

    if (!storedCode || storedCode !== normCode) {
      return errorResponse(res, 400, 'Invalid verification code.');
    }

    if (storedExpires && storedExpires.getTime() < Date.now()) {
      return errorResponse(res, 400, 'Verification code has expired. Please request a new code.');
    }

    // Success! Update MongoDB & dbStore
    if (isDbConnected() && user.save) {
      user.isEmailVerified = true;
      user.emailVerificationCode = null;
      user.emailVerificationExpires = null;
      await user.save();
    } else {
      user.isEmailVerified = true;
      user.emailVerificationCode = null;
      user.emailVerificationExpires = null;
      dbStore.saveUser(user);
    }

    return successResponse(res, 200, 'Email verification successful! Your account is verified.', {
      isEmailVerified: true,
      email: normEmail,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Email verification failed: ' + err.message);
  }
};

const googleAuth = async (req, res) => {
  const { idToken, email, name } = req.body;

  if (!idToken) {
    return errorResponse(
      res,
      400,
      'Cryptographically verified Google OAuth idToken is required. Unverified direct email assertions are rejected for security.'
    );
  }

  const tokenResult = await verifyFirebaseIdToken(idToken);
  if (!tokenResult.valid) {
    return errorResponse(res, 401, `Google token verification failed: ${tokenResult.reason}`);
  }

  const verifiedEmail = (tokenResult.payload?.email || '').trim().toLowerCase();
  const verifiedName = tokenResult.payload?.name || name || 'Google User';

  if (!verifiedEmail) {
    return errorResponse(res, 400, 'Verified email could not be extracted from Google ID token.');
  }

  let user = null;
  if (isDbConnected()) {
    try {
      user = await User.findOne({ email: verifiedEmail });
      if (!user) {
        const cryptoRandomPass = require('crypto').randomBytes(24).toString('hex');
        user = await User.create({
          name: verifiedName,
          email: verifiedEmail,
          phone: '',
          password: cryptoRandomPass,
          age: '28',
          gender: 'Non-binary',
          isEmailVerified: true,
        });
      }
    } catch (_) {}
  }

  if (!user) {
    user = dbStore.findUserByEmailOrPhone(verifiedEmail, '');
    if (!user) {
      const cryptoRandomPass = require('crypto').randomBytes(24).toString('hex');
      const salt = await bcrypt.genSalt(10);
      const hashedPassword = await bcrypt.hash(cryptoRandomPass, salt);
      user = {
        id: 'user_google_' + Date.now(),
        name: verifiedName,
        email: verifiedEmail,
        phone: '',
        password: hashedPassword,
        age: '28',
        gender: 'Non-binary',
        isEmailVerified: true,
        createdAt: new Date().toISOString(),
      };
      dbStore.saveUser(user);
    }
  }

  const userId = user._id ? user._id.toString() : user.id;
  const token = generateAccessToken(userId);
  const refreshToken = generateRefreshToken(userId);

  return successResponse(res, 200, 'Google Authentication verified successfully', {
    user: {
      id: userId,
      name: user.name,
      email: user.email,
      phone: user.phone || '',
      age: user.age || '28',
      gender: user.gender || 'Other',
      isEmailVerified: true,
    },
    token,
    refreshToken,
  });
};

const microsoftAuth = async (req, res) => {
  try {
    const { idToken } = req.body || {};

    // 1. Missing ID tokens or direct email/name assertions rejected with HTTP 400
    if (!idToken || typeof idToken !== 'string' || !idToken.trim()) {
      return errorResponse(
        res,
        400,
        'Microsoft OAuth requires an active Microsoft Entra / Azure AD client configuration and cryptographic ID token verification. Direct email assertions are rejected.'
      );
    }

    const trimmedToken = idToken.trim();

    // 2. Reject malformed tokens safely without throwing an unhandled exception
    // Check basic JWT string format (three dot-separated segments) without parsing or trusting claims
    const tokenParts = trimmedToken.split('.');
    if (tokenParts.length !== 3 || tokenParts.some(part => part.length === 0)) {
      return errorResponse(
        res,
        400,
        'Malformed Microsoft ID token. Token must be a valid tripartite JWT.'
      );
    }

    // 3. Clear unavailable response when Microsoft integration is unconfigured (HTTP 503)
    const configuredClientId = (process.env.MICROSOFT_CLIENT_ID || '').trim();
    const isConfigured = configuredClientId && configuredClientId !== 'your_azure_ad_application_client_id';

    if (!isConfigured) {
      return errorResponse(
        res,
        503,
        'Microsoft sign-in is currently unavailable: Microsoft Entra application integration is not configured on this server. Please sign in using verified Email & Password or SMS Phone OTP.'
      );
    }

    // 4. In this placeholder phase, even if configured, cryptographic validation is pending
    return errorResponse(
      res,
      501,
      'Microsoft OAuth token validation is pending Entra tenant configuration. Please sign in using verified Email & Password or SMS Phone OTP.'
    );
  } catch (err) {
    return errorResponse(
      res,
      500,
      'An unexpected error occurred during Microsoft authentication: ' + err.message
    );
  }
};

/**
 * Cryptographically verify Firebase ID token using Firebase Admin SDK or Google OAuth2 tokeninfo service
 */
const verifyFirebaseIdToken = async (idToken, expectedPhone) => {
  return firebaseAuthService.verifyIdToken(idToken, expectedPhone);
};

/**
 * Validates a staging-only fixed 6-digit mock OTP strictly from environment configuration.
 * Production and non-staging environments are unconditionally rejected.
 */
const verifyStagingMockOtp = (submittedOtp) => {
  const nodeEnv = process.env.NODE_ENV;
  const appEnv = process.env.APP_ENV;

  if (nodeEnv === 'production' || appEnv === 'production') {
    return {
      allowed: false,
      statusCode: 403,
      message: 'Production phone login requires a cryptographically verified Firebase idToken. Mock OTP verification is disabled in production.',
    };
  }

  if (nodeEnv !== 'staging' || process.env.ALLOW_MOCK_OTP !== 'true') {
    return {
      allowed: false,
      statusCode: 403,
      message: 'Phone login requires a cryptographically verified Firebase idToken. Mock OTP is only allowed when NODE_ENV=staging and ALLOW_MOCK_OTP=true.',
    };
  }

  const configuredOtp = typeof process.env.STAGING_MOCK_OTP === 'string'
    ? process.env.STAGING_MOCK_OTP.trim()
    : '';
  if (!/^\d{6}$/.test(configuredOtp)) {
    return {
      allowed: false,
      statusCode: 403,
      message: 'Staging mock OTP is not configured as a valid 6-digit code.',
    };
  }

  if (submittedOtp === undefined || submittedOtp === null || String(submittedOtp).trim() === '') {
    return {
      allowed: false,
      statusCode: 400,
      message: 'OTP code is required when no Firebase idToken is provided.',
    };
  }

  if (typeof submittedOtp !== 'string' && typeof submittedOtp !== 'number') {
    return {
      allowed: false,
      statusCode: 400,
      message: 'Malformed OTP code. Expected a 6-digit numeric code.',
    };
  }

  const normSubmitted = String(submittedOtp).trim();
  if (!/^\d{6}$/.test(normSubmitted)) {
    return {
      allowed: false,
      statusCode: 400,
      message: 'Malformed OTP code. Expected a 6-digit numeric code.',
    };
  }

  const isMatch = crypto.timingSafeEqual(
    Buffer.from(normSubmitted, 'utf8'),
    Buffer.from(configuredOtp, 'utf8')
  );
  if (!isMatch) {
    return {
      allowed: false,
      statusCode: 401,
      message: 'Invalid OTP code.',
    };
  }

  return { allowed: true };
};

const phoneOtpLogin = async (req, res) => {
  const { phone, otp, idToken } = req.body;

  const normPhone = phone ? phone.trim().replaceAll(' ', '') : '';
  if (!normPhone) {
    return errorResponse(res, 400, 'Valid phone number is required.');
  }

  let isVerified = false;
  let verificationMethod = 'UNKNOWN';

  // 1. Primary: Cryptographic Firebase ID Token verification (never falls back to mock OTP if supplied)
  if (idToken !== undefined && idToken !== null) {
    const tokenResult = await verifyFirebaseIdToken(idToken, normPhone);
    if (tokenResult.valid) {
      isVerified = true;
      verificationMethod = 'FIREBASE_ID_TOKEN';
    } else {
      return errorResponse(res, 401, `Firebase token verification failed: ${tokenResult.reason}`);
    }
  }

  // 2. Fallback: Restricted strictly to staging with ALLOW_MOCK_OTP=true and matching 6-digit STAGING_MOCK_OTP
  if (!isVerified) {
    const mockResult = verifyStagingMockOtp(otp);
    if (!mockResult.allowed) {
      return errorResponse(res, mockResult.statusCode, mockResult.message);
    }
    isVerified = true;
    verificationMethod = 'STAGING_MOCK_OTP';
  }

  // Strict persistence guard under REQUIRE_MONGODB=true
  if (process.env.REQUIRE_MONGODB === 'true' && !isDbConnected()) {
    return errorResponse(
      res,
      503,
      'Database Unavailable: MongoDB Atlas connection required under REQUIRE_MONGODB=true. Writes halted to prevent ephemeral data loss.'
    );
  }

  let user = null;

  if (isDbConnected()) {
    try {
      user = await User.findOne({ phone: normPhone });
      if (!user) {
        user = await User.create({
          name: 'Phone User',
          email: `${normPhone.replaceAll('+', '')}@oralytics.app`,
          phone: normPhone,
          password: 'phone_otp_secure_password',
          age: '28',
          gender: 'Other',
          isPhoneVerified: true,
        });
      } else {
        user.isPhoneVerified = true;
        await user.save();
      }
    } catch (_) {}
  }

  if (!user) {
    user = dbStore.findUserByEmailOrPhone('', normPhone);
    if (!user) {
      const salt = await bcrypt.genSalt(10);
      const hashedPassword = await bcrypt.hash('otp_password', salt);
      user = {
        id: 'user_phone_' + Date.now(),
        name: 'Phone User',
        email: `${normPhone.replaceAll('+', '')}@oralytics.app`,
        phone: normPhone,
        password: hashedPassword,
        age: '28',
        gender: 'Other',
        isPhoneVerified: true,
        createdAt: new Date().toISOString(),
      };
      dbStore.saveUser(user);
    } else {
      user.isPhoneVerified = true;
      dbStore.saveUser(user);
    }
  }

  const userId = user._id ? user._id.toString() : user.id;
  const token = generateAccessToken(userId);
  const refreshToken = generateRefreshToken(userId);

  return successResponse(res, 200, 'Phone authentication successful', {
    user: {
      id: userId,
      name: user.name,
      email: user.email,
      phone: user.phone || normPhone,
      age: user.age || '28',
      gender: user.gender || 'Other',
      isPhoneVerified: true,
    },
    verificationMethod,
    storage: {
      engine: isDbConnected() ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
      isProductionCluster: isDbConnected(),
    },
    token,
    refreshToken,
  });
};

const forgotPassword = async (req, res) => {
  try {
    const { email } = req.body;
    if (!email || !email.includes('@')) {
      return errorResponse(res, 400, 'Valid email address is required.');
    }

    const normEmail = email.trim().toLowerCase();
    let user = null;

    if (isDbConnected()) {
      user = await User.findOne({ email: normEmail });
    }
    if (!user) {
      user = dbStore.findUserByEmailOrPhone(normEmail, '');
    }

    if (!user) {
      return errorResponse(res, 404, 'Account with this email address does not exist.');
    }

    const resetCode = generate6DigitCode();
    const resetExpires = new Date(Date.now() + 15 * 60 * 1000);

    if (isDbConnected() && user.save) {
      user.resetPasswordCode = resetCode;
      user.resetPasswordExpires = resetExpires;
      await user.save();
    } else {
      user.resetPasswordCode = resetCode;
      user.resetPasswordExpires = resetExpires.toISOString();
      dbStore.saveUser(user);
    }

    const emailResult = await emailService.sendPasswordResetEmail(normEmail, resetCode);

    if (emailResult.success) {
      return successResponse(res, 200, `Password reset code sent to ${normEmail}.`, {
        emailSent: true,
      });
    } else {
      return successResponse(res, 200, `Password reset code generated on server, but email could not be sent because SMTP credentials (SMTP_HOST, SMTP_USER, SMTP_PASS) are missing in environment configuration.`, {
        emailSent: false,
        reason: emailResult.reason || 'SMTP_NOT_CONFIGURED',
      });
    }
  } catch (err) {
    return errorResponse(res, 500, 'Failed to process password reset: ' + err.message);
  }
};

const verifyResetPasswordCode = async (req, res) => {
  try {
    const { email, code } = req.body;
    if (!email || !code) {
      return errorResponse(res, 400, 'Email address and 6-digit reset code are required.');
    }

    const normEmail = email.trim().toLowerCase();
    const normCode = code.toString().trim();

    let user = null;
    if (isDbConnected()) {
      user = await User.findOne({ email: normEmail });
    }
    if (!user) {
      user = dbStore.findUserByEmailOrPhone(normEmail, '');
    }

    if (!user) {
      return errorResponse(res, 404, 'Account not found.');
    }

    const storedCode = user.resetPasswordCode;
    const storedExpires = user.resetPasswordExpires ? new Date(user.resetPasswordExpires) : null;

    if (!storedCode || storedCode !== normCode) {
      return errorResponse(res, 400, 'Invalid reset code.');
    }

    if (storedExpires && storedExpires.getTime() < Date.now()) {
      return errorResponse(res, 400, 'Reset code has expired. Please request a new code.');
    }

    return successResponse(res, 200, 'Reset code verified successfully. You can now enter your new password.', {
      valid: true,
      email: normEmail,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Reset code verification failed: ' + err.message);
  }
};

const resetPassword = async (req, res) => {
  try {
    const { email, code, newPassword } = req.body;
    if (!email || !newPassword) {
      return errorResponse(res, 400, 'Email and new password are required.');
    }
    if (newPassword.length < 6) {
      return errorResponse(res, 400, 'Password must be at least 6 characters.');
    }

    const normEmail = email.trim().toLowerCase();
    let user = null;

    if (isDbConnected()) {
      user = await User.findOne({ email: normEmail });
    }
    if (!user) {
      user = dbStore.findUserByEmailOrPhone(normEmail, '');
    }

    if (!user) {
      return errorResponse(res, 404, 'Account not found.');
    }

    if (code) {
      const storedCode = user.resetPasswordCode;
      const storedExpires = user.resetPasswordExpires ? new Date(user.resetPasswordExpires) : null;
      if (!storedCode || storedCode !== code.toString().trim()) {
        return errorResponse(res, 400, 'Invalid reset code.');
      }
      if (storedExpires && storedExpires.getTime() < Date.now()) {
        return errorResponse(res, 400, 'Reset code has expired. Please request a new code.');
      }
    }

    if (isDbConnected() && user.save) {
      user.password = newPassword; // Pre-save hook hashes password
      user.resetPasswordCode = null;
      user.resetPasswordExpires = null;
      await user.save();
    } else {
      const salt = await bcrypt.genSalt(10);
      user.password = await bcrypt.hash(newPassword, salt);
      user.resetPasswordCode = null;
      user.resetPasswordExpires = null;
      dbStore.saveUser(user);
    }

    return successResponse(res, 200, 'Password has been reset successfully. Please log in with your new password.');
  } catch (err) {
    return errorResponse(res, 500, 'Failed to reset password: ' + err.message);
  }
};

const changePassword = async (req, res) => {
  try {
    const userId = req.user ? req.user.id : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request.');
    }

    const { currentPassword, newPassword, confirmPassword } = req.body;

    if (!currentPassword) {
      return errorResponse(res, 400, 'Current password is required.');
    }
    if (!newPassword || newPassword.length < 6) {
      return errorResponse(res, 400, 'New password must be at least 6 characters.');
    }
    if (confirmPassword && newPassword !== confirmPassword) {
      return errorResponse(res, 400, 'New password and confirmation password do not match.');
    }
    if (currentPassword === newPassword) {
      return errorResponse(res, 400, 'New password must be different from current password.');
    }

    let mongoUser = null;
    if (isDbConnected()) {
      try {
        mongoUser = await User.findById(userId);
      } catch (_) {}
    }

    let localUser = dbStore.getUserById(userId);

    if (!mongoUser && !localUser) {
      return errorResponse(res, 404, 'User account not found.');
    }

    let passwordMatches = false;
    if (mongoUser) {
      passwordMatches = await mongoUser.matchPassword(currentPassword);
    } else if (localUser) {
      passwordMatches = await bcrypt.compare(currentPassword, localUser.password);
    }

    if (!passwordMatches) {
      return errorResponse(res, 400, 'Current password is incorrect.');
    }

    if (mongoUser) {
      mongoUser.password = newPassword;
      await mongoUser.save();
    }

    if (localUser) {
      const salt = await bcrypt.genSalt(10);
      localUser.password = await bcrypt.hash(newPassword, salt);
      delete localUser.rawPassword;
      localUser.updatedAt = new Date().toISOString();
      dbStore.saveUser(localUser);
    }

    return successResponse(res, 200, 'Password updated successfully in database.');
  } catch (err) {
    return errorResponse(res, 500, 'Failed to update password: ' + err.message);
  }
};

const logout = async (req, res) => {
  return successResponse(res, 200, 'Logged out successfully.');
};

module.exports = {
  signup,
  login,
  sendVerificationEmail,
  verifyEmailCode,
  googleAuth,
  microsoftAuth,
  phoneOtpLogin,
  forgotPassword,
  verifyResetPasswordCode,
  resetPassword,
  changePassword,
  logout,
};
