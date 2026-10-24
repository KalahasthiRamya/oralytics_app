const { body, validationResult } = require('express-validator');
const { errorResponse } = require('../utils/apiResponse');

/**
 * Middleware to check validation results and return formatted error
 */
const handleValidationErrors = (req, res, next) => {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    const firstError = errors.array()[0];
    return errorResponse(res, 400, firstError.msg || 'Invalid input data');
  }
  next();
};

const validateSignup = [
  body('name').trim().notEmpty().withMessage('Full name is required.'),
  body('email').trim().isEmail().withMessage('Valid email address is required.').normalizeEmail(),
  body('password')
    .isLength({ min: 6 })
    .withMessage('Password must be at least 6 characters long.'),
  handleValidationErrors,
];

const validateLogin = [
  body('identifier').trim().notEmpty().withMessage('Email or phone number is required.'),
  body('password').notEmpty().withMessage('Password is required.'),
  handleValidationErrors,
];

const validatePhoneOtp = [
  body('phone').trim().notEmpty().withMessage('Valid phone number is required.'),
  handleValidationErrors,
];

const validateForgotPassword = [
  body('email').trim().isEmail().withMessage('Valid email address is required.').normalizeEmail(),
  handleValidationErrors,
];

const validateResetPassword = [
  body('email').trim().isEmail().withMessage('Valid email address is required.').normalizeEmail(),
  body('code').trim().isLength({ min: 6, max: 6 }).withMessage('6-digit reset code is required.'),
  body('newPassword')
    .isLength({ min: 6 })
    .withMessage('New password must be at least 6 characters long.'),
  handleValidationErrors,
];

module.exports = {
  validateSignup,
  validateLogin,
  validatePhoneOtp,
  validateForgotPassword,
  validateResetPassword,
};
