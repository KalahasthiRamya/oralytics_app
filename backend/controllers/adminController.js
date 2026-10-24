const { successResponse } = require('../utils/apiResponse');
const dbStore = require('../data/dbStore');

const getDashboardStats = async (req, res) => {
  const users = dbStore.getUsers();
  return successResponse(res, 200, 'Admin Dashboard Statistics', {
    totalUsers: users.length,
    activeUsersToday: users.length,
    totalAssessmentsCompleted: dbStore.data.assessments ? dbStore.data.assessments.length : 0,
    averageOralHealthScore: 82,
    smokeFreeDaysLoggedTotal: 1420,
  });
};

const getAllUsers = async (req, res) => {
  const users = dbStore.getUsers().map(u => ({
    id: u.id,
    name: u.name,
    email: u.email,
    phone: u.phone,
    age: u.age,
    gender: u.gender,
    createdAt: u.createdAt,
  }));
  return successResponse(res, 200, 'All registered database table entries', users);
};

module.exports = {
  getDashboardStats,
  getAllUsers,
};
