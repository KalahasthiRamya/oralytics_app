const { successResponse, errorResponse } = require('../utils/apiResponse');
const User = require('../models/User');
const dbConfig = require('../config/db');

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
    const normalizedReadIds = readIds.map(String);
    return defaultNotificationsTemplate.map(n => ({
      ...n,
      read: normalizedReadIds.includes(String(n.id)) ? true : n.read,
    }));
  }
  if (!userNotificationsStore.has(uid)) {
    userNotificationsStore.set(uid, defaultNotificationsTemplate.map(n => ({ ...n })));
  }
  return userNotificationsStore.get(uid);
}

function parseTargetIds(body) {
  if (!body || typeof body !== 'object') {
    return null;
  }
  if (Array.isArray(body.ids) && body.ids.length > 0) {
    const normalized = body.ids
      .map(val => (val !== undefined && val !== null ? String(val).trim() : ''))
      .filter(Boolean);
    return normalized.length > 0 ? Array.from(new Set(normalized)) : null;
  }
  if (body.id !== undefined && body.id !== null && String(body.id).trim() !== '') {
    return [String(body.id).trim()];
  }
  return null;
}

const getNotifications = (req, res) => {
  try {
    const userId = req.user ? (req.user.id || req.user._id) : null;
    if (!userId) {
      return errorResponse(res, 401, 'Unauthorized request: missing authenticated user identity.');
    }

    if (!dbConfig.isDbConnected()) {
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

    const targetIds = parseTargetIds(req.body);
    const userList = getUserNotifications(userId);
    const updated = targetIds
      ? userList.map(n => (targetIds.includes(String(n.id)) ? { ...n, read: true } : { ...n }))
      : userList.map(n => ({ ...n, read: true }));
    userNotificationsStore.set(String(userId), updated);

    const responseMessage = targetIds
      ? 'Selected notifications marked as read'
      : 'All notifications marked as read';

    if (!dbConfig.isDbConnected()) {
      return successResponse(res, 200, responseMessage, updated);
    }

    const idsToPersist = targetIds || updated.map(n => String(n.id));
    return User.findByIdAndUpdate(
      userId,
      { $addToSet: { notificationReadIds: { $each: idsToPersist } } },
      { new: true }
    )
      .then(userDoc => {
        const readIds =
          userDoc && Array.isArray(userDoc.notificationReadIds)
            ? userDoc.notificationReadIds.map(String)
            : updated.filter(n => n.read).map(n => String(n.id));
        const syncedList = getUserNotifications(userId, readIds);
        userNotificationsStore.set(String(userId), syncedList);
        return successResponse(res, 200, responseMessage, syncedList);
      })
      .catch(() => successResponse(res, 200, responseMessage, updated));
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
