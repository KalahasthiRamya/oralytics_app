const jwt = require('jsonwebtoken');

const JWT_SECRET = process.env.JWT_SECRET || 'oralytics-super-secret-jwt-key-2026';
const REFRESH_SECRET = process.env.REFRESH_SECRET || 'oralytics-super-secret-refresh-key-2026';

const generateAccessToken = (userId) => {
  return jwt.sign({ id: userId }, JWT_SECRET, { expiresIn: '7d' });
};

const generateRefreshToken = (userId) => {
  return jwt.sign({ id: userId }, REFRESH_SECRET, { expiresIn: '30d' });
};

module.exports = {
  generateAccessToken,
  generateRefreshToken,
  JWT_SECRET,
  REFRESH_SECRET,
};
