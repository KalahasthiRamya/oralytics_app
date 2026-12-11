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
  body('name')
    .optional({ values: 'falsy' })
    .isString()
    .trim()
    .isLength({ min: 1, max: 120 })
    .withMessage('Full name must be between 1 and 120 characters.'),
  body('age').optional({ values: 'falsy' }).isString().trim(),
  body('gender').optional({ values: 'falsy' }).isString().trim(),
  body('phone').optional({ values: 'falsy' }).isString().trim(),
  handleValidationErrors,
];

const validateLogin = [handleValidationErrors];

module.exports = {
  validateSignup,
  validateLogin,
  handleValidationErrors,
};
