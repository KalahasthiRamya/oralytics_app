const express = require('express');
const router = express.Router();
const aiController = require('../controllers/aiController');
const { protect } = require('../middlewares/authMiddleware');

router.get('/analysis', protect, aiController.getAIAnalysis);
router.get('/recommendations', protect, aiController.getAIRecommendations);
router.post('/chat', protect, aiController.handleAIChat);
router.get('/history', protect, aiController.getAIChatHistory);

module.exports = router;
