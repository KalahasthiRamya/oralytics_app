const express = require('express');
const router = express.Router();
const userController = require('../controllers/userController');
const authController = require('../controllers/authController');
const { protect } = require('../middlewares/authMiddleware');

router.get('/profile', protect, userController.getProfile);
router.post('/profile', protect, userController.updateProfile);
router.put('/profile', protect, userController.updateProfile);
router.put('/change-password', protect, authController.changePassword);
router.post('/change-password', protect, authController.changePassword);
router.delete('/account', protect, userController.deleteAccount);

module.exports = router;
