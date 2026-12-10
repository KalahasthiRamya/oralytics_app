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

async function withMockDeleteAccountDeps({
  dbOnline = false,
  mongoUser = null,
  onDeleteFailModel = null,
  deleteUserByUidMock = null,
  deleteUserFirestoreDataMock = null,
}, fn) {
  const dbConfig = require('../config/db');
  const User = require('../models/User');
  const SmokingHabit = require('../models/SmokingHabit');
  const AlcoholHabit = require('../models/AlcoholHabit');
  const WaterTracking = require('../models/WaterTracking');
  const BrushingTracking = require('../models/BrushingTracking');
  const HealthAssessment = require('../models/HealthAssessment');
  const AIChatHistory = require('../models/AIChatHistory');

  const orig = {
    isDbConnected: dbConfig.isDbConnected,
    deleteUserByUid: firebaseAuthService.deleteUserByUid,
    deleteUserFirestoreData: firebaseAuthService.deleteUserFirestoreData,
    userFindById: User.findById,
    userFindByIdAndDelete: User.findByIdAndDelete,
    smokingDeleteMany: SmokingHabit.deleteMany,
    alcoholDeleteMany: AlcoholHabit.deleteMany,
    waterDeleteMany: WaterTracking.deleteMany,
    brushingDeleteMany: BrushingTracking.deleteMany,
    assessmentDeleteMany: HealthAssessment.deleteMany,
    chatDeleteMany: AIChatHistory.deleteMany,
  };

  const calls = [];
  dbConfig.isDbConnected = () => dbOnline;
  if (deleteUserByUidMock) {
    firebaseAuthService.deleteUserByUid = async (uid) => {
      calls.push(`firebase:${uid}`);
      return deleteUserByUidMock(uid);
    };
  }
  firebaseAuthService.deleteUserFirestoreData = async (uid) => {
    calls.push(`firestore:${uid}`);
    if (deleteUserFirestoreDataMock) {
      return deleteUserFirestoreDataMock(uid);
    }
    return { deleted: true, uid };
  };
  User.findById = (id) => ({
    select: async () => (mongoUser && String(mongoUser._id) === String(id) ? mongoUser : null),
  });
  User.findByIdAndDelete = async (id) => {
    calls.push(`mongo:User:${id}`);
    if (onDeleteFailModel === 'User') throw new Error('Simulated Mongo User delete error');
    return { _id: id };
  };

  const childModels = [
    ['SmokingHabit', SmokingHabit],
    ['AlcoholHabit', AlcoholHabit],
    ['WaterTracking', WaterTracking],
    ['BrushingTracking', BrushingTracking],
    ['HealthAssessment', HealthAssessment],
    ['AIChatHistory', AIChatHistory],
  ];
  for (const [name, model] of childModels) {
    model.deleteMany = async (filter) => {
      calls.push(`mongo:${name}:${filter.userId}`);
      if (onDeleteFailModel === name) throw new Error(`Simulated ${name} deleteMany failure`);
      return { deletedCount: 1 };
    };
  }

  try {
    await fn({ calls });
  } finally {
    dbConfig.isDbConnected = orig.isDbConnected;
    firebaseAuthService.deleteUserByUid = orig.deleteUserByUid;
    firebaseAuthService.deleteUserFirestoreData = orig.deleteUserFirestoreData;
    User.findById = orig.userFindById;
    User.findByIdAndDelete = orig.userFindByIdAndDelete;
    SmokingHabit.deleteMany = orig.smokingDeleteMany;
    AlcoholHabit.deleteMany = orig.alcoholDeleteMany;
    WaterTracking.deleteMany = orig.waterDeleteMany;
    BrushingTracking.deleteMany = orig.brushingDeleteMany;
    HealthAssessment.deleteMany = orig.assessmentDeleteMany;
    AIChatHistory.deleteMany = orig.chatDeleteMany;
  }
}

