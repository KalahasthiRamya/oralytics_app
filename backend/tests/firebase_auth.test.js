const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { getApps } = require('firebase-admin/app');

process.env.JWT_SECRET = 'test_jwt_secret_key_for_unit_tests_at_least_32_chars';
process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_key_for_unit_tests_32_chars';
process.env.NODE_ENV = 'test';

const { generateAccessToken, generateRefreshToken, verifyAccessToken } = require('../utils/generateToken');
const authController = require('../controllers/authController');
const { protect } = require('../middlewares/authMiddleware');
const firebaseAuthService = require('../services/firebaseAuthService');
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

async function withMockFirebaseVerify(mockFn, fn) {
  const original = firebaseAuthService.verifyIdToken;
  firebaseAuthService.verifyIdToken = mockFn;
  try {
    await fn();
  } finally {
    firebaseAuthService.verifyIdToken = original;
  }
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
    createdAt: '2026-01-01T00:00:00.000Z',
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
        const resMissing = createMockRes();
        await authController.login({ body: {} }, resMissing);
        assert.equal(resMissing.statusCode, 401);

        const resInvalid = createMockRes();
        await authController.login({ body: { idToken: 'bad_token' } }, resInvalid);
        assert.equal(resInvalid.statusCode, 401);

        const resGoogle = createMockRes();
        await authController.login({ body: { idToken: 'google_provider_token' } }, resGoogle);
        assert.equal(resGoogle.statusCode, 403);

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
        const resNoAuth = createMockRes();
        let nextCalled = false;
        await protect({ headers: {} }, resNoAuth, () => { nextCalled = true; });
        assert.equal(nextCalled, false);
        assert.equal(resNoAuth.statusCode, 401);

        const resBadAuth = createMockRes();
        await protect({ headers: { authorization: 'Bearer invalid.token.value' } }, resBadAuth, () => { nextCalled = true; });
        assert.equal(nextCalled, false);
        assert.equal(resBadAuth.statusCode, 401);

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

        const validJwt = generateAccessToken(userId);
        const reqJwt = { headers: { authorization: `Bearer ${validJwt}` } };
        const resJwt = createMockRes();
        let jwtNext = false;
        await protect(reqJwt, resJwt, () => { jwtNext = true; });
        assert.equal(jwtNext, true);
        assert.equal(reqJwt.user.id, userId);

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

async function withFirebaseConfigEnv(overrides, fn) {
  const prev = {
    FIREBASE_PROJECT_ID: process.env.FIREBASE_PROJECT_ID,
    FIREBASE_SERVICE_ACCOUNT_KEY: process.env.FIREBASE_SERVICE_ACCOUNT_KEY,
    GOOGLE_APPLICATION_CREDENTIALS: process.env.GOOGLE_APPLICATION_CREDENTIALS,
  };
  await firebaseAuthService._resetFirebaseStateForTesting();
  try {
    for (const [k, v] of Object.entries(overrides)) {
      if (v === undefined) {
        delete process.env[k];
      } else {
        process.env[k] = v;
      }
    }
    await fn();
  } finally {
    await firebaseAuthService._resetFirebaseStateForTesting();
    for (const [k, v] of Object.entries(prev)) {
      if (v === undefined) {
        delete process.env[k];
      } else {
        process.env[k] = v;
      }
    }
  }
}

test('firebaseAuthService initializes safely when service-account env is unset and disables checkRevoked', async () => {
  await withFirebaseConfigEnv(
    {
      FIREBASE_PROJECT_ID: 'oralytics-977ea',
      FIREBASE_SERVICE_ACCOUNT_KEY: undefined,
      GOOGLE_APPLICATION_CREDENTIALS: undefined,
    },
    async () => {
      const state1 = firebaseAuthService.getOrInitializeFirebaseApp();
      assert.equal(state1.hasServiceAccount, false);
      assert.equal(state1.projectId, 'oralytics-977ea');
      assert.equal(getApps().length, 1);

      // Subsequent lookup keeps hasServiceAccount=false
      const state2 = firebaseAuthService.getOrInitializeFirebaseApp();
      assert.equal(state2.hasServiceAccount, false);

      let recordedCheckRevoked = null;
      firebaseAuthService._setAuthClientResolverForTesting(() => ({
        verifyIdToken: async (_token, checkRevoked) => {
          recordedCheckRevoked = checkRevoked;
          return {
            uid: 'fb_unset_uid',
            email: 'unset@oralytics.test',
            email_verified: true,
            aud: 'oralytics-977ea',
            firebase: { project_id: 'oralytics-977ea', sign_in_provider: 'password' },
          };
        },
      }));

      const res = await firebaseAuthService.verifyIdToken('sample.firebase.jwt');
      assert.equal(res.valid, true);
      assert.equal(recordedCheckRevoked, false);
    }
  );
});

test('firebaseAuthService loads valid service-account JSON and enables checkRevoked=true', async () => {
  const { privateKey } = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    publicKeyEncoding: { type: 'spki', format: 'pem' },
  });
  const validServiceAccountJson = JSON.stringify({
    type: 'service_account',
    project_id: 'oralytics-977ea',
    private_key_id: 'test-key-id',
    private_key: privateKey,
    client_email: 'firebase-adminsdk@oralytics-977ea.iam.gserviceaccount.com',
  });

  await withFirebaseConfigEnv(
    {
      FIREBASE_PROJECT_ID: 'oralytics-977ea',
      FIREBASE_SERVICE_ACCOUNT_KEY: validServiceAccountJson,
      GOOGLE_APPLICATION_CREDENTIALS: undefined,
    },
    async () => {
      const state1 = firebaseAuthService.getOrInitializeFirebaseApp();
      assert.equal(state1.hasServiceAccount, true);
      assert.equal(state1.projectId, 'oralytics-977ea');
      assert.equal(getApps().length, 1);

      const state2 = firebaseAuthService.getOrInitializeFirebaseApp();
      assert.equal(state2.hasServiceAccount, true);

      let recordedCheckRevoked = null;
      firebaseAuthService._setAuthClientResolverForTesting(() => ({
        verifyIdToken: async (_token, checkRevoked) => {
          recordedCheckRevoked = checkRevoked;
          return {
            uid: 'fb_sa_uid',
            email: 'verified@oralytics.test',
            email_verified: true,
            aud: 'oralytics-977ea',
            firebase: { project_id: 'oralytics-977ea', sign_in_provider: 'password' },
          };
        },
      }));

      const res = await firebaseAuthService.verifyIdToken('sample.firebase.jwt');
      assert.equal(res.valid, true);
      assert.equal(recordedCheckRevoked, true);
    }
  );
});

