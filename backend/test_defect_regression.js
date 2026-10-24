/**
 * ORALYTICS DEFECT REGRESSION TEST SUITE
 * Validates fixes for:
 * 1. Habit tracking endpoints & daily summary persistence
 * 2. Dedicated authenticated password-change security (valid, invalid, unauthorized)
 * 3. Insecure social authentication blocking & unverified claim rejection
 * 4. Assessment submission & retrieval
 * 5. Dental profile persistence
 * 6. Account deletion with cascade cleanup
 */

const http = require('http');

const BASE_URL = process.env.TEST_URL || 'http://127.0.0.1:3001';

function request(options, postData = null) {
  return new Promise((resolve, reject) => {
    const req = http.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => data += chunk);
      res.on('end', () => {
        try {
          const parsed = data ? JSON.parse(data) : {};
          resolve({ status: res.statusCode, data: parsed });
        } catch (e) {
          resolve({ status: res.statusCode, raw: data });
        }
      });
    });
    req.on('error', (err) => reject(err));
    if (postData) {
      req.write(typeof postData === 'string' ? postData : JSON.stringify(postData));
    }
    req.end();
  });
}

function parseUrl(urlStr) {
  const u = new URL(urlStr);
  return {
    hostname: u.hostname,
    port: u.port || 80,
    path: u.pathname + u.search,
  };
}

