const express = require('express');
const router = express.Router();
const assessmentController = require('../controllers/assessmentController');
const { protect } = require('../middlewares/authMiddleware');

router.post('/submit', protect, assessmentController.submitAssessment);
router.get('/summary', protect, assessmentController.getAssessmentSummary);

module.exports = router;
