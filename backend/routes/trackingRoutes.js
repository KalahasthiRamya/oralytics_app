const express = require('express');
const router = express.Router();
const trackingController = require('../controllers/trackingController');
const { protect } = require('../middlewares/authMiddleware');

router.post('/smoking', protect, trackingController.logSmoking);
router.post('/alcohol', protect, trackingController.logAlcohol);
router.post('/water', protect, trackingController.logWater);
router.post('/brushing', protect, trackingController.logBrushing);
router.get('/daily-summary', protect, trackingController.getDailySummary);

module.exports = router;
