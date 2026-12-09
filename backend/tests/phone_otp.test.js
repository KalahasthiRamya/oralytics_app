const test = require('node:test');
const assert = require('node:assert/strict');

process.env.JWT_SECRET = 'test_jwt_secret_key_for_unit_tests_at_least_32_chars';
process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_key_for_unit_tests_32_chars';
process.env.NODE_ENV = 'test';

const { verifyAccessToken } = require('../utils/generateToken');
const authController = require('../controllers/authController');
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

async function withPhoneOtpEnv(overrides, fn) {
  const prev = {
    NODE_ENV: process.env.NODE_ENV,
    APP_ENV: process.env.APP_ENV,
    ALLOW_MOCK_OTP: process.env.ALLOW_MOCK_OTP,
    STAGING_MOCK_OTP: process.env.STAGING_MOCK_OTP,
    REQUIRE_MONGODB: process.env.REQUIRE_MONGODB,
  };
  try {
    for (const [key, value] of Object.entries(overrides)) {
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    }
    await fn();
  } finally {
    for (const [key, value] of Object.entries(prev)) {
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    }
  }
}

test('phoneOtpLogin accepts configured 6-digit STAGING_MOCK_OTP when NODE_ENV=staging, APP_ENV!=production, and ALLOW_MOCK_OTP=true', async () => {
  const testCode = String(100000 + 246810);
  const testPhone = '+15550109901';
  let createdUserId = null;

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: testCode,
      REQUIRE_MONGODB: 'false',
    },
    async () => {
      try {
        const res = createMockRes();
        await authController.phoneOtpLogin({ body: { phone: testPhone, otp: testCode } }, res);
        assert.equal(res.statusCode, 200);
        assert.equal(res.body.success, true);
        assert.equal(res.body.data.verificationMethod, 'STAGING_MOCK_OTP');
        assert.ok(res.body.data.token);
        assert.ok(res.body.data.refreshToken);
        createdUserId = res.body.data.user.id;
        assert.equal(verifyAccessToken(res.body.data.token).id, createdUserId);
      } finally {
        if (createdUserId) dbStore.deleteUser(createdUserId);
      }
    }
  );
});

test('phoneOtpLogin rejects missing, malformed, and incorrect mock OTPs in staging', async () => {
  const configuredCode = String(100000 + 357913);
  const wrongCode = String(100000 + 111111);

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: configuredCode,
    },
    async () => {
      const resMissing = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109902' } }, resMissing);
      assert.equal(resMissing.statusCode, 400);
      assert.equal(resMissing.body.success, false);

      const resShort = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109902', otp: '1234' } }, resShort);
      assert.equal(resShort.statusCode, 400);
      assert.equal(resShort.body.success, false);

      const resAlpha = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109902', otp: 'abcdef' } }, resAlpha);
      assert.equal(resAlpha.statusCode, 400);
      assert.equal(resAlpha.body.success, false);

      const resWrong = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109902', otp: wrongCode } }, resWrong);
      assert.equal(resWrong.statusCode, 401);
      assert.equal(resWrong.body.success, false);
    }
  );
});

test('phoneOtpLogin unconditionally rejects mock OTP in production and non-staging environments', async () => {
  const configuredCode = String(100000 + 468204);

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'production',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: configuredCode,
    },
    async () => {
      const res = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109903', otp: configuredCode } }, res);
      assert.equal(res.statusCode, 403);
      assert.equal(res.body.success, false);
    }
  );

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'production',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: configuredCode,
    },
    async () => {
      const res = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109903', otp: configuredCode } }, res);
      assert.equal(res.statusCode, 403);
      assert.equal(res.body.success, false);
    }
  );

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'development',
      APP_ENV: undefined,
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: configuredCode,
    },
    async () => {
      const res = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109903', otp: configuredCode } }, res);
      assert.equal(res.statusCode, 403);
      assert.equal(res.body.success, false);
    }
  );

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: undefined,
    },
    async () => {
      const res = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109903', otp: configuredCode } }, res);
      assert.equal(res.statusCode, 403);
      assert.equal(res.body.success, false);
    }
  );
});

test('phoneOtpLogin preserves Firebase ID token verification and blocks invalid token fallback to mock OTP', async () => {
  const originalVerify = firebaseAuthService.verifyIdToken;
  const configuredCode = String(100000 + 579135);
  let createdUserId = null;

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'true',
      STAGING_MOCK_OTP: configuredCode,
      REQUIRE_MONGODB: 'false',
    },
    async () => {
      try {
        firebaseAuthService.verifyIdToken = async (token) => {
          if (token === 'valid_firebase_token') {
            return { valid: true, method: 'FIREBASE_ADMIN_SDK', uid: 'fb_uid_1' };
          }
          return { valid: false, reason: 'INVALID_TOKEN' };
        };

        // Invalid idToken supplied WITH matching mock OTP must still fail 401 and never fall back
        const resInvalidWithOtp = createMockRes();
        await authController.phoneOtpLogin(
          { body: { phone: '+15550109904', idToken: 'bad_token', otp: configuredCode } },
          resInvalidWithOtp
        );
        assert.equal(resInvalidWithOtp.statusCode, 401);
        assert.equal(resInvalidWithOtp.body.success, false);

        // Valid Firebase idToken succeeds even in production
        process.env.NODE_ENV = 'production';
        process.env.APP_ENV = 'production';
        process.env.ALLOW_MOCK_OTP = 'false';

        const resValid = createMockRes();
        await authController.phoneOtpLogin(
          { body: { phone: '+15550109904', idToken: 'valid_firebase_token' } },
          resValid
        );
        assert.equal(resValid.statusCode, 200);
        assert.equal(resValid.body.success, true);
        assert.equal(resValid.body.data.verificationMethod, 'FIREBASE_ID_TOKEN');
        assert.ok(resValid.body.data.token);
        createdUserId = resValid.body.data.user.id;
      } finally {
        firebaseAuthService.verifyIdToken = originalVerify;
        if (createdUserId) dbStore.deleteUser(createdUserId);
      }
    }
  );
});

test('phoneOtpLogin rejects matching STAGING_MOCK_OTP in staging when ALLOW_MOCK_OTP=false', async () => {
  const configuredCode = String(100000 + 680246);

  await withPhoneOtpEnv(
    {
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      ALLOW_MOCK_OTP: 'false',
      STAGING_MOCK_OTP: configuredCode,
    },
    async () => {
      const res = createMockRes();
      await authController.phoneOtpLogin({ body: { phone: '+15550109905', otp: configuredCode } }, res);
      assert.equal(res.statusCode, 403);
      assert.equal(res.body.success, false);
    }
  );
});
