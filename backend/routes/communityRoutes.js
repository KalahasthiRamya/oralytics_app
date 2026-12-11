const express = require('express');
const router = express.Router();
const communityController = require('../controllers/communityController');
const { protect } = require('../middlewares/authMiddleware');

router.get('/stories', communityController.getStories);
router.post('/stories', protect, communityController.createStory);
router.post('/stories/:id/like', protect, communityController.toggleLike);

module.exports = router;
