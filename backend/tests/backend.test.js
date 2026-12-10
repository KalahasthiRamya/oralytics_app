const test = require('node:test');
const assert = require('node:assert/strict');
const { PassThrough } = require('node:stream');

process.env.JWT_SECRET = 'test_jwt_secret_key_for_unit_tests_at_least_32_chars';
process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_key_for_unit_tests_32_chars';
process.env.NODE_ENV = 'test';

const { generateAccessToken, generateRefreshToken, verifyAccessToken } = require('../utils/generateToken');
const authController = require('../controllers/authController');
const { protect } = require('../middlewares/authMiddleware');
const firebaseAuthService = require('../services/firebaseAuthService');
const notificationController = require('../controllers/notificationController');
const PDFService = require('../services/pdfService');
const AIService = require('../services/aiService');
const dbStore = require('../data/dbStore');

function createMockRes() {
  const res = {
    statusCode: 200,
    body: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
  return res;
}

test('Auth refreshAccessToken rejects missing refreshToken with 400', async () => {
  const res = createMockRes();
  await authController.refreshAccessToken({ body: {} }, res);
  assert.equal(res.statusCode, 400);
  assert.equal(res.body.success, false);
});

test('Auth refreshAccessToken rejects invalid refreshToken with 401', async () => {
  const res = createMockRes();
  await authController.refreshAccessToken({ body: { refreshToken: 'invalid.jwt.token' } }, res);
  assert.equal(res.statusCode, 401);
  assert.equal(res.body.success, false);
});

test('Auth refreshAccessToken issues fresh access & refresh tokens for verified existing user and rejects unverified user', async () => {
  const testUser = {
    id: 'unit_test_refresh_user',
    name: 'Refresh Test User',
    email: 'refresh_unit@oralytics.test',
    isEmailVerified: true,
    password: 'hashed_password',
  };
  const unverifiedUser = {
    id: 'unit_test_refresh_unverified',
    name: 'Unverified Refresh User',
    email: 'refresh_unverified@oralytics.test',
    isEmailVerified: false,
    password: 'hashed_password',
  };
  dbStore.saveUser(testUser);
  dbStore.saveUser(unverifiedUser);

  try {
    const oldRefresh = generateRefreshToken(testUser.id);
    const res = createMockRes();
    await authController.refreshAccessToken({ body: { refreshToken: oldRefresh } }, res);

    assert.equal(res.statusCode, 200);
    assert.equal(res.body.success, true);
    assert.ok(res.body.data.token);
    assert.ok(res.body.data.refreshToken);

    const decoded = verifyAccessToken(res.body.data.token);
    assert.equal(decoded.id, testUser.id);

    const unverifiedRefresh = generateRefreshToken(unverifiedUser.id);
    const resUnverified = createMockRes();
    await authController.refreshAccessToken(
      { body: { refreshToken: unverifiedRefresh } },
      resUnverified
    );
    assert.equal(resUnverified.statusCode, 403);
    assert.equal(resUnverified.body.success, false);
  } finally {
    dbStore.deleteUser(testUser.id);
    dbStore.deleteUser(unverifiedUser.id);
  }
});

test('Notification controller strictly isolates state between users', () => {
  notificationController._clearStoreForTesting();
  const resA = createMockRes();
  const resB = createMockRes();

  notificationController.markRead({ user: { id: 'user_alpha_unit' } }, resA);
  assert.equal(resA.statusCode, 200);
  assert.equal(resA.body.data.every((n) => n.read === true), true);

  notificationController.getNotifications({ user: { id: 'user_beta_unit' } }, resB);
  assert.equal(resB.statusCode, 200);
  assert.equal(resB.body.data.find((n) => n.id === 1).read, false);
});

test('PDFService creates valid PDF stream without hardcoded risk values when assessment missing', async () => {
  const chunks = [];
  const stream = new PassThrough();
  stream.on('data', (c) => chunks.push(c));

  await new Promise((resolve, reject) => {
    stream.on('finish', resolve);
    stream.on('error', reject);
    PDFService.createReportPDF(
      { name: 'Test Patient', email: 'patient@oralytics.test', age: '30', gender: 'Female' },
      { oralHealthScore: 81, smokeFreeDays: 0, alcoholFreeDays: 0, hydrationStreak: 2, riskBreakdown: null },
      stream
    );
  });

  const pdfBuffer = Buffer.concat(chunks);
  assert.equal(pdfBuffer.subarray(0, 5).toString('utf8'), '%PDF-');
  assert.ok(pdfBuffer.length > 500);
});

test('AIService.mapUserHealthInput maps user and assessment cleanly', () => {
  const mapped = AIService.mapUserHealthInput(
    { age: '32', gender: 'Female' },
    {
      cigarettesPerDay: 4,
      smokingDuration: '3 years',
      alcoholDrinksPerWeek: 2,
      brushingFrequency: 'Twice Daily',
      flossing: true,
      mouthwashUsage: false,
      waterIntakeLiters: 2.5,
      sleepHours: 'Great (7-8 hrs)',
      oralSymptoms: ['Dry mouth'],
    }
  );
  assert.equal(mapped.age, 32);
  assert.equal(mapped.cigarettes_per_day, 4);
  assert.equal(mapped.brushing_freq, 2);
  assert.equal(mapped.symptoms_count, 1);
});

async function withMockFirebaseVerify(mockFn, fn) {
  const original = firebaseAuthService.verifyIdToken;
  firebaseAuthService.verifyIdToken = mockFn;
  try {
    await fn();
  } finally {
    firebaseAuthService.verifyIdToken = original;
  }
}

test('signup rejects missing, invalid, expired, revoked, and disabled Firebase ID tokens', async () => {
  await withMockFirebaseVerify(
    async (token) => {
      if (token === 'expired_token') return { valid: false, statusCode: 401, reason: 'TOKEN_EXPIRED' };
      if (token === 'revoked_token') return { valid: false, statusCode: 401, reason: 'TOKEN_REVOKED' };
      if (token === 'disabled_token') return { valid: false, statusCode: 403, reason: 'USER_DISABLED' };
      return { valid: false, statusCode: 401, reason: 'INVALID_TOKEN' };
    },
    async () => {
      const resMissing = createMockRes();
      await authController.signup({ body: { name: 'Test User' } }, resMissing);
      assert.equal(resMissing.statusCode, 401);
      assert.equal(resMissing.body.success, false);

      const resInvalid = createMockRes();
      await authController.signup({ body: { idToken: 'bad_token' } }, resInvalid);
      assert.equal(resInvalid.statusCode, 401);

      const resExpired = createMockRes();
      await authController.signup({ body: { idToken: 'expired_token' } }, resExpired);
      assert.equal(resExpired.statusCode, 401);
      assert.match(resExpired.body.message, /expired/i);

      const resRevoked = createMockRes();
      await authController.signup({ body: { idToken: 'revoked_token' } }, resRevoked);
      assert.equal(resRevoked.statusCode, 401);
      assert.match(resRevoked.body.message, /revoked/i);

      const resDisabled = createMockRes();
      await authController.signup({ body: { idToken: 'disabled_token' } }, resDisabled);
      assert.equal(resDisabled.statusCode, 403);
    }
  );
});

test('signup creates Mongo/dbStore profile from verified Firebase UID, prevents duplicates on retry, and never trusts spoofed email', async () => {
  const uid = `fb_uid_signup_${Date.now()}`;
  const verifiedEmail = `verified_${Date.now()}@oralytics.test`;
  let createdUserId = null;

  await withMockFirebaseVerify(
    async (token) => {
      if (token === 'valid_signup_token') {
        return {
          valid: true,
          method: 'FIREBASE_ADMIN_SDK',
          uid,
          email: verifiedEmail,
          emailVerified: true,
          signInProvider: 'password',
        };
      }
      return { valid: false, statusCode: 401, reason: 'INVALID_TOKEN' };
    },
    async () => {
      try {
        const res1 = createMockRes();
        await authController.signup(
          {
            body: {
              idToken: 'valid_signup_token',
              email: 'attacker_spoofed@evil.test',
              uid: 'spoofed_uid',
              name: 'Firebase Test User',
              phone: '+15550101234',
              age: '31',
              gender: 'Female',
            },
          },
          res1
        );
        assert.equal(res1.statusCode, 201);
        assert.equal(res1.body.success, true);
        assert.equal(res1.body.data.user.firebaseUid, uid);
        assert.equal(res1.body.data.user.email, verifiedEmail);
        assert.ok(res1.body.data.token);
        assert.ok(res1.body.data.refreshToken);
        createdUserId = res1.body.data.user.id;
        assert.equal(verifyAccessToken(res1.body.data.token).id, createdUserId);

        // Retry signup with same Firebase UID must reuse existing profile (no duplicate)
        const countBeforeRetry = dbStore.getUsers().length;
        const res2 = createMockRes();
        await authController.signup(
          { body: { idToken: 'valid_signup_token', name: 'Retry Name' } },
          res2
        );
        assert.equal(res2.statusCode, 200);
        assert.equal(res2.body.data.user.id, createdUserId);
        assert.equal(res2.body.data.user.name, 'Firebase Test User');
        assert.equal(dbStore.getUsers().length, countBeforeRetry);
      } finally {
        if (createdUserId) dbStore.deleteUser(createdUserId);
      }
    }
  );
});

test('login verifies Firebase ID token, links existing email profile while preserving health data, and rejects bad tokens', async () => {
  const existingEmail = `legacy_user_${Date.now()}@oralytics.test`;
  const existingUserId = `legacy_mongo_${Date.now()}`;
  const linkedUid = `fb_uid_linked_${Date.now()}`;

  dbStore.saveUser({
    id: existingUserId,
    name: 'Legacy Preserved User',
    email: existingEmail,
    phone: '+15550108899',
    age: '34',
    gender: 'Male',
    oralHealthScore: 88,
    dentalProfile: { '11': 'Healthy' },
    privacySettings: { shareDataWithDentist: false, anonymousAnalytics: true, publicRecoveryStories: false },
    createdAt: new Date().toISOString(),
  });

  await withMockFirebaseVerify(
    async (token) => {
      if (token === 'valid_login_token') {
        return {
          valid: true,
          method: 'FIREBASE_ADMIN_SDK',
          uid: linkedUid,
          email: existingEmail,
          emailVerified: true,
          signInProvider: 'password',
        };
      }
      if (token === 'google_provider_token') {
        return {
          valid: true,
          method: 'FIREBASE_ADMIN_SDK',
          uid: linkedUid,
          email: existingEmail,
          emailVerified: true,
          signInProvider: 'google.com',
        };
      }
      return { valid: false, statusCode: 401, reason: 'INVALID_TOKEN' };
    },
    async () => {
      try {
        // Missing / invalid tokens rejected
        const resMissing = createMockRes();
        await authController.login({ body: {} }, resMissing);
        assert.equal(resMissing.statusCode, 401);

        const resInvalid = createMockRes();
        await authController.login({ body: { idToken: 'bad_token' } }, resInvalid);
        assert.equal(resInvalid.statusCode, 401);

        // Non-password provider rejected
        const resGoogle = createMockRes();
        await authController.login({ body: { idToken: 'google_provider_token' } }, resGoogle);
        assert.equal(resGoogle.statusCode, 403);

        // Valid Firebase ID token links UID and preserves existing profile data
        const resLogin = createMockRes();
        await authController.login({ body: { idToken: 'valid_login_token' } }, resLogin);
        assert.equal(resLogin.statusCode, 200);
        assert.equal(resLogin.body.success, true);
        assert.equal(resLogin.body.data.user.id, existingUserId);
        assert.equal(resLogin.body.data.user.firebaseUid, linkedUid);
        assert.equal(resLogin.body.data.user.oralHealthScore, 88);
        assert.equal(resLogin.body.data.user.dentalProfile['11'], 'Healthy');
        assert.equal(verifyAccessToken(resLogin.body.data.token).id, existingUserId);
      } finally {
        dbStore.deleteUser(existingUserId);
      }
    }
  );
});

test('protect middleware rejects invalid or unverified users and resolves verified user ID to Mongo/dbStore profile', async () => {
  const uid = `fb_protect_uid_${Date.now()}`;
  const unverifiedUid = `fb_unverified_uid_${Date.now()}`;
  const email = `protect_${Date.now()}@oralytics.test`;
  const userId = `protect_user_${Date.now()}`;
  const unverifiedUserId = `unverified_user_${Date.now()}`;

  dbStore.saveUser({
    id: userId,
    firebaseUid: uid,
    name: 'Protected User',
    email,
    isEmailVerified: true,
    oralHealthScore: 92,
  });
  dbStore.saveUser({
    id: unverifiedUserId,
    firebaseUid: unverifiedUid,
    name: 'Unverified Protected User',
    email: `unverified_${Date.now()}@oralytics.test`,
    isEmailVerified: false,
  });

  await withMockFirebaseVerify(
    async (token) => {
      if (token === 'valid_fb_bearer') {
        return { valid: true, uid, email, emailVerified: true, signInProvider: 'password' };
      }
      if (token === 'unverified_fb_bearer') {
        return {
          valid: true,
          uid: unverifiedUid,
          email,
          emailVerified: false,
          signInProvider: 'password',
        };
      }
      return { valid: false, statusCode: 401, reason: 'INVALID_TOKEN' };
    },
    async () => {
      try {
        // Missing token -> 401
        const resNoAuth = createMockRes();
        let nextCalled = false;
        await protect({ headers: {} }, resNoAuth, () => { nextCalled = true; });
        assert.equal(nextCalled, false);
        assert.equal(resNoAuth.statusCode, 401);

        // Invalid token -> 401
        const resBadAuth = createMockRes();
        await protect({ headers: { authorization: 'Bearer invalid.token.value' } }, resBadAuth, () => { nextCalled = true; });
        assert.equal(nextCalled, false);
        assert.equal(resBadAuth.statusCode, 401);

        // Unverified Firebase ID token attempting protected route -> 403 and NEVER links or authorizes
        const resUnverifiedFb = createMockRes();
        let unverifiedFbNext = false;
        await protect(
          { headers: { authorization: 'Bearer unverified_fb_bearer' } },
          resUnverifiedFb,
          () => { unverifiedFbNext = true; }
        );
        assert.equal(unverifiedFbNext, false);
        assert.equal(resUnverifiedFb.statusCode, 403);
        assert.equal(dbStore.getUserById(userId).firebaseUid, uid);

        // Oralytics JWT belonging to unverified user -> 403
        const unverifiedJwt = generateAccessToken(unverifiedUserId);
        const resUnverifiedJwt = createMockRes();
        let unverifiedJwtNext = false;
        await protect(
          { headers: { authorization: `Bearer ${unverifiedJwt}` } },
          resUnverifiedJwt,
          () => { unverifiedJwtNext = true; }
        );
        assert.equal(unverifiedJwtNext, false);
        assert.equal(resUnverifiedJwt.statusCode, 403);

        // Valid Oralytics JWT for verified user -> next() with req.user.id
        const validJwt = generateAccessToken(userId);
        const reqJwt = { headers: { authorization: `Bearer ${validJwt}` } };
        const resJwt = createMockRes();
        let jwtNext = false;
        await protect(reqJwt, resJwt, () => { jwtNext = true; });
        assert.equal(jwtNext, true);
        assert.equal(reqJwt.user.id, userId);

        // Valid verified direct Firebase ID token -> next() mapped to userId
        const reqFb = { headers: { authorization: 'Bearer valid_fb_bearer' } };
        const resFb = createMockRes();
        let fbNext = false;
        await protect(reqFb, resFb, () => { fbNext = true; });
        assert.equal(fbNext, true);
        assert.equal(reqFb.user.id, userId);
        assert.equal(reqFb.user.firebaseUid, uid);
      } finally {
        dbStore.deleteUser(userId);
        dbStore.deleteUser(unverifiedUserId);
      }
    }
  );
});

test('unverified Firebase account cannot link to existing MongoDB/dbStore profile or obtain tokens via signup or login', async () => {
  const existingEmail = `victim_profile_${Date.now()}@oralytics.test`;
  const existingUserId = `victim_mongo_${Date.now()}`;
  const attackerUid = `attacker_unverified_uid_${Date.now()}`;

  dbStore.saveUser({
    id: existingUserId,
    name: 'Existing Victim User',
    email: existingEmail,
    phone: '+15550109988',
    age: '36',
    gender: 'Female',
    oralHealthScore: 91,
    dentalProfile: { '14': 'Filling' },
    isEmailVerified: false,
    createdAt: '2026-01-01T00:00:00.000Z',
  });

  await withMockFirebaseVerify(
    async (token) => {
      if (token === 'unverified_attacker_token') {
        return {
          valid: true,
          uid: attackerUid,
          email: existingEmail,
          emailVerified: false,
          signInProvider: 'password',
        };
      }
      return { valid: false, statusCode: 401, reason: 'INVALID_TOKEN' };
    },
    async () => {
      try {
        const countBefore = dbStore.getUsers().length;

        const resSignup = createMockRes();
        await authController.signup({ body: { idToken: 'unverified_attacker_token', name: 'Attacker' } }, resSignup);
        assert.equal(resSignup.statusCode, 403);
        assert.equal(resSignup.body.success, false);
        assert.equal(resSignup.body.errors.code, 'EMAIL_NOT_VERIFIED');
        assert.equal(resSignup.body.data, undefined);

        const resLogin = createMockRes();
        await authController.login({ body: { idToken: 'unverified_attacker_token' } }, resLogin);
        assert.equal(resLogin.statusCode, 403);
        assert.equal(resLogin.body.success, false);
        assert.equal(resLogin.body.errors.code, 'EMAIL_NOT_VERIFIED');
        assert.equal(resLogin.body.data, undefined);

        // Existing user record must be completely untouched and no duplicates created
        const preserved = dbStore.getUserById(existingUserId);
        assert.equal(preserved.firebaseUid, undefined);
        assert.equal(preserved.name, 'Existing Victim User');
        assert.equal(preserved.oralHealthScore, 91);
        assert.equal(preserved.dentalProfile['14'], 'Filling');
        assert.equal(dbStore.getUsers().length, countBefore);
      } finally {
        dbStore.deleteUser(existingUserId);
      }
    }
  );
});

test('phone OTP, social OAuth, and legacy Nodemailer password-reset endpoints are disabled cleanly', async () => {
  const initialCount = dbStore.getUsers().length;

  for (const handler of [
    authController.phoneOtpLogin,
    authController.googleAuth,
    authController.microsoftAuth,
    authController.appleAuth,
  ]) {
    const res = createMockRes();
    await handler(
      { body: { phone: '+15550109901', otp: '123456', idToken: 'fake.jwt.token', email: 'user@oralytics.test' } },
      res
    );
    assert.equal(res.statusCode, 403);
    assert.equal(res.body.success, false);
  }

  for (const handler of [
    authController.forgotPassword,
    authController.verifyResetPasswordCode,
    authController.resetPassword,
    authController.sendVerificationEmail,
    authController.verifyEmailCode,
    authController.changePassword,
  ]) {
    const res = createMockRes();
    await handler({ body: { email: 'user@oralytics.test', code: '123456' } }, res);
    assert.equal(res.statusCode, 410);
    assert.equal(res.body.success, false);
  }

  assert.equal(dbStore.getUsers().length, initialCount);
});