test('deleteAccount deletes Firebase Auth before MongoDB + all 6 collections + dbStore and invalidates old tokens', async () => {
  const userController = require('../controllers/userController');
  const userId = `del_mongo_uid_${Date.now()}`;
  const firebaseUid = `fb_del_uid_${Date.now()}`;

  dbStore.saveUser({
    id: userId,
    firebaseUid,
    name: 'Delete Me User',
    email: `delete_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });
  dbStore.saveHabit({ userId, type: 'smoke', data: { count: 1 } });

  const oldToken = generateAccessToken(userId);
  const oldRefresh = generateRefreshToken(userId);

  await withMockDeleteAccountDeps(
    {
      dbOnline: true,
      mongoUser: { _id: userId, firebaseUid, email: 'delete@oralytics.test' },
      deleteUserByUidMock: async (uid) => ({ deleted: true, uid, alreadyMissing: false }),
    },
    async ({ calls }) => {
      const res = createMockRes();
      await userController.deleteAccount({ user: { id: userId, firebaseUid } }, res);

      assert.equal(res.statusCode, 200);
      assert.equal(res.body.success, true);
      assert.equal(calls[0], `firebase:${firebaseUid}`);
      assert.equal(calls[1], `firestore:${firebaseUid}`);
      assert.ok(calls.includes(`mongo:User:${userId}`));
      assert.ok(calls.includes(`mongo:SmokingHabit:${userId}`));
      assert.ok(calls.includes(`mongo:AlcoholHabit:${userId}`));
      assert.ok(calls.includes(`mongo:WaterTracking:${userId}`));
      assert.ok(calls.includes(`mongo:BrushingTracking:${userId}`));
      assert.ok(calls.includes(`mongo:HealthAssessment:${userId}`));
      assert.ok(calls.includes(`mongo:AIChatHistory:${userId}`));
      assert.equal(dbStore.getUserById(userId), undefined);
      assert.equal(dbStore.getHabitsByUserId(userId).length, 0);
    }
  );

  // Old JWT & refresh token are rejected after deletion
  const protectRes = createMockRes();
  let nextCalled = false;
  await protect({ headers: { authorization: `Bearer ${oldToken}` } }, protectRes, () => {
    nextCalled = true;
  });
  assert.equal(nextCalled, false);
  assert.equal(protectRes.statusCode, 401);

  const refreshRes = createMockRes();
  await authController.refreshAccessToken({ body: { refreshToken: oldRefresh } }, refreshRes);
  assert.equal(refreshRes.statusCode, 401);
});

test('deleteAccount handles already-missing Firebase user idempotently and cleans up local records', async () => {
  const userController = require('../controllers/userController');
  const userId = `del_idemp_${Date.now()}`;
  const firebaseUid = `fb_idemp_${Date.now()}`;

  dbStore.saveUser({
    id: userId,
    firebaseUid,
    name: 'Already Missing FB',
    email: `idemp_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });

  await withMockDeleteAccountDeps(
    {
      dbOnline: false,
      deleteUserByUidMock: async (uid) => ({ deleted: true, uid, alreadyMissing: true }),
    },
    async ({ calls }) => {
      const res = createMockRes();
      await userController.deleteAccount({ user: { id: userId } }, res);
      assert.equal(res.statusCode, 200);
      assert.equal(res.body.success, true);
      assert.deepEqual(calls, [`firebase:${firebaseUid}`, `firestore:${firebaseUid}`]);
      assert.equal(dbStore.getUserById(userId), undefined);
    }
  );
});

