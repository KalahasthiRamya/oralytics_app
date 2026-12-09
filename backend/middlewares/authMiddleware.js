const jwt = require('jsonwebtoken');
const { JWT_SECRET, getJwtSecret } = require('../utils/generateToken');
const { errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');

const protect = (req, res, next) => {
  let token;

  if (req.headers.authorization && req.headers.authorization.startsWith('Bearer')) {
    try {
      token = req.headers.authorization.split(' ')[1];
      const secret = typeof getJwtSecret === 'function' ? getJwtSecret() : JWT_SECRET;
      const decoded = jwt.verify(token, secret);
      if (decoded && decoded.id) {
        req.user = { id: decoded.id };
        return next();
      }
    } catch (error) {
      return errorResponse(res, 401, 'Not authorized, invalid or expired token');
    }
  }

  // Reject unauthenticated requests strictly without fallback
  return errorResponse(res, 401, 'Not authorized, no authentication token provided');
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
