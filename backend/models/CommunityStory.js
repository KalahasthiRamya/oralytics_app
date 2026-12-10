const mongoose = require('mongoose');

const communityStorySchema = new mongoose.Schema({
  userId: { type: String, index: true },
  name: { type: String, required: true, trim: true, maxlength: 60, default: 'Anonymous' },
  milestone: { type: String, required: true, trim: true, maxlength: 80, default: 'Oral Health Milestone' },
  story: { type: String, required: true, trim: true, maxlength: 250 },
  likedBy: { type: [String], default: [] },
  isEducationalSample: { type: Boolean, default: false },
}, { timestamps: true });

module.exports = mongoose.models.CommunityStory || mongoose.model('CommunityStory', communityStorySchema);