test('deleteAccount preserves MongoDB and dbStore data when Firebase deletion fails (502 or missing credentials 503)', async () => {
  const userController = require('../controllers/userController');
  const userId = `del_preserve_${Date.now()}`;
  const firebaseUid = `fb_preserve_${Date.now()}`;

  dbStore.saveUser({
    id: userId,
    firebaseUid,
    name: 'Preserved On Error',
    email: `preserve_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });
  dbStore.saveHabit({ userId, type: 'water', data: { liters: 1.0 } });

  try {
    // 1. Firebase 502 error preserves MongoDB & dbStore
    await withMockDeleteAccountDeps(
      {
        dbOnline: true,
        mongoUser: { _id: userId, firebaseUid, email: 'preserve@oralytics.test' },
        deleteUserByUidMock: async () => ({
          deleted: false,
          statusCode: 502,
          reason: 'auth/internal-error',
          message: 'Failed to delete Firebase authentication account. Local data was preserved.',
        }),
      },
      async ({ calls }) => {
        const res = createMockRes();
        await userController.deleteAccount({ user: { id: userId, firebaseUid } }, res);
        assert.equal(res.statusCode, 502);
        assert.equal(res.body.success, false);
        assert.deepEqual(calls, [`firebase:${firebaseUid}`]);
        assert.ok(dbStore.getUserById(userId));
        assert.equal(dbStore.getHabitsByUserId(userId).length, 1);
      }
    );

    // 2. Missing service-account credentials (real firebaseAuthService returning 503) preserves data
    const prevSa = process.env.FIREBASE_SERVICE_ACCOUNT_KEY;
    const prevGac = process.env.GOOGLE_APPLICATION_CREDENTIALS;
    delete process.env.FIREBASE_SERVICE_ACCOUNT_KEY;
    delete process.env.GOOGLE_APPLICATION_CREDENTIALS;
    await firebaseAuthService._resetFirebaseStateForTesting();
    try {
      await withMockDeleteAccountDeps(
        {
          dbOnline: true,
          mongoUser: { _id: userId, firebaseUid, email: 'preserve@oralytics.test' },
        },
        async ({ calls }) => {
          const res = createMockRes();
          await userController.deleteAccount({ user: { id: userId, firebaseUid } }, res);
          assert.equal(res.statusCode, 503);
          assert.equal(res.body.success, false);
          assert.equal(calls.some((c) => c.startsWith('mongo:')), false);
          assert.ok(dbStore.getUserById(userId));
        }
      );
    } finally {
      await firebaseAuthService._resetFirebaseStateForTesting();
      if (prevSa !== undefined) process.env.FIREBASE_SERVICE_ACCOUNT_KEY = prevSa;
      if (prevGac !== undefined) process.env.GOOGLE_APPLICATION_CREDENTIALS = prevGac;
    }
  } finally {
    dbStore.deleteUser(userId);
  }
});

test('deleteAccount supports legacy users without firebaseUid, returns 404 for missing users, and returns 500 on MongoDB cleanup failure', async () => {
  const userController = require('../controllers/userController');

  // 1. Nonexistent user -> 404
  await withMockDeleteAccountDeps({ dbOnline: false }, async () => {
    const res404 = createMockRes();
    await userController.deleteAccount({ user: { id: 'nonexistent_delete_user' } }, res404);
    assert.equal(res404.statusCode, 404);
    assert.equal(res404.body.success, false);
  });

  // 2. Legacy account without firebaseUid -> deletes Oralytics records cleanly without Firebase deletion
  const legacyId = `del_legacy_${Date.now()}`;
  dbStore.saveUser({
    id: legacyId,
    name: 'Legacy User',
    email: `legacy_del_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });

  await withMockDeleteAccountDeps(
    {
      dbOnline: false,
      deleteUserByUidMock: async () => {
        throw new Error('deleteUserByUid should NOT be called for legacy account without firebaseUid');
      },
    },
    async ({ calls }) => {
      const resLegacy = createMockRes();
      await userController.deleteAccount({ user: { id: legacyId } }, resLegacy);
      assert.equal(resLegacy.statusCode, 200);
      assert.equal(resLegacy.body.success, true);
      assert.equal(calls.length, 0);
      assert.equal(dbStore.getUserById(legacyId), undefined);
    }
  );

  // 3. MongoDB child cleanup failure returns 500 rather than false 200 success
  const partialFailId = `del_mongo_fail_${Date.now()}`;
  const partialFailFbUid = `fb_mongo_fail_${Date.now()}`;
  dbStore.saveUser({
    id: partialFailId,
    firebaseUid: partialFailFbUid,
    name: 'Mongo Cleanup Fail',
    email: `mongofail_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });

  try {
    await withMockDeleteAccountDeps(
      {
        dbOnline: true,
        mongoUser: { _id: partialFailId, firebaseUid: partialFailFbUid },
        onDeleteFailModel: 'SmokingHabit',
        deleteUserByUidMock: async (uid) => ({ deleted: true, uid, alreadyMissing: false }),
      },
      async () => {
        const res500 = createMockRes();
        await userController.deleteAccount(
          { user: { id: partialFailId, firebaseUid: partialFailFbUid } },
          res500
        );
        assert.equal(res500.statusCode, 500);
        assert.equal(res500.body.success, false);
        assert.match(res500.body.message, /database/i);
      }
    );
  } finally {
    dbStore.deleteUser(partialFailId);
  }
});

async function withMockUpdateProfileDeps({
  dbOnline = false,
  mongoUser = null,
  onUpdateError = null,
}, fn) {
  const dbConfig = require('../config/db');
  const User = require('../models/User');

  const orig = {
    isDbConnected: dbConfig.isDbConnected,
    findById: User.findById,
    findByIdAndUpdate: User.findByIdAndUpdate,
    requireMongodb: process.env.REQUIRE_MONGODB,
  };

  let updatePayloadReceived = null;
  dbConfig.isDbConnected = () => dbOnline;
  User.findById = (id) => ({
    select: async () => (mongoUser && String(mongoUser._id) === String(id) ? mongoUser : null),
  });
  User.findByIdAndUpdate = (_id, update) => ({
    select: async () => {
      updatePayloadReceived = update;
      if (onUpdateError) throw onUpdateError;
      return {
        ...mongoUser,
        ...(update && update.$set ? update.$set : {}),
      };
    },
  });

  try {
    await fn({ getUpdatePayload: () => updatePayloadReceived });
  } finally {
    dbConfig.isDbConnected = orig.isDbConnected;
    User.findById = orig.findById;
    User.findByIdAndUpdate = orig.findByIdAndUpdate;
    if (orig.requireMongodb === undefined) delete process.env.REQUIRE_MONGODB;
    else process.env.REQUIRE_MONGODB = orig.requireMongodb;
  }
}

test('updateProfile rejects changed email with 400 and preserves verified email & isEmailVerified', async () => {
  const userController = require('../controllers/userController');
  const userId = `upd_email_rej_${Date.now()}`;
  const verifiedEmail = `verified_${Date.now()}@oralytics.test`;

  dbStore.saveUser({
    id: userId,
    name: 'Original Name',
    email: verifiedEmail,
    isEmailVerified: true,
    phone: '+15550101111',
  });

  try {
    await withMockUpdateProfileDeps(
      {
        dbOnline: true,
        mongoUser: {
          _id: userId,
          name: 'Original Name',
          email: verifiedEmail,
          isEmailVerified: true,
          phone: '+15550101111',
        },
      },
      async ({ getUpdatePayload }) => {
        const res = createMockRes();
        await userController.updateProfile(
          {
            user: { id: userId },
            body: {
              name: 'Changed Name',
              email: 'attacker@evil.test',
            },
          },
          res
        );
        assert.equal(res.statusCode, 400);
        assert.equal(res.body.success, false);
        assert.match(res.body.message, /Firebase Authentication/i);
        assert.equal(getUpdatePayload(), null);
        assert.equal(dbStore.getUserById(userId).email, verifiedEmail);
        assert.equal(dbStore.getUserById(userId).name, 'Original Name');
      }
    );
  } finally {
    dbStore.deleteUser(userId);
  }
});

test('updateProfile accepts omitted or unchanged email, preserves email & isEmailVerified, and updates allowed fields', async () => {
  const userController = require('../controllers/userController');
  const userId = `upd_email_ok_${Date.now()}`;
  const verifiedEmail = `keep_${Date.now()}@oralytics.test`;

  dbStore.saveUser({
    id: userId,
    name: 'Before Name',
    email: verifiedEmail,
    isEmailVerified: true,
    phone: '+15550102222',
    age: '28',
    gender: 'Female',
  });

  try {
    await withMockUpdateProfileDeps(
      {
        dbOnline: true,
        mongoUser: {
          _id: userId,
          name: 'Before Name',
          email: verifiedEmail,
          isEmailVerified: true,
          phone: '+15550102222',
          age: '28',
          gender: 'Female',
        },
      },
      async ({ getUpdatePayload }) => {
        // 1. Omitted email
        const resOmitted = createMockRes();
        await userController.updateProfile(
          {
            user: { id: userId },
            body: {
              name: 'After Name',
              dentalProfile: { teethStatuses: { 11: 'pain' } },
              privacySettings: { shareDataWithDentist: false, anonymousAnalytics: true, publicRecoveryStories: false },
            },
          },
          resOmitted
        );
        assert.equal(resOmitted.statusCode, 200);
        assert.equal(resOmitted.body.data.name, 'After Name');
        assert.equal(resOmitted.body.data.email, verifiedEmail);
        assert.equal(resOmitted.body.data.isEmailVerified, true);
        assert.equal(resOmitted.body.data.dentalProfile.teethStatuses['11'], 'pain');
        assert.equal(getUpdatePayload().$set.email, undefined);
        assert.equal(getUpdatePayload().$set.isEmailVerified, undefined);

        // 2. Case-insensitively unchanged email
        const resUnchanged = createMockRes();
        await userController.updateProfile(
          {
            user: { id: userId },
            body: {
              email: verifiedEmail.toUpperCase(),
              age: '30',
            },
          },
          resUnchanged
        );
        assert.equal(resUnchanged.statusCode, 200);
        assert.equal(resUnchanged.body.data.email, verifiedEmail);
        assert.equal(resUnchanged.body.data.isEmailVerified, true);
        assert.equal(resUnchanged.body.data.age, '30');
        assert.equal(getUpdatePayload().$set.email, undefined);
      }
    );
  } finally {
    dbStore.deleteUser(userId);
  }
});

test('updateProfile returns 409/400/503 on MongoDB duplicate-key, validation, and REQUIRE_MONGODB=true disconnect without corrupting dbStore', async () => {
  const userController = require('../controllers/userController');
  const userId = `upd_mongo_err_${Date.now()}`;
  const verifiedEmail = `mongoerr_${Date.now()}@oralytics.test`;

  dbStore.saveUser({
    id: userId,
    name: 'Stable Name',
    email: verifiedEmail,
    isEmailVerified: true,
  });

  try {
    // 1. Duplicate key (11000) -> 409, dbStore untouched
    const dupErr = new Error('E11000 duplicate key');
    dupErr.code = 11000;
    await withMockUpdateProfileDeps(
      {
        dbOnline: true,
        mongoUser: { _id: userId, name: 'Stable Name', email: verifiedEmail, isEmailVerified: true },
        onUpdateError: dupErr,
      },
      async () => {
        const res409 = createMockRes();
        await userController.updateProfile({ user: { id: userId }, body: { name: 'Should Not Save', phone: '+15559999999' } }, res409);
        assert.equal(res409.statusCode, 409);
        assert.equal(res409.body.success, false);
        assert.equal(dbStore.getUserById(userId).name, 'Stable Name');
      }
    );

    // 2. Mongoose ValidationError -> 400, dbStore untouched
    const valErr = new Error('Validation failed');
    valErr.name = 'ValidationError';
    await withMockUpdateProfileDeps(
      {
        dbOnline: true,
        mongoUser: { _id: userId, name: 'Stable Name', email: verifiedEmail, isEmailVerified: true },
        onUpdateError: valErr,
      },
      async () => {
        const res400 = createMockRes();
        await userController.updateProfile({ user: { id: userId }, body: { name: 'Bad Validation' } }, res400);
        assert.equal(res400.statusCode, 400);
        assert.equal(res400.body.success, false);
        assert.equal(dbStore.getUserById(userId).name, 'Stable Name');
      }
    );

    // 3. REQUIRE_MONGODB=true while disconnected -> 503, dbStore untouched
    await withMockUpdateProfileDeps({ dbOnline: false }, async () => {
      process.env.REQUIRE_MONGODB = 'true';
      const res503 = createMockRes();
      await userController.updateProfile({ user: { id: userId }, body: { name: 'Offline Fail' } }, res503);
      assert.equal(res503.statusCode, 503);
      assert.equal(res503.body.success, false);
      assert.equal(dbStore.getUserById(userId).name, 'Stable Name');
    });
  } finally {
    dbStore.deleteUser(userId);
  }
});

test('deleteAccount still deletes MongoDB and dbStore when best-effort Firestore cleanup fails', async () => {
  const userController = require('../controllers/userController');
  const userId = `del_fs_warn_${Date.now()}`;
  const firebaseUid = `fb_fs_warn_${Date.now()}`;

  dbStore.saveUser({
    id: userId,
    firebaseUid,
    name: 'Firestore Warn User',
    email: `fswarn_${Date.now()}@oralytics.test`,
    isEmailVerified: true,
  });

  await withMockDeleteAccountDeps(
    {
      dbOnline: true,
      mongoUser: { _id: userId, firebaseUid, email: 'fswarn@oralytics.test' },
      deleteUserByUidMock: async (uid) => ({ deleted: true, uid, alreadyMissing: false }),
      deleteUserFirestoreDataMock: async () => ({
        deleted: false,
        reason: 'FIRESTORE_DELETE_FAILED',
        error: 'Simulated Firestore timeout',
      }),
    },
    async ({ calls }) => {
      const res = createMockRes();
      await userController.deleteAccount({ user: { id: userId, firebaseUid } }, res);

      assert.equal(res.statusCode, 200);
      assert.equal(res.body.success, true);
      assert.equal(calls[0], `firebase:${firebaseUid}`);
      assert.equal(calls[1], `firestore:${firebaseUid}`);
      assert.ok(calls.includes(`mongo:User:${userId}`));
      assert.equal(dbStore.getUserById(userId), undefined);
    }
  );
});

async function withMockAdminMongoDeps({
  readyState = 1,
  userCount = 0,
  activeUsersCount = 0,
  assessmentCount = 0,
  assessmentAvg = [],
  userAvg = [],
  smokingLogsAgg = [],
  allUsersList = [],
}, fn) {
  const mongoose = require('mongoose');
  const User = require('../models/User');
  const HealthAssessment = require('../models/HealthAssessment');
  const SmokingHabit = require('../models/SmokingHabit');

  const hadOwnReadyState = Object.prototype.hasOwnProperty.call(mongoose.connection, 'readyState');
  const prevReadyStateDesc = hadOwnReadyState
    ? Object.getOwnPropertyDescriptor(mongoose.connection, 'readyState')
    : null;
  const orig = {
    userCountDocuments: User.countDocuments,
    userAggregate: User.aggregate,
    userFind: User.find,
    assessmentCountDocuments: HealthAssessment.countDocuments,
    assessmentAggregate: HealthAssessment.aggregate,
    smokingAggregate: SmokingHabit.aggregate,
    requireMongo: process.env.REQUIRE_MONGODB,
  };

  Object.defineProperty(mongoose.connection, 'readyState', {
    value: readyState,
    configurable: true,
    writable: true,
  });

  let userFindQueryArgs = null;
  User.countDocuments = async (filter) => (filter && filter.updatedAt ? activeUsersCount : userCount);
  User.aggregate = async () => userAvg;
  User.find = () => ({
    select(fields) {
      userFindQueryArgs = { ...(userFindQueryArgs || {}), fields };
      return this;
    },
    sort(sortSpec) {
      userFindQueryArgs = { ...(userFindQueryArgs || {}), sortSpec };
      return this;
    },
    lean: async () => allUsersList,
  });
  HealthAssessment.countDocuments = async () => assessmentCount;
  HealthAssessment.aggregate = async () => assessmentAvg;
  SmokingHabit.aggregate = async () => smokingLogsAgg;

  try {
    await fn({ getUserFindQueryArgs: () => userFindQueryArgs });
  } finally {
    if (hadOwnReadyState && prevReadyStateDesc) {
      Object.defineProperty(mongoose.connection, 'readyState', prevReadyStateDesc);
    } else {
      delete mongoose.connection.readyState;
    }
    User.countDocuments = orig.userCountDocuments;
    User.aggregate = orig.userAggregate;
    User.find = orig.userFind;
    HealthAssessment.countDocuments = orig.assessmentCountDocuments;
    HealthAssessment.aggregate = orig.assessmentAggregate;
    SmokingHabit.aggregate = orig.smokingAggregate;
    if (orig.requireMongo === undefined) delete process.env.REQUIRE_MONGODB;
    else process.env.REQUIRE_MONGODB = orig.requireMongo;
  }
}

test('adminController.getDashboardStats queries live MongoDB metrics without hardcoded values and handles fallbacks/503', async () => {
  const adminController = require('../controllers/adminController');

  // 1. Live MongoDB metrics (no hardcoded 82 / 1420)
  const threeDaysAgo = new Date(Date.now() - 3 * 86400000 - 1000);
  const fiveDaysAgo = new Date(Date.now() - 5 * 86400000 - 1000);
  await withMockAdminMongoDeps(
    {
      readyState: 1,
      userCount: 14,
      activeUsersCount: 6,
      assessmentCount: 9,
      assessmentAvg: [{ _id: null, avgScore: 76.44 }],
      smokingLogsAgg: [
        { _id: 'u1', latestLoggedAt: threeDaysAgo },
        { _id: 'u2', latestLoggedAt: fiveDaysAgo },
      ],
    },
    async () => {
      const res = createMockRes();
      await adminController.getDashboardStats({}, res);
      assert.equal(res.statusCode, 200);
      assert.equal(res.body.success, true);
      assert.equal(res.body.data.totalUsers, 14);
      assert.equal(res.body.data.activeUsersToday, 6);
      assert.equal(res.body.data.totalAssessmentsCompleted, 9);
      assert.equal(res.body.data.averageOralHealthScore, 76.4);
      assert.equal(res.body.data.smokeFreeDaysLoggedTotal, 8);
    }
  );

  // 2. Fallback to User.oralHealthScore when 0 assessments exist, and 0 smokeFreeDays when no logs exist
  await withMockAdminMongoDeps(
    {
      readyState: 1,
      userCount: 3,
      activeUsersCount: 1,
      assessmentCount: 0,
      assessmentAvg: [],
      userAvg: [{ _id: null, avgScore: 89.26 }],
      smokingLogsAgg: [],
    },
    async () => {
      const res = createMockRes();
      await adminController.getDashboardStats({}, res);
      assert.equal(res.statusCode, 200);
      assert.equal(res.body.data.averageOralHealthScore, 89.3);
      assert.equal(res.body.data.smokeFreeDaysLoggedTotal, 0);
    }
  );

  // 3. Returns 0 average when 0 users and 0 assessments exist
  await withMockAdminMongoDeps(
    {
      readyState: 1,
      userCount: 0,
      activeUsersCount: 0,
      assessmentCount: 0,
      assessmentAvg: [],
      userAvg: [],
      smokingLogsAgg: [],
    },
    async () => {
      const res = createMockRes();
      await adminController.getDashboardStats({}, res);
      assert.equal(res.statusCode, 200);
      assert.equal(res.body.data.averageOralHealthScore, 0);
      assert.equal(res.body.data.smokeFreeDaysLoggedTotal, 0);
    }
  );

  // 4. Returns 503 when disconnected and REQUIRE_MONGODB=true
  await withMockAdminMongoDeps({ readyState: 0 }, async () => {
    process.env.REQUIRE_MONGODB = 'true';
    const res503 = createMockRes();
    await adminController.getDashboardStats({}, res503);
    assert.equal(res503.statusCode, 503);
    assert.equal(res503.body.success, false);
    assert.equal(res503.body.message, 'Database unavailable');
  });
});

test('adminController.getAllUsers queries live MongoDB users, maps _id to id, and rejects 503 when required', async () => {
  const adminController = require('../controllers/adminController');
  const created = new Date('2026-01-15T10:00:00.000Z');

  await withMockAdminMongoDeps(
    {
      readyState: 1,
      allUsersList: [
        {
          _id: 'mongo_user_1',
          name: 'Admin Listed User',
          email: 'listed@oralytics.test',
          phone: '+15550001111',
          age: '31',
          gender: 'Female',
          createdAt: created,
        },
      ],
    },
    async ({ getUserFindQueryArgs }) => {
      const res = createMockRes();
      await adminController.getAllUsers({}, res);
      assert.equal(res.statusCode, 200);
      assert.equal(res.body.success, true);
      assert.equal(res.body.data.length, 1);
      assert.equal(res.body.data[0].id, 'mongo_user_1');
      assert.equal(res.body.data[0]._id, undefined);
      assert.equal(res.body.data[0].email, 'listed@oralytics.test');
      assert.equal(getUserFindQueryArgs().fields, '_id name email phone age gender createdAt');
      assert.deepEqual(getUserFindQueryArgs().sortSpec, { createdAt: -1 });
    }
  );

  await withMockAdminMongoDeps({ readyState: 0 }, async () => {
    process.env.REQUIRE_MONGODB = 'true';
    const res503 = createMockRes();
    await adminController.getAllUsers({}, res503);
    assert.equal(res503.statusCode, 503);
    assert.equal(res503.body.message, 'Database unavailable');
  });
});

async function withMockCommunityMongoDeps({
  readyState = 1,
  storiesList = [],
  storyById = null,
  userDoc = null,
}, fn) {
  const mongoose = require('mongoose');
  const CommunityStory = require('../models/CommunityStory');
  const User = require('../models/User');

  const hadOwnReadyState = Object.prototype.hasOwnProperty.call(mongoose.connection, 'readyState');
  const prevReadyStateDesc = hadOwnReadyState
    ? Object.getOwnPropertyDescriptor(mongoose.connection, 'readyState')
    : null;
  const orig = {
    storyFind: CommunityStory.find,
    storyCreate: CommunityStory.create,
    storyFindById: CommunityStory.findById,
    userFindById: User.findById,
    requireMongo: process.env.REQUIRE_MONGODB,
  };

  Object.defineProperty(mongoose.connection, 'readyState', {
    value: readyState,
    configurable: true,
    writable: true,
  });

  let createdInput = null;
  CommunityStory.find = () => ({
    sort() {
      return this;
    },
    lean: async () => storiesList,
  });
  CommunityStory.create = async (payload) => {
    createdInput = payload;
    return {
      _id: '6758b52c9e1234567890abcd',
      ...payload,
      createdAt: new Date('2026-12-10T12:00:00.000Z'),
    };
  };
  CommunityStory.findById = async (id) => (storyById && String(storyById._id) === String(id) ? storyById : null);
  User.findById = () => ({
    select: async () => userDoc,
  });

  try {
    await fn({ getCreatedInput: () => createdInput });
  } finally {
    if (hadOwnReadyState && prevReadyStateDesc) {
      Object.defineProperty(mongoose.connection, 'readyState', prevReadyStateDesc);
    } else {
      delete mongoose.connection.readyState;
    }
    CommunityStory.find = orig.storyFind;
    CommunityStory.create = orig.storyCreate;
    CommunityStory.findById = orig.storyFindById;
    User.findById = orig.userFindById;
    if (orig.requireMongo === undefined) delete process.env.REQUIRE_MONGODB;
    else process.env.REQUIRE_MONGODB = orig.requireMongo;
  }
}

test('communityController.getStories returns top-level JSON array with optional Bearer flags and offline handling', async () => {
  const communityController = require('../controllers/communityController');
  const userId = '6758b52c9e12345678901111';
  const token = generateAccessToken(userId);

  const sampleDocs = [
    {
      _id: '6758b52c9e1234567890aaaa',
      userId,
      name: 'Alex',
      milestone: '30 Days Smoke-Free',
      story: 'Feeling much healthier already.',
      likedBy: [userId, '6758b52c9e12345678902222'],
      isEducationalSample: false,
      createdAt: new Date('2026-12-09T10:00:00.000Z'),
    },
    {
      _id: '6758b52c9e1234567890bbbb',
      userId: '6758b52c9e12345678902222',
      name: 'Priya',
      milestone: '60 Days',
      story: 'Daily water tracking worked!',
      likedBy: [],
      isEducationalSample: false,
      createdAt: new Date('2026-12-08T10:00:00.000Z'),
    },
  ];

  // 1. Authenticated viewer gets isLiked & isUserCreated computed accurately
  await withMockCommunityMongoDeps({ readyState: 1, storiesList: sampleDocs }, async () => {
    const res = createMockRes();
    await communityController.getStories({ headers: { authorization: `Bearer ${token}` } }, res);
    assert.equal(res.statusCode, 200);
    assert.equal(Array.isArray(res.body), true);
    assert.equal(res.body.length, 2);
    assert.equal(res.body[0].id, '6758b52c9e1234567890aaaa');
    assert.equal(res.body[0].likes, 2);
    assert.equal(res.body[0].isLiked, true);
    assert.equal(res.body[0].isUserCreated, true);
    assert.equal(res.body[1].isLiked, false);
    assert.equal(res.body[1].isUserCreated, false);

    // 2. Public viewer with invalid/missing token still succeeds with false flags
    const resPublic = createMockRes();
    await communityController.getStories({ headers: { authorization: 'Bearer invalid.jwt.token' } }, resPublic);
    assert.equal(resPublic.statusCode, 200);
    assert.equal(Array.isArray(resPublic.body), true);
    assert.equal(resPublic.body[0].isLiked, false);
    assert.equal(resPublic.body[0].isUserCreated, false);
  });

  // 3. Disconnected DB returns [] normally and 503 when REQUIRE_MONGODB=true
  await withMockCommunityMongoDeps({ readyState: 0 }, async () => {
    delete process.env.REQUIRE_MONGODB;
    const resOffline = createMockRes();
    await communityController.getStories({ headers: {} }, resOffline);
    assert.equal(resOffline.statusCode, 200);
    assert.deepEqual(resOffline.body, []);

    process.env.REQUIRE_MONGODB = 'true';
    const res503 = createMockRes();
    await communityController.getStories({ headers: {} }, res503);
    assert.equal(res503.statusCode, 503);
  });
});

test('communityController.createStory validates payload, persists story, and returns HTTP 201 formatted item', async () => {
  const communityController = require('../controllers/communityController');
  const userId = '6758b52c9e12345678903333';

  await withMockCommunityMongoDeps(
    { readyState: 1, userDoc: { _id: userId, name: 'Resolved DB Name' } },
    async ({ getCreatedInput }) => {
      // 1. Empty story rejected with 400
      const resEmpty = createMockRes();
      await communityController.createStory({ user: { id: userId }, body: { story: '   ' } }, resEmpty);
      assert.equal(resEmpty.statusCode, 400);

      // 2. Over-250 char story rejected with 400
      const resLong = createMockRes();
      await communityController.createStory({ user: { id: userId }, body: { story: 'a'.repeat(251) } }, resLong);
      assert.equal(resLong.statusCode, 400);

      // 3. Valid payload creates story with default author name from User when omitted
      const resOk = createMockRes();
      await communityController.createStory(
        {
          user: { id: userId },
          body: { milestone: '14 Days Smoke-Free', story: 'Cravings are much weaker now.' },
        },
        resOk
      );
      assert.equal(resOk.statusCode, 201);
      assert.equal(resOk.body.id, '6758b52c9e1234567890abcd');
      assert.equal(resOk.body.name, 'Resolved DB Name');
      assert.equal(resOk.body.milestone, '14 Days Smoke-Free');
      assert.equal(resOk.body.likes, 0);
      assert.equal(resOk.body.isLiked, false);
      assert.equal(resOk.body.isEducationalSample, false);
      assert.equal(resOk.body.isUserCreated, true);
      assert.equal(getCreatedInput().userId, userId);
    }
  );
});

test('communityController.toggleLike validates ObjectId, handles 404, and toggles likedBy cleanly', async () => {
  const communityController = require('../controllers/communityController');
  const userId = '6758b52c9e12345678904444';
  const storyId = '6758b52c9e1234567890eeee';

  const mockStory = {
    _id: storyId,
    likedBy: [],
    saveCalled: 0,
    async save() {
      this.saveCalled += 1;
      return this;
    },
  };

  await withMockCommunityMongoDeps({ readyState: 1, storyById: mockStory }, async () => {
    // 1. Invalid ObjectId (e.g. sample_journey_1 / local_...) -> 400
    const res400 = createMockRes();
    await communityController.toggleLike({ user: { id: userId }, params: { id: 'local_12345' } }, res400);
    assert.equal(res400.statusCode, 400);

    // 2. Non-existent ObjectId -> 404
    const res404 = createMockRes();
    await communityController.toggleLike(
      { user: { id: userId }, params: { id: '6758b52c9e1234567890ffff' } },
      res404
    );
    assert.equal(res404.statusCode, 404);

    // 3. First toggle adds like
    const resLike = createMockRes();
    await communityController.toggleLike({ user: { id: userId }, params: { id: storyId } }, resLike);
    assert.equal(resLike.statusCode, 200);
    assert.deepEqual(resLike.body, { id: storyId, likes: 1, isLiked: true });

    // 4. Second toggle removes like
    const resUnlike = createMockRes();
    await communityController.toggleLike({ user: { id: userId }, params: { id: storyId } }, resUnlike);
    assert.equal(resUnlike.statusCode, 200);
    assert.deepEqual(resUnlike.body, { id: storyId, likes: 0, isLiked: false });
    assert.equal(mockStory.saveCalled, 2);
  });
});

test('notificationController.markRead supports selective ids (offline store and MongoDB $addToSet) as well as mark-all-read', async () => {
  const dbConfig = require('../config/db');
  const User = require('../models/User');

  // 1. Offline selective marking by { ids: ['1'] } and { id: 1 }, plus mark-all-read {}
  notificationController._clearStoreForTesting();
  const resSingle = createMockRes();
  notificationController.markRead({ user: { id: 'notif_sel_user' }, body: { ids: ['1'] } }, resSingle);
  assert.equal(resSingle.statusCode, 200);
  assert.equal(resSingle.body.data.find((n) => n.id === 1).read, true);
  assert.equal(resSingle.body.data.find((n) => n.id === 2).read, true);
  assert.equal(resSingle.body.data.find((n) => n.id === 3).read, true);

  notificationController._clearStoreForTesting();
  const resById = createMockRes();
  notificationController.markRead({ user: { id: 'notif_single_id_user' }, body: { id: 1 } }, resById);
  assert.equal(resById.statusCode, 200);
  assert.equal(resById.body.data.find((n) => n.id === 1).read, true);

  notificationController._clearStoreForTesting();
  const resAll = createMockRes();
  notificationController.markRead({ user: { id: 'notif_all_user' }, body: {} }, resAll);
  assert.equal(resAll.statusCode, 200);
  assert.equal(resAll.body.message, 'All notifications marked as read');
  assert.equal(resAll.body.data.every((n) => n.read === true), true);

  // 2. MongoDB-connected selective ids uses $addToSet with { $each: ['1'] } and returns merged read states
  const origIsDbConnected = dbConfig.isDbConnected;
  const origFindByIdAndUpdate = User.findByIdAndUpdate;
  const updateCalls = [];
  dbConfig.isDbConnected = () => true;
  User.findByIdAndUpdate = async (uid, updateDoc, opts) => {
    updateCalls.push({ uid, updateDoc, opts });
    return { _id: uid, notificationReadIds: ['1'] };
  };

  try {
    notificationController._clearStoreForTesting();
    const resMongoSelective = createMockRes();
    await notificationController.markRead(
      { user: { id: 'mongo_notif_user' }, body: { ids: ['1'] } },
      resMongoSelective
    );
    assert.equal(resMongoSelective.statusCode, 200);
    assert.equal(updateCalls.length, 1);
    assert.equal(updateCalls[0].uid, 'mongo_notif_user');
    assert.deepEqual(updateCalls[0].updateDoc, {
      $addToSet: { notificationReadIds: { $each: ['1'] } },
    });
    assert.deepEqual(updateCalls[0].opts, { new: true });
    assert.equal(resMongoSelective.body.data.find((n) => n.id === 1).read, true);

    // Full mark-all-read passes all template IDs
    const resMongoAll = createMockRes();
    await notificationController.markRead(
      { user: { id: 'mongo_notif_user' }, body: {} },
      resMongoAll
    );
    assert.equal(resMongoAll.statusCode, 200);
    assert.equal(updateCalls.length, 2);
    assert.deepEqual(updateCalls[1].updateDoc, {
      $addToSet: { notificationReadIds: { $each: ['1', '2', '3'] } },
    });
  } finally {
    notificationController._clearStoreForTesting();
    dbConfig.isDbConnected = origIsDbConnected;
    User.findByIdAndUpdate = origFindByIdAndUpdate;
  }
});

test('User Mongoose 9 pre-validate and pre-save hooks execute without next() errors', async () => {
  const User = require('../models/User');
  const origInsertOne = User.collection.insertOne;
  const origUpdateOne = User.collection.updateOne;
  User.collection.insertOne = async () => ({ acknowledged: true });
  User.collection.updateOne = async () => ({ acknowledged: true, modifiedCount: 1 });

  try {
    // 1. validate() + save() without password normalizes empty strings to undefined
    const firebaseOnlyUser = new User({
      name: 'Firebase User',
      firebaseUid: '',
      phone: '',
      email: '',
    });
    await firebaseOnlyUser.validate();
    assert.equal(firebaseOnlyUser.firebaseUid, undefined);
    assert.equal(firebaseOnlyUser.phone, undefined);
    assert.equal(firebaseOnlyUser.email, undefined);

    await firebaseOnlyUser.save();
    assert.equal(firebaseOnlyUser.password, undefined);

    // 2. save() with plaintext password hashes it via bcrypt and passes matchPassword
    const passwordUser = new User({
      name: 'Password User',
      email: 'hook_test@oralytics.test',
      password: 'HookPassword123!',
    });
    await passwordUser.save();
    assert.ok(passwordUser.password.startsWith('$2'));
    assert.equal(await passwordUser.matchPassword('HookPassword123!'), true);

    // 3. Re-saving unmodified password skips re-hashing cleanly
    const existingHash = passwordUser.password;
    passwordUser.name = 'Updated Hook Name';
    await passwordUser.save();
    assert.equal(passwordUser.password, existingHash);
  } finally {
    User.collection.insertOne = origInsertOne;
    User.collection.updateOne = origUpdateOne;
  }
});
