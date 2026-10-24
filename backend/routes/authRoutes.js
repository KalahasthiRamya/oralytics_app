const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const {
  validateSignup,
  validateLogin,
  validatePhoneOtp,
  validateForgotPassword,
  validateResetPassword,
} = require('../middlewares/validationMiddleware');
const { protect } = require('../middlewares/authMiddleware');

router.post('/signup', validateSignup, authController.signup);
router.post('/login', validateLogin, authController.login);
router.post('/send-verification-email', authController.sendVerificationEmail);
router.post('/verify-email', authController.verifyEmailCode);
router.post('/google', authController.googleAuth);
router.post('/microsoft', authController.microsoftAuth);
router.post('/phone-otp', validatePhoneOtp, authController.phoneOtpLogin);
router.post('/forgot-password', validateForgotPassword, authController.forgotPassword);
router.post('/verify-reset-code', authController.verifyResetPasswordCode);
router.post('/reset-password', validateResetPassword, authController.resetPassword);
router.put('/change-password', protect, authController.changePassword);
router.post('/change-password', protect, authController.changePassword);
router.post('/logout', authController.logout);

module.exports = router;
