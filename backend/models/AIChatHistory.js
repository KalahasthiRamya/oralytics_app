const mongoose = require('mongoose');

const aiChatHistorySchema = new mongoose.Schema({
  userId: { type: String, required: true, index: true },
  prompt: { type: String, required: true },
  reply: { type: String, required: true },
  modelUsed: { type: String, default: 'gemini-1.5-flash' },
  loggedAt: { type: Date, default: Date.now },
}, { timestamps: true });

module.exports = mongoose.models.AIChatHistory || mongoose.model('AIChatHistory', aiChatHistorySchema);
