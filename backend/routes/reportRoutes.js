const express = require('express');
const router = express.Router();
const reportController = require('../controllers/reportController');
const { protect } = require('../middlewares/authMiddleware');

router.get('/weekly', protect, reportController.getWeeklyReport);
router.get('/export-pdf', protect, reportController.exportPDFReport);

module.exports = router;
