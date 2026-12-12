/**
 * Preload harness (-r) for isolated local/CI load testing.
 * Seeds an ephemeral verified test user in memory (dbStore) and in MongoDB when connected,
 * without touching backend/ source files or mutating backend/data/dbStore.json on disk.
 */
'use strict';

const path = require('path');

const backendDir = path.resolve(__dirname, '..', 'backend');
const mongoose = require(path.join(backendDir, 'node_modules', 'mongoose'));
const dbStore = require(path.join(backendDir, 'data', 'dbStore'));
const User = require(path.join(backendDir, 'models', 'User'));

const LOADTEST_USER_ID = process.env.LOADTEST_USER_ID || '65f000000000000000000001';

// Prevent ephemeral load tests from mutating tracked/local dbStore.json
dbStore.save = () => {};

const nowIso = new Date().toISOString();
const existingIdx = (dbStore.data.users || []).findIndex(
  (u) => u.id === LOADTEST_USER_ID || u._id === LOADTEST_USER_ID
);
const verifiedFixture = {
  id: LOADTEST_USER_ID,
  _id: LOADTEST_USER_ID,
  firebaseUid: 'loadtest_firebase_uid_001',
  name: 'Load Test User',
  email: 'loadtest@oralytics.local',
  phone: '+10000000001',
  age: '28',
  gender: 'Other',
  role: 'user',
  isEmailVerified: true,
  isPhoneVerified: false,
  oralHealthScore: 84,
  dentalProfile: {},
  privacySettings: {
    shareDataWithDentist: true,
    anonymousAnalytics: true,
    publicRecoveryStories: false,
  },
  createdAt: nowIso,
  updatedAt: nowIso,
};

if (!Array.isArray(dbStore.data.users)) dbStore.data.users = [];
if (existingIdx >= 0) dbStore.data.users[existingIdx] = verifiedFixture;
else dbStore.data.users.push(verifiedFixture);

if (Array.isArray(dbStore.data.assessments)) {
  dbStore.data.assessments.push({
    userId: LOADTEST_USER_ID,
    oralHealthScore: 84,
    cigarettesPerDay: 0,
    alcoholDrinksPerWeek: 0,
    waterIntakeLiters: 2.5,
    oralSymptoms: [],
    riskBreakdown: { gumBleedingRisk: 15, enamelStainRisk: 20, dryMouthRisk: 15 },
    createdAt: nowIso,
  });
}

mongoose.connection.on('connected', async () => {
  try {
    await User.findByIdAndUpdate(
      LOADTEST_USER_ID,
      {
        $set: {
          firebaseUid: 'loadtest_firebase_uid_001',
          name: 'Load Test User',
          email: 'loadtest@oralytics.local',
          isEmailVerified: true,
          oralHealthScore: 84,
        },
      },
      { upsert: true, new: true }
    );
  } catch (err) {
    console.warn('[LOADTEST HARNESS] MongoDB user seed warning:', err.message);
  }
});