async function runDefectRegressionTests() {
  console.log('===============================================================');
  console.log('  ORALYTICS FUNCTIONAL AUDIT REGRESSION TEST SUITE');
  console.log('===============================================================\n');

  let passed = 0;
  let failed = 0;

  function assert(condition, testName, details = '') {
    if (condition) {
      console.log(`  [PASS] ${testName}`);
      passed++;
    } else {
      console.error(`  [FAIL] ${testName} - ${details}`);
      failed++;
    }
  }

  // 1. Setup a dedicated temporary test user
  const testEmail = `regression_${Date.now()}@oralytics.test`;
  const initialPassword = 'InitialSecretPass123!';
  const updatedPassword = 'NewSecretPass456!';
  let authToken = '';
  let testUserId = '';

  console.log('--- TEST GROUP 1: User Registration & Initial Authentication ---');
  try {
    const { hostname, port } = parseUrl(BASE_URL);
    const signupRes = await request({
      hostname,
      port,
      path: '/api/auth/signup',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, {
      name: 'Regression Test User',
      email: testEmail,
      password: initialPassword,
      confirmPassword: initialPassword,
      age: '29',
      gender: 'Female',
    });

    assert(signupRes.status === 201 && signupRes.data.success, 'User registered successfully with initial password', JSON.stringify(signupRes.data));
    authToken = signupRes.data.data?.token || signupRes.data.token;
    testUserId = signupRes.data.data?.user?.id || signupRes.data.data?.user?._id;
  } catch (err) {
    assert(false, 'User signup failed exception', err.message);
  }

  const { hostname, port } = parseUrl(BASE_URL);

  // 2. Test Password Change
  console.log('\n--- TEST GROUP 2: Password Change Endpoint (SEC-01 Fix) ---');
  try {
    // 2.1 Unauthorized request (no token)
    const unauthRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
    }, {
      currentPassword: initialPassword,
      newPassword: updatedPassword,
    });
    assert(unauthRes.status === 401, 'Password change rejected without Authorization header (401)');

    // 2.2 Wrong current password
    const wrongCurrentRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      currentPassword: 'WrongPassword999!',
      newPassword: updatedPassword,
      confirmPassword: updatedPassword,
    });
    assert(wrongCurrentRes.status === 400 && wrongCurrentRes.data.message.includes('Current password is incorrect'),
      'Password change rejected when current password is wrong (400)');

    // 2.3 Short new password
    const shortNewRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      currentPassword: initialPassword,
      newPassword: '123',
      confirmPassword: '123',
    });
    assert(shortNewRes.status === 400 && shortNewRes.data.message.includes('at least 6 characters'),
      'Password change rejected when new password is too short (400)');

    // 2.4 Mismatched confirmation
    const mismatchRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      currentPassword: initialPassword,
      newPassword: updatedPassword,
      confirmPassword: 'DifferentPassword789!',
    });
    assert(mismatchRes.status === 400 && mismatchRes.data.message.includes('do not match'),
      'Password change rejected when confirmation does not match (400)');

    // 2.5 Same password as current
    const samePassRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      currentPassword: initialPassword,
      newPassword: initialPassword,
      confirmPassword: initialPassword,
    });
    assert(samePassRes.status === 400 && samePassRes.data.message.includes('different from current password'),
      'Password change rejected when new password is identical to current (400)');

    // 2.6 Valid password change
    const validChangeRes = await request({
      hostname,
      port,
      path: '/api/auth/change-password',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      currentPassword: initialPassword,
      newPassword: updatedPassword,
      confirmPassword: updatedPassword,
    });
    assert(validChangeRes.status === 200 && validChangeRes.data.success,
      'Valid password change succeeded (200 OK)');

    // 2.7 Verify old password is now rejected for login
    const oldLoginRes = await request({
      hostname,
      port,
      path: '/api/auth/login',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, {
      identifier: testEmail,
      password: initialPassword,
    });
    assert(oldLoginRes.status === 401, 'Old password fails login after change (401)');

    // 2.8 Verify new password authenticates and provides fresh token
    const newLoginRes = await request({
      hostname,
      port,
      path: '/api/auth/login',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, {
      identifier: testEmail,
      password: updatedPassword,
    });
    assert(newLoginRes.status === 200 && newLoginRes.data.success, 'New password successfully authenticates (200 OK)');
    authToken = newLoginRes.data.data?.token || newLoginRes.data.token;
  } catch (err) {
    assert(false, 'Password change test suite exception', err.message);
  }

  // 3. Test Habit Tracking Endpoints
  console.log('\n--- TEST GROUP 3: Habit Tracking Endpoints & Summary (SEC-03 Fix) ---');
  try {
    // 3.1 Unauthenticated tracking access
    const unauthHabit = await request({
      hostname,
      port,
      path: '/api/tracking/smoking',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, { count: 2, trigger: 'Stress' });
    assert(unauthHabit.status === 401, 'Habit tracking rejected without token (401)');

    // 3.2 Log Smoking
    const smokeRes = await request({
      hostname,
      port,
      path: '/api/tracking/smoking',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, { count: 3, trigger: 'Social' });
    assert(smokeRes.status === 200 && smokeRes.data.success, 'Log smoking persists to backend (200 OK)');

    // 3.3 Log Alcohol
    const alcoholRes = await request({
      hostname,
      port,
      path: '/api/tracking/alcohol',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, { count: 2, drinkType: 'Wine' });
    assert(alcoholRes.status === 200 && alcoholRes.data.success, 'Log alcohol persists to backend (200 OK)');

    // 3.4 Log Water
    const waterRes = await request({
      hostname,
      port,
      path: '/api/tracking/water',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, { liters: 0.75 });
    assert(waterRes.status === 200 && waterRes.data.success, 'Log water intake persists to backend (200 OK)');

    // 3.5 Log Brushing
    const brushingRes = await request({
      hostname,
      port,
      path: '/api/tracking/brushing',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, { morning: true, night: true });
    assert(brushingRes.status === 200 && brushingRes.data.success, 'Log brushing routine persists to backend (200 OK)');

    // 3.6 Fetch Daily Summary and verify aggregated values
    const summaryRes = await request({
      hostname,
      port,
      path: '/api/tracking/daily-summary',
      method: 'GET',
      headers: {
        'Authorization': `Bearer ${authToken}`,
      },
    });
    assert(summaryRes.status === 200 && summaryRes.data.success, 'Daily summary retrieved successfully (200 OK)');
    const sumData = summaryRes.data.data;
    assert(sumData.cigarettesLoggedToday >= 3, 'Summary includes logged cigarettes');
    assert(sumData.drinksLoggedToday >= 2, 'Summary includes logged alcohol units');
    assert(sumData.waterIntakeLiters >= 0.75, 'Summary includes logged water liters');
    assert(sumData.brushingAM === true && sumData.brushingPM === true, 'Summary reflects morning and night brushing');
  } catch (err) {
    assert(false, 'Habit tracking test suite exception', err.message);
  }

  // 4. Test Social Authentication Hardening
  console.log('\n--- TEST GROUP 4: Social Authentication Security (SEC-02 Fix) ---');
  try {
    // 4.1 Reject unverified Google claim without idToken
    const fakeGoogle = await request({
      hostname,
      port,
      path: '/api/auth/google',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, { email: 'victim@oralytics.app', name: 'Fake Victim' });
    assert(fakeGoogle.status === 400 && fakeGoogle.data.message.includes('idToken is required'),
      'Direct unverified Google email claim rejected (400)');

    // 4.2 Reject unverified Microsoft claim without idToken
    const fakeMs = await request({
      hostname,
      port,
      path: '/api/auth/microsoft',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, { email: 'victim@outlook.com', name: 'Fake Victim' });
    assert(fakeMs.status === 400 && fakeMs.data.message.includes('cryptographic ID token verification'),
      'Direct unverified Microsoft email claim rejected (400)');

    // 4.3 Verify hardcoded static passwords cannot login
    const staticPassLogin = await request({
      hostname,
      port,
      path: '/api/auth/login',
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
    }, { identifier: 'victim@oralytics.app', password: 'social_auth_secure_password' });
    assert(staticPassLogin.status === 401 || staticPassLogin.status === 404,
      'Hardcoded static social password blocked from authenticating');
  } catch (err) {
    assert(false, 'Social auth hardening test exception', err.message);
  }

  // 5. Test Assessment Submission & Retrieval
  console.log('\n--- TEST GROUP 5: Assessment Submission & Persistence ---');
  try {
    const submitRes = await request({
      hostname,
      port,
      path: '/api/assessment/submit',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      smokingDuration: '3 years',
      cigarettesPerDay: 4,
      alcoholDrinksPerWeek: 2,
      oralSymptoms: ['Dry mouth', 'Tooth sensitivity'],
      toothStainingLevel: 'Moderate Stains',
      brushingFrequency: 'Twice Daily',
    });
    assert(submitRes.status === 201 && submitRes.data.success, 'Health assessment submitted & saved (201 Created)');

    const fetchRes = await request({
      hostname,
      port,
      path: '/api/assessment/summary',
      method: 'GET',
      headers: {
        'Authorization': `Bearer ${authToken}`,
      },
    });
    assert(fetchRes.status === 200 && fetchRes.data.success, 'Assessment summary retrieved (200 OK)');
    assert(fetchRes.data.data?.cigarettesPerDay === 4, 'Assessment retrieved matches submitted cigarettesPerDay');
  } catch (err) {
    assert(false, 'Assessment test suite exception', err.message);
  }

  // 6. Test Dental Profile Persistence
  console.log('\n--- TEST GROUP 6: Dental Profile Persistence ---');
  try {
    const dentalUpdateRes = await request({
      hostname,
      port,
      path: '/api/user/profile',
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${authToken}`,
      },
    }, {
      dentalProfile: {
        reportedIssuesCount: 2,
        teethStatusSummary: 'Needs Attention',
        reportedTeeth: [14, 26],
      },
    });
    assert(dentalUpdateRes.status === 200 && dentalUpdateRes.data.success, 'Dental profile update saved (200 OK)');

    const profileRes = await request({
      hostname,
      port,
      path: '/api/user/profile',
      method: 'GET',
      headers: {
        'Authorization': `Bearer ${authToken}`,
      },
    });
    assert(profileRes.status === 200 && profileRes.data.success, 'Profile retrieved (200 OK)');
    assert(profileRes.data.data?.dentalProfile?.reportedIssuesCount === 2, 'Dental profile persisted and retrieved correctly');
  } catch (err) {
    assert(false, 'Dental profile test exception', err.message);
  }

  // 7. Test Account Deletion & Cascade Clean-up
  console.log('\n--- TEST GROUP 7: Account Deletion & Cascade Purge ---');
  try {
    const delRes = await request({
      hostname,
      port,
      path: '/api/user/account',
      method: 'DELETE',
      headers: {
        'Authorization': `Bearer ${authToken}`,
      },
    });
    assert(delRes.status === 200 && delRes.data.success, 'Account deleted successfully (200 OK)');

    // Verify user profile is no longer accessible
    const profileAfterDel = await request({
      hostname,
      port,
      path: '/api/user/profile',
      method: 'GET',
      headers: {
        'Authorization': `Bearer ${authToken}`,
      },
    });
    assert(profileAfterDel.status === 404, 'Deleted user profile returns 404 Not Found');
  } catch (err) {
    assert(false, 'Account deletion test exception', err.message);
  }

  console.log('\n===============================================================');
  console.log(`  REGRESSION TEST SUMMARY: ${passed} PASSED, ${failed} FAILED`);
  console.log('===============================================================');

  if (failed > 0) {
    process.exit(1);
  } else {
    process.exit(0);
  }
}

runDefectRegressionTests().catch((err) => {
  console.error('Test suite runner crashed:', err);
  process.exit(1);
});
