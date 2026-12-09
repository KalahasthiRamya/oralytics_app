const jwt = require('jsonwebtoken');

/**
 * Validate and resolve the primary JWT access token signing secret.
 * Enforces non-empty secret in all environments and minimum 32 characters in production.
 */
function getJwtSecret() {
  const secret = (process.env.JWT_SECRET || '').trim();
  if (!secret) {
    throw new Error(
      'FATAL CONFIGURATION ERROR: JWT_SECRET environment variable is missing or empty. ' +
      'Authentication tokens cannot be signed or verified without a configured secret.'
    );
  }
  if (process.env.NODE_ENV === 'production' && secret.length < 32) {
    throw new Error(
      'FATAL SECURITY POLICY VIOLATION: JWT_SECRET must be at least 32 characters long in production environments.'
    );
  }
  return secret;
}

/**
 * Validate and resolve the JWT refresh token secret.
 * Canonical variable is JWT_REFRESH_SECRET; REFRESH_SECRET is accepted for backward compatibility.
 * In production, requires explicit definition and >= 32 characters.
 */
function getRefreshSecret() {
  const secret = (process.env.JWT_REFRESH_SECRET || process.env.REFRESH_SECRET || '').trim();
  if (process.env.NODE_ENV === 'production') {
    if (!secret) {
      throw new Error(
        'FATAL CONFIGURATION ERROR: JWT_REFRESH_SECRET environment variable is missing or empty in production.'
      );
    }
    if (secret.length < 32) {
      throw new Error(
        'FATAL SECURITY POLICY VIOLATION: JWT_REFRESH_SECRET must be at least 32 characters long in production environments.'
      );
    }
    return secret;
  }
  // In development/test environments, fallback to JWT_SECRET if not independently set
  return secret || getJwtSecret();
}

/**
 * Startup validation function to assert all required JWT secrets before accepting requests.
 */
function validateJwtConfiguration() {
  return {
    jwtSecret: getJwtSecret(),
    refreshSecret: getRefreshSecret(),
  };
}

const generateAccessToken = (userId) => {
  return jwt.sign({ id: userId }, getJwtSecret(), { expiresIn: process.env.JWT_EXPIRE || '7d' });
};

const generateRefreshToken = (userId) => {
  return jwt.sign({ id: userId }, getRefreshSecret(), { expiresIn: process.env.JWT_REFRESH_EXPIRE || '30d' });
};

const verifyAccessToken = (token) => {
  return jwt.verify(token, getJwtSecret());
};

const verifyRefreshToken = (token) => {
  return jwt.verify(token, getRefreshSecret());
};

module.exports = {
  generateAccessToken,
  generateRefreshToken,
  verifyAccessToken,
  verifyRefreshToken,
  validateJwtConfiguration,
  getJwtSecret,
  getRefreshSecret,
  get JWT_SECRET() {
    return getJwtSecret();
  },
  get JWT_REFRESH_SECRET() {
    return getRefreshSecret();
  },
  get REFRESH_SECRET() {
    return getRefreshSecret();
  },
};
