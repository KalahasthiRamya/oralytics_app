const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');
const CommunityStory = require('../models/CommunityStory');
const User = require('../models/User');
const dbStore = require('../data/dbStore');
const { errorResponse } = require('../utils/apiResponse');
const { JWT_SECRET, getJwtSecret } = require('../utils/generateToken');
const firebaseAuthService = require('../services/firebaseAuthService');

function formatStory(doc, viewerUserId = null) {
  const likedBy = Array.isArray(doc.likedBy) ? doc.likedBy.map(String) : [];
  const uidStr = viewerUserId ? String(viewerUserId) : null;
  return {
    id: String(doc._id || doc.id),
    name: doc.name || 'Anonymous',
    milestone: doc.milestone || 'Oral Health Milestone',
    story: doc.story || '',
    likes: likedBy.length,
    isLiked: uidStr ? likedBy.includes(uidStr) : false,
    isEducationalSample: Boolean(doc.isEducationalSample),
    isUserCreated: Boolean(uidStr && doc.userId && String(doc.userId) === uidStr),
    createdAt: doc.createdAt || null,
  };
}

async function resolveOptionalUserId(req) {
  if (req.user && (req.user._id || req.user.id)) {
    return String(req.user._id || req.user.id);
  }
  const authHeader = req.headers && req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return null;
  }
  const token = authHeader.split(' ')[1];
  if (!token || !token.trim()) {
    return null;
  }

  try {
    const secret = typeof getJwtSecret === 'function' ? getJwtSecret() : JWT_SECRET;
    const decoded = jwt.verify(token.trim(), secret);
    if (decoded && decoded.id) {
      return String(decoded.id);
    }
  } catch (_) {
    // Ignore expired/non-JWT token and fall through to optional Firebase verification
  }

  try {
    const fbRes = await firebaseAuthService.verifyIdToken(token.trim());
    if (fbRes && fbRes.valid && fbRes.uid) {
      if (mongoose.connection.readyState === 1) {
        const userDoc = await User.findOne({ firebaseUid: fbRes.uid }).select('_id');
        if (userDoc && userDoc._id) {
          return String(userDoc._id);
        }
      }
      const localUser = dbStore.findUserByFirebaseUid(fbRes.uid);
      if (localUser && localUser.id) {
        return String(localUser.id);
      }
    }
  } catch (_) {
    // Public route must never fail on optional auth resolution
  }

  return null;
}

const getStories = async (req, res) => {
  const dbConnected = mongoose.connection.readyState === 1;
  if (!dbConnected) {
    if (process.env.REQUIRE_MONGODB === 'true') {
      return errorResponse(res, 503, 'Database unavailable');
    }
    return res.status(200).json([]);
  }

  try {
    const viewerUserId = await resolveOptionalUserId(req);
    const docs = await CommunityStory.find().sort({ createdAt: -1 }).lean();
    const stories = Array.isArray(docs) ? docs.map((doc) => formatStory(doc, viewerUserId)) : [];
    return res.status(200).json(stories);
  } catch (err) {
    return errorResponse(res, 500, 'Failed to fetch community stories: ' + err.message);
  }
};

const createStory = async (req, res) => {
  const userId = req.user && (req.user._id || req.user.id) ? String(req.user._id || req.user.id) : null;
  if (!userId) {
    return errorResponse(res, 401, 'Not authorized');
  }

  if (mongoose.connection.readyState !== 1) {
    return errorResponse(res, 503, 'Database unavailable');
  }

  const rawStory = req.body && typeof req.body.story === 'string' ? req.body.story.trim() : '';
  if (!rawStory) {
    return errorResponse(res, 400, 'Story text is required.');
  }
  if (rawStory.length > 250) {
    return errorResponse(res, 400, 'Story text must be 250 characters or fewer.');
  }

  const rawMilestone = req.body && typeof req.body.milestone === 'string' ? req.body.milestone.trim() : '';
  if (rawMilestone.length > 80) {
    return errorResponse(res, 400, 'Milestone must be 80 characters or fewer.');
  }
  const milestone = rawMilestone || 'Oral Health Milestone';

  const rawName = req.body && typeof req.body.name === 'string' ? req.body.name.trim() : '';
  if (rawName.length > 60) {
    return errorResponse(res, 400, 'Author name must be 60 characters or fewer.');
  }

  let authorName = rawName || (req.user && typeof req.user.name === 'string' ? req.user.name.trim() : '');
  if (!authorName) {
    try {
      const userDoc = await User.findById(userId).select('name');
      if (userDoc && typeof userDoc.name === 'string' && userDoc.name.trim()) {
        authorName = userDoc.name.trim();
      }
    } catch (_) {}
  }
  if (!authorName) {
    const localUser = dbStore.getUserById(userId);
    if (localUser && typeof localUser.name === 'string' && localUser.name.trim()) {
      authorName = localUser.name.trim();
    }
  }
  if (!authorName) {
    authorName = 'Anonymous';
  }
  if (authorName.length > 60) {
    authorName = authorName.slice(0, 60);
  }

  try {
    const created = await CommunityStory.create({
      userId,
      name: authorName,
      milestone,
      story: rawStory,
      likedBy: [],
      isEducationalSample: false,
    });
    return res.status(201).json(formatStory(created, userId));
  } catch (err) {
    return errorResponse(res, 500, 'Failed to create community story: ' + err.message);
  }
};

const toggleLike = async (req, res) => {
  const userId = req.user && (req.user._id || req.user.id) ? String(req.user._id || req.user.id) : null;
  if (!userId) {
    return errorResponse(res, 401, 'Not authorized');
  }

  const storyId = req.params && req.params.id ? String(req.params.id).trim() : '';
  if (!mongoose.Types.ObjectId.isValid(storyId)) {
    return errorResponse(res, 400, 'Invalid story ID.');
  }

  if (mongoose.connection.readyState !== 1) {
    return errorResponse(res, 503, 'Database unavailable');
  }

  try {
    const story = await CommunityStory.findById(storyId);
    if (!story) {
      return errorResponse(res, 404, 'Community story not found.');
    }

    const likedBy = Array.isArray(story.likedBy) ? story.likedBy.map(String) : [];
    const idx = likedBy.indexOf(userId);
    let isLiked;
    if (idx >= 0) {
      likedBy.splice(idx, 1);
      isLiked = false;
    } else {
      likedBy.push(userId);
      isLiked = true;
    }
    story.likedBy = likedBy;
    await story.save();

    return res.status(200).json({
      id: String(story._id),
      likes: story.likedBy.length,
      isLiked,
    });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to update story like: ' + err.message);
  }
};

module.exports = {
  getStories,
  createStory,
  toggleLike,
  _formatStory: formatStory,
};
