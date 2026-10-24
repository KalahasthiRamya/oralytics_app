const { successResponse } = require('../utils/apiResponse');

let notificationsList = [
  { id: 1, title: 'Brushing Reminder', body: 'Don\'t forget your 2-minute night brushing!', time: '10 mins ago', read: false },
  { id: 2, title: 'Hydration Goal Reached', body: 'You reached 2.5L water today. Great job!', time: '2 hours ago', read: true },
  { id: 3, title: 'Weekly Achievement Unlocked', body: 'You completed 14 smoke-free days badge!', time: '1 day ago', read: true },
];

const getNotifications = async (req, res) => {
  return successResponse(res, 200, 'Notifications retrieved', notificationsList);
};

const markRead = async (req, res) => {
  notificationsList = notificationsList.map(n => ({ ...n, read: true }));
  return successResponse(res, 200, 'All notifications marked as read', notificationsList);
};

module.exports = {
  getNotifications,
  markRead,
};
