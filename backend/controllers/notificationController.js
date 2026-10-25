const { successResponse, errorResponse } = require('../utils/apiResponse');

// Default template for demonstration notifications
const defaultNotificationsTemplate = [
  { id: 1, title: 'Brushing Reminder', body: 'Don\'t forget your 2-minute night brushing!', time: '10 mins ago', read: false },
  { id: 2, title: 'Hydration Goal Reached', body: 'You reached 2.5L water today. Great job!', time: '2 hours ago', read: true },
  { id: 3, title: 'Weekly Achievement Unlocked', body: 'You completed 14 smoke-free days badge!', time: '1 day ago', read: true },
];

// Ephemeral in-memory store isolated by authenticated user ID.
// LIMITATION NOTICE: Stored strictly in process heap memory for prototype demonstration.
// This data is NOT persisted to MongoDB Atlas and will reset upon process restart.
const userNotificationsStore = new Map();

function getUserNotifications(userId) {
  const uid = String(userId);
  if (!userNotificationsStore.has(uid)) {
    userNotificationsStore.set(uid, defaultNotificationsTemplate.map(n => ({ ...n })));
  }
  return userNotificationsStore.get(uid);
}

const getNotifications = async (req, res) => {
  try {
    const userId = req.user ? (req.user.id || req.user._id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request: missing authenticated user identity.');
    }

    const notifications = getUserNotifications(userId);
    return successResponse(res, 200, 'Notifications retrieved', notifications);
  } catch (err) {
    return errorResponse(res, 500, 'Failed to retrieve notifications: ' + err.message);
  }
};

const markRead = async (req, res) => {
  try {
    const userId = req.user ? (req.user.id || req.user._id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request: missing authenticated user identity.');
    }

    const userList = getUserNotifications(userId);
    const updated = userList.map(n => ({ ...n, read: true }));
    userNotificationsStore.set(String(userId), updated);

    return successResponse(res, 200, 'All notifications marked as read', updated);
  } catch (err) {
    return errorResponse(res, 500, 'Failed to update notifications: ' + err.message);
  }
};

// Reset helper for testing environments
const _clearStoreForTesting = () => {
  userNotificationsStore.clear();
};

module.exports = {
  getNotifications,
  markRead,
  _clearStoreForTesting,
};
