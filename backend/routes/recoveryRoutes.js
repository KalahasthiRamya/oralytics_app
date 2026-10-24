const express = require('express');
const router = express.Router();
const recoveryController = require('../controllers/recoveryController');
const { protect } = require('../middlewares/authMiddleware');

router.get('/smoking', protect, recoveryController.getSmokingRecovery);
router.get('/alcohol', protect, recoveryController.getAlcoholRecovery);

module.exports = router;