test('firebaseAuthService fails explicitly on invalid FIREBASE_SERVICE_ACCOUNT_KEY JSON without unauthenticated fallback', async () => {
  await withFirebaseConfigEnv(
    {
      FIREBASE_PROJECT_ID: 'oralytics-977ea',
      FIREBASE_SERVICE_ACCOUNT_KEY: '{not-valid-json',
      GOOGLE_APPLICATION_CREDENTIALS: undefined,
    },
    async () => {
      assert.throws(
        () => firebaseAuthService.getOrInitializeFirebaseApp(),
        /malformed JSON/i
      );
      assert.equal(getApps().length, 0);

      let verifyCalled = false;
      firebaseAuthService._setAuthClientResolverForTesting(() => ({
        verifyIdToken: async () => {
          verifyCalled = true;
          return {};
        },
      }));

      const res = await firebaseAuthService.verifyIdToken('sample.firebase.jwt');
      assert.equal(res.valid, false);
      assert.equal(res.statusCode, 500);
      assert.equal(res.reason, 'FIREBASE_CONFIG_ERROR');
      assert.equal(verifyCalled, false);
      assert.equal(getApps().length, 0);
    }
  );
});

test('firebaseAuthService fails explicitly when required service-account fields are missing and never falls back to unauthenticated init', async () => {
  const missingFieldsJson = JSON.stringify({
    type: 'service_account',
    project_id: 'oralytics-977ea',
    client_email: 'firebase-adminsdk@oralytics-977ea.iam.gserviceaccount.com',
  });

  await withFirebaseConfigEnv(
    {
      FIREBASE_PROJECT_ID: 'oralytics-977ea',
      FIREBASE_SERVICE_ACCOUNT_KEY: missingFieldsJson,
      GOOGLE_APPLICATION_CREDENTIALS: undefined,
    },
    async () => {
      assert.throws(
        () => firebaseAuthService.getOrInitializeFirebaseApp(),
        /missing required field\(s\): private_key/i
      );
      assert.equal(getApps().length, 0);

      // Re-invoking after failure must continue failing cleanly rather than reporting hasServiceAccount=true
      assert.throws(
        () => firebaseAuthService.getOrInitializeFirebaseApp(),
        /missing required field\(s\): private_key/i
      );

      let verifyCalled = false;
      firebaseAuthService._setAuthClientResolverForTesting(() => ({
        verifyIdToken: async () => {
          verifyCalled = true;
          return {};
        },
      }));

      const res = await firebaseAuthService.verifyIdToken('sample.firebase.jwt');
      assert.equal(res.valid, false);
      assert.equal(res.statusCode, 500);
      assert.equal(res.reason, 'FIREBASE_CONFIG_ERROR');
      assert.equal(verifyCalled, false);
      assert.equal(getApps().length, 0);
    }
  );
});

test('getDbStatus and authController storage metadata report isStaging=true and isProductionCluster=false in staging', async () => {
  const dbConfig = require('../config/db');
  const prevEnv = {
    APP_ENV: process.env.APP_ENV,
    NODE_ENV: process.env.NODE_ENV,
    DB_NAME: process.env.DB_NAME,
    REQUIRE_MONGODB: process.env.REQUIRE_MONGODB,
  };

  const uid = `fb_staging_meta_${Date.now()}`;
  const email = `staging_meta_${Date.now()}@oralytics.test`;
  let createdUserId = null;

  try {
    process.env.APP_ENV = 'staging';
    process.env.NODE_ENV = 'staging';
    process.env.DB_NAME = 'oralytics_staging';
    delete process.env.REQUIRE_MONGODB;

    const status = dbConfig.getDbStatus();
    assert.equal(status.isStaging, true);
    assert.equal(status.isProductionCluster, false);
    assert.equal(status.dbName, 'oralytics_staging');

    await withMockFirebaseVerify(
      async () => ({
        valid: true,
        uid,
        email,
        emailVerified: true,
        signInProvider: 'password',
      }),
      async () => {
        const res = createMockRes();
        await authController.login({ body: { idToken: 'valid_staging_token' } }, res);
        assert.equal(res.statusCode, 200);
        assert.equal(res.body.data.storage.isStaging, true);
        assert.equal(res.body.data.storage.isProductionCluster, false);
        createdUserId = res.body.data.user.id;
      }
    );
  } finally {
    if (createdUserId) dbStore.deleteUser(createdUserId);
    for (const [k, v] of Object.entries(prevEnv)) {
      if (v === undefined) {
        delete process.env[k];
      } else {
        process.env[k] = v;
      }
    }
  }
});
