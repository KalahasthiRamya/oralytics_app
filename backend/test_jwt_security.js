/**
 * ORALYTICS JWT SECURITY & SECRET CONFIGURATION TEST SUITE
 * Validates Phase 1 JWT remediation:
 * 1. Missing JWT_SECRET throws fatal error (fail-safe boot)
 * 2. Production weak JWT_SECRET (< 32 chars) throws security policy error
 * 3. Production missing / weak JWT_REFRESH_SECRET throws security policy error
 * 4. Access token signing & verification match configured secret
 * 5. Refresh token signing & verification match configured JWT_REFRESH_SECRET
 * 6. Legacy published fallback secret is completely rejected
 * 7. Middleware correctly rejects unauthenticated / tampered / forged tokens
 */

const assert = require('assert');
const jwt = require('jsonwebtoken');

function runJwtSecurityTests() {
  console.log('===============================================================');
  console.log('  ORALYTICS JWT CONFIGURATION & SECURITY VERIFICATION SUITE');
  console.log('===============================================================\n');

  let passed = 0;
  let failed = 0;

  function test(name, fn) {
    try {
      fn();
      console.log(`  [PASS] ${name}`);
      passed++;
    } catch (err) {
      console.error(`  [FAIL] ${name}: ${err.message}`);
      failed++;
    }
  }

  // Backup original environment variables
  const origEnv = { ...process.env };

  function cleanModuleCache() {
    delete require.cache[require.resolve('./utils/generateToken')];
    delete require.cache[require.resolve('./middlewares/authMiddleware')];
  }

  try {
    // 1. Missing JWT_SECRET in development/any environment must throw
    test('1. Missing JWT_SECRET throws fatal configuration error', () => {
      delete process.env.JWT_SECRET;
      delete process.env.JWT_REFRESH_SECRET;
      delete process.env.REFRESH_SECRET;
      process.env.NODE_ENV = 'development';
      cleanModuleCache();

      assert.throws(() => {
        const { getJwtSecret } = require('./utils/generateToken');
        getJwtSecret();
      }, /FATAL CONFIGURATION ERROR: JWT_SECRET environment variable is missing or empty/);
    });

    // 2. Production weak JWT_SECRET (< 32 chars) must throw
    test('2. Production JWT_SECRET shorter than 32 characters throws policy violation', () => {
      process.env.JWT_SECRET = 'short_insecure_secret_123';
      process.env.JWT_REFRESH_SECRET = 'a_valid_64_character_refresh_secret_sample_string_for_testing_only';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      assert.throws(() => {
        const { getJwtSecret } = require('./utils/generateToken');
        getJwtSecret();
      }, /FATAL SECURITY POLICY VIOLATION: JWT_SECRET must be at least 32 characters long in production/);
    });

    // 3. Production missing JWT_REFRESH_SECRET must throw
    test('3. Production missing JWT_REFRESH_SECRET throws fatal configuration error', () => {
      process.env.JWT_SECRET = 'a_valid_64_character_access_secret_sample_string_for_testing_only_1234';
      delete process.env.JWT_REFRESH_SECRET;
      delete process.env.REFRESH_SECRET;
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      assert.throws(() => {
        const { getRefreshSecret } = require('./utils/generateToken');
        getRefreshSecret();
      }, /FATAL CONFIGURATION ERROR: JWT_REFRESH_SECRET environment variable is missing or empty in production/);
    });

    // 4. Production weak JWT_REFRESH_SECRET (< 32 chars) must throw
    test('4. Production JWT_REFRESH_SECRET shorter than 32 characters throws policy violation', () => {
      process.env.JWT_SECRET = 'a_valid_64_character_access_secret_sample_string_for_testing_only_1234';
      process.env.JWT_REFRESH_SECRET = 'short_refresh_123';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      assert.throws(() => {
        const { getRefreshSecret } = require('./utils/generateToken');
        getRefreshSecret();
      }, /FATAL SECURITY POLICY VIOLATION: JWT_REFRESH_SECRET must be at least 32 characters long in production/);
    });

    // 5. Valid access token signing and verification with configured secret
    test('5. Access tokens sign and verify with configured JWT_SECRET', () => {
      process.env.JWT_SECRET = 'test_access_secret_key_32_characters_minimum_entropy_1234567';
      process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_key_32_characters_minimum_entropy_7654321';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { generateAccessToken, verifyAccessToken } = require('./utils/generateToken');
      const token = generateAccessToken('user_test_999');
      const decoded = verifyAccessToken(token);

      assert.strictEqual(decoded.id, 'user_test_999');
    });

    // 6. Valid refresh token signing and verification with configured JWT_REFRESH_SECRET
    test('6. Refresh tokens sign and verify with configured JWT_REFRESH_SECRET', () => {
      process.env.JWT_SECRET = 'test_access_secret_key_32_characters_minimum_entropy_1234567';
      process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_key_32_characters_minimum_entropy_7654321';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { generateRefreshToken, verifyRefreshToken } = require('./utils/generateToken');
      const token = generateRefreshToken('user_refresh_888');
      const decoded = verifyRefreshToken(token);

      assert.strictEqual(decoded.id, 'user_refresh_888');
    });

    // 7. Backward compatibility: REFRESH_SECRET is accepted when JWT_REFRESH_SECRET is unset
    test('7. Backward compatibility accepts legacy REFRESH_SECRET', () => {
      process.env.JWT_SECRET = 'test_access_secret_key_32_characters_minimum_entropy_1234567';
      delete process.env.JWT_REFRESH_SECRET;
      process.env.REFRESH_SECRET = 'legacy_refresh_secret_32_characters_long_for_test_migration';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { generateRefreshToken, verifyRefreshToken } = require('./utils/generateToken');
      const token = generateRefreshToken('user_legacy_777');
      const decoded = verifyRefreshToken(token);

      assert.strictEqual(decoded.id, 'user_legacy_777');
    });

    // 8. Canonical precedence: when both JWT_REFRESH_SECRET and REFRESH_SECRET are set to different values,
    // JWT_REFRESH_SECRET takes precedence for both signing and verification.
    test('8. Canonical JWT_REFRESH_SECRET takes precedence over conflicting REFRESH_SECRET', () => {
      process.env.JWT_SECRET = 'test_access_secret_key_32_characters_minimum_entropy_1234567';
      const canonicalSecret = 'canonical_jwt_refresh_secret_32_chars_long_minimum_entropy_aaaa';
      const legacyConflictingSecret = 'legacy_conflicting_refresh_secret_32_chars_long_minimum_bbbb';
      process.env.JWT_REFRESH_SECRET = canonicalSecret;
      process.env.REFRESH_SECRET = legacyConflictingSecret;
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { generateRefreshToken, verifyRefreshToken, getRefreshSecret } = require('./utils/generateToken');

      // 1. Secret getter resolves to canonicalSecret
      assert.strictEqual(getRefreshSecret(), canonicalSecret);

      // 2. Token generated with generateRefreshToken is signed with canonicalSecret
      const token = generateRefreshToken('user_precedence_test');
      const decoded = verifyRefreshToken(token);
      assert.strictEqual(decoded.id, 'user_precedence_test');

      // 3. Verifying the token against canonicalSecret directly succeeds
      const directDecoded = jwt.verify(token, canonicalSecret);
      assert.strictEqual(directDecoded.id, 'user_precedence_test');

      // 4. Verifying against legacyConflictingSecret throws invalid signature error
      assert.throws(() => {
        jwt.verify(token, legacyConflictingSecret);
      }, /invalid signature/);

      // 5. A token signed with legacyConflictingSecret is REJECTED by verifyRefreshToken
      const legacySignedToken = jwt.sign({ id: 'user_legacy_fake' }, legacyConflictingSecret, { expiresIn: '1h' });
      assert.throws(() => {
        verifyRefreshToken(legacySignedToken);
      }, /invalid signature/);
    });

    // 9. Rejection of tokens signed with legacy hardcoded fallback secret
    test('9. Rejects tokens forged with legacy published fallback secret', () => {
      process.env.JWT_SECRET = 'real_secure_production_secret_32_chars_long_minimum_entropy';
      process.env.JWT_REFRESH_SECRET = 'real_secure_refresh_secret_32_chars_long_minimum_entropy';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { verifyAccessToken } = require('./utils/generateToken');
      const legacyPublishedSecret = 'oralytics-super-secret-jwt-key-2026';
      const forgedToken = jwt.sign({ id: 'victim_user_admin' }, legacyPublishedSecret, { expiresIn: '1h' });

      assert.throws(() => {
        verifyAccessToken(forgedToken);
      }, /invalid signature/);
    });

    // 10. Auth middleware protect verifies valid token and populates req.user
    test('10. authMiddleware.protect verifies token and sets req.user', () => {
      process.env.JWT_SECRET = 'real_secure_production_secret_32_chars_long_minimum_entropy';
      process.env.JWT_REFRESH_SECRET = 'real_secure_refresh_secret_32_chars_long_minimum_entropy';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { generateAccessToken } = require('./utils/generateToken');
      const { protect } = require('./middlewares/authMiddleware');

      const token = generateAccessToken('auth_mid_user_123');
      const req = {
        headers: {
          authorization: `Bearer ${token}`,
        },
      };
      let nextCalled = false;
      const res = {};
      const next = () => { nextCalled = true; };

      protect(req, res, next);
      assert.strictEqual(nextCalled, true);
      assert.strictEqual(req.user.id, 'auth_mid_user_123');
    });

    // 11. Auth middleware protect rejects forged legacy token with 401
    test('11. authMiddleware.protect rejects forged legacy fallback token with 401', () => {
      process.env.JWT_SECRET = 'real_secure_production_secret_32_chars_long_minimum_entropy';
      process.env.JWT_REFRESH_SECRET = 'real_secure_refresh_secret_32_chars_long_minimum_entropy';
      process.env.NODE_ENV = 'production';
      cleanModuleCache();

      const { protect } = require('./middlewares/authMiddleware');
      const legacyPublishedSecret = 'oralytics-super-secret-jwt-key-2026';
      const forgedToken = jwt.sign({ id: 'victim_user_admin' }, legacyPublishedSecret, { expiresIn: '1h' });

      const req = {
        headers: {
          authorization: `Bearer ${forgedToken}`,
        },
      };
      let statusSent = null;
      let bodySent = null;
      const res = {
        status: (s) => {
          statusSent = s;
          return {
            json: (b) => { bodySent = b; },
          };
        },
      };
      let nextCalled = false;
      const next = () => { nextCalled = true; };

      protect(req, res, next);
      assert.strictEqual(nextCalled, false);
      assert.strictEqual(statusSent, 401);
      assert.strictEqual(bodySent.success, false);
    });

  } finally {
    // Restore original environment
    process.env = origEnv;
    cleanModuleCache();
  }

  console.log('\n===============================================================');
  console.log(`  JWT SECURITY TEST RESULTS: ${passed} PASSED, ${failed} FAILED`);
  console.log('===============================================================\n');

  if (failed > 0) {
    process.exit(1);
  }
}

runJwtSecurityTests();
