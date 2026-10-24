const http = require('http');

const BASE_URL = 'http://127.0.0.1:3000';

function makeRequest(path, method = 'GET', body = null, token = null) {
  return new Promise((resolve, reject) => {
    const url = new URL(path, BASE_URL);
    const options = {
      hostname: url.hostname,
      port: url.port,
      path: url.pathname + url.search,
      method: method,
      headers: {
        'Content-Type': 'application/json',
      }
    };

    if (token) {
      options.headers['Authorization'] = `Bearer ${token}`;
    }

    const req = http.request(options, (res) => {
      let responseBody = '';
      res.on('data', (chunk) => responseBody += chunk);
      res.on('end', () => {
        try {
          const parsed = JSON.parse(responseBody);
          resolve({ status: res.statusCode, body: parsed });
        } catch (e) {
          resolve({ status: res.statusCode, raw: responseBody });
        }
      });
    });

    req.on('error', (err) => reject(err));

    if (body) {
      req.write(JSON.stringify(body));
    }
    req.end();
  });
}

async function runFreeAppVerification() {
  console.log('==========================================================================');
  console.log('ORALYTICS — 100% FREE APPLICATION & ALL-FEATURE ACCESS TEST SUITE');
  console.log('==========================================================================\n');

  const testMatrix = [];

  try {
    // 1. Register test user
    const timestamp = Date.now();
    const userEmail = `free.user.${timestamp}@oralytics.app`;
    const userPhone = `+1555${Math.floor(100000 + Math.random() * 900000)}`;

    console.log(`[TEST 1] Registering User for Free Access (${userEmail})...`);
    const signupRes = await makeRequest('/api/auth/signup', 'POST', {
      name: 'Free Access User',
      email: userEmail,
      phone: userPhone,
      age: '30',
      gender: 'Non-binary',
      password: 'FreePassword123!',
      confirmPassword: 'FreePassword123!',
    });

    const token = signupRes.body?.data?.token;

    testMatrix.push({
      Test: '1. User Signup & JWT Issuance',
      Expected: '201 Created + Token Issued',
      Actual: `Status ${signupRes.status}, Token=${token ? 'YES' : 'NO'}`,
      Status: signupRes.status === 201 && token ? 'PASS' : 'FAIL'
    });

    // 2. Profile Access
    console.log('[TEST 2] Accessing Profile API without Paywall...');
    const profileRes = await makeRequest('/api/user/profile', 'GET', null, token);
    testMatrix.push({
      Test: '2. Profile API Access',
      Expected: '200 OK + Full Profile Data',
      Actual: `Status ${profileRes.status}, Name=${profileRes.body?.data?.name}`,
      Status: profileRes.status === 200 && profileRes.body?.data?.name ? 'PASS' : 'FAIL'
    });

    // 3. Oral Assessment Engine
    console.log('[TEST 3] Submitting Health Assessment without Premium Gate...');
    const assessmentRes = await makeRequest('/api/assessment/submit', 'POST', {
      brushingFrequency: 'Twice daily',
      flossingFrequency: 'Daily',
      gumBleeding: 'Never',
      toothSensitivity: 'None',
      smokingStatus: 'Non-smoker',
      alcoholConsumption: 'Occasional',
      sugarIntake: 'Low'
    }, token);
    const scoreVal = assessmentRes.body?.data?.assessment?.oralHealthScore ?? assessmentRes.body?.data?.aiReport?.oralHealthScore ?? assessmentRes.body?.data?.oralHealthScore;
    testMatrix.push({
      Test: '3. Oral Assessment Submission',
      Expected: '201 Created + Score Computed',
      Actual: `Status ${assessmentRes.status}, Score=${scoreVal}`,
      Status: (assessmentRes.status === 201 || assessmentRes.status === 200) && scoreVal !== undefined ? 'PASS' : 'FAIL'
    });

    // 4. Habit Tracking Unlocked
    console.log('[TEST 4] Logging Habit Data Unlocked...');
    const habitRes = await makeRequest('/api/tracking/water', 'POST', { liters: 2.0 }, token);
    testMatrix.push({
      Test: '4. Habit Tracking (Water Intake)',
      Expected: '200 OK + Summary Updated',
      Actual: `Status ${habitRes.status}, Water=${habitRes.body?.data?.summary?.waterIntakeLiters}L`,
      Status: habitRes.status === 200 ? 'PASS' : 'FAIL'
    });

    // 5. Recovery Analytics Unlocked
    console.log('[TEST 5] Accessing Recovery Analytics Unlocked...');
    const recoveryRes = await makeRequest('/api/recovery/smoking', 'GET', null, token);
    testMatrix.push({
      Test: '5. Recovery Analytics API',
      Expected: '200 OK + Analytics Data',
      Actual: `Status ${recoveryRes.status}`,
      Status: recoveryRes.status === 200 ? 'PASS' : 'FAIL'
    });

    // 6. PDF Report Stream Unlocked
    console.log('[TEST 6] Generating Binary PDF Report Unlocked...');
    const pdfRes = await makeRequest('/api/reports/export-pdf', 'GET', null, token);
    testMatrix.push({
      Test: '6. PDF Export Stream',
      Expected: '200 OK (Application/PDF)',
      Actual: `Status ${pdfRes.status}`,
      Status: pdfRes.status === 200 ? 'PASS' : 'FAIL'
    });

    // 7. AI Assistant Unlocked
    console.log('[TEST 7] Sending AI Assistant Prompt Unlocked...');
    const aiRes = await makeRequest('/api/ai/chat', 'POST', {
      message: 'How can I prevent tooth sensitivity naturally?'
    }, token);
    testMatrix.push({
      Test: '7. AI Assistant API',
      Expected: '200 OK + AI Guidance Response',
      Actual: `Status ${aiRes.status}, Response=${aiRes.body?.data?.response ? 'YES' : 'NO'}`,
      Status: aiRes.status === 200 && aiRes.body?.data?.response ? 'PASS' : 'FAIL'
    });

    // 8. Admin Endpoint Security Preserved
    console.log('[TEST 8] Verifying Admin Role Protection Intact...');
    const adminRes = await makeRequest('/api/admin/users', 'GET', null, token);
    testMatrix.push({
      Test: '8. Admin Endpoint Role Security',
      Expected: '403 Forbidden for Non-Admin User',
      Actual: `Status ${adminRes.status}`,
      Status: adminRes.status === 403 ? 'PASS' : 'FAIL'
    });

    console.log('\n==========================================================================');
    console.log('FREE APP VERIFICATION TEST MATRIX RESULTS:');
    console.log('==========================================================================');
    console.table(testMatrix);

    const failures = testMatrix.filter(t => t.Status !== 'PASS');
    if (failures.length > 0) {
      console.error(`\n❌ TEST SUITE FAILED WITH ${failures.length} FAILURE(S)`);
      process.exit(1);
    } else {
      console.log('\n✅ ALL 8 FREE APP VERIFICATION TESTS PASSED SUCCESSFULLY!');
      process.exit(0);
    }

  } catch (err) {
    console.error('Test Suite Error:', err.message);
    process.exit(1);
  }
}

runFreeAppVerification();
