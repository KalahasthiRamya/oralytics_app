const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const {
  validateSignup,
  validateLogin,
} = require('../middlewares/validationMiddleware');
const { protect } = require('../middlewares/authMiddleware');

// Public Email-Only Firebase Authentication Endpoints
router.post('/signup', validateSignup, authController.signup);
router.post('/login', validateLogin, authController.login);

// Legacy Nodemailer / 6-digit password-reset & email-verification endpoints (superseded by Firebase Auth)
router.post('/send-verification-email', authController.sendVerificationEmail);
router.post('/verify-email', authController.verifyEmailCode);
router.post('/forgot-password', authController.forgotPassword);
router.post('/verify-reset-code', authController.verifyResetPasswordCode);
router.post('/reset-password', authController.resetPassword);
router.put('/change-password', protect, authController.changePassword);
router.post('/change-password', protect, authController.changePassword);

// Disabled Alternative Login Methods
router.post('/google', authController.googleAuth);
router.post('/microsoft', authController.microsoftAuth);
router.post('/apple', authController.appleAuth);
router.post('/phone-otp', authController.phoneOtpLogin);

// Session Management
router.post('/refresh', authController.refreshAccessToken);
router.post('/refresh-token', authController.refreshAccessToken);
router.post('/logout', authController.logout);

module.exports = router;
