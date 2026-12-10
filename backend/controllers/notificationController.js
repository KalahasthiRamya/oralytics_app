const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const { isDbConnected } = require('../config/db');

// Default template for demonstration notifications
const defaultNotificationsTemplate = [
  { id: 1, title: 'Brushing Reminder', body: 'Don\'t forget your 2-minute night brushing!', time: '10 mins ago', read: false },
  { id: 2, title: 'Hydration Goal Reached', body: 'You reached 2.5L water today. Great job!', time: '2 hours ago', read: true },
  { id: 3, title: 'Weekly Achievement Unlocked', body: 'You completed 14 smoke-free days badge!', time: '1 day ago', read: true },
];

// Ephemeral in-memory store isolated by authenticated user ID for offline/unit-test execution.
const userNotificationsStore = new Map();

function getUserNotifications(userId, readIds = null) {
  const uid = String(userId);
  if (Array.isArray(readIds)) {
    return defaultNotificationsTemplate.map(n => ({
      ...n,
      read: readIds.includes(String(n.id)) ? true : n.read,
    }));
  }
  if (!userNotificationsStore.has(uid)) {
    userNotificationsStore.set(uid, defaultNotificationsTemplate.map(n => ({ ...n })));
  }
  return userNotificationsStore.get(uid);
}

const getNotifications = (req, res) => {
  try {
    const userId = req.user ? (req.user.id || req.user._id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request: missing authenticated user identity.');
    }

    if (!isDbConnected()) {
      const notifications = getUserNotifications(userId);
      return successResponse(res, 200, 'Notifications retrieved', notifications);
    }

    return User.findById(userId)
      .select('notificationReadIds')
      .then(userDoc => {
        const readIds = userDoc && Array.isArray(userDoc.notificationReadIds) ? userDoc.notificationReadIds : null;
        const notifications = getUserNotifications(userId, readIds);
        return successResponse(res, 200, 'Notifications retrieved', notifications);
      })
      .catch(() => {
        const notifications = getUserNotifications(userId);
        return successResponse(res, 200, 'Notifications retrieved', notifications);
      });
  } catch (err) {
    return errorResponse(res, 500, 'Failed to retrieve notifications: ' + err.message);
  }
};

const markRead = (req, res) => {
  try {
    const userId = req.user ? (req.user.id || req.user._id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request: missing authenticated user identity.');
    }

    const userList = getUserNotifications(userId);
    const updated = userList.map(n => ({ ...n, read: true }));
    userNotificationsStore.set(String(userId), updated);

    if (!isDbConnected()) {
      return successResponse(res, 200, 'All notifications marked as read', updated);
    }

    const allReadIds = updated.map(n => String(n.id));
    return User.findByIdAndUpdate(userId, { notificationReadIds: allReadIds })
      .then(() => successResponse(res, 200, 'All notifications marked as read', updated))
      .catch(() => successResponse(res, 200, 'All notifications marked as read', updated));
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
