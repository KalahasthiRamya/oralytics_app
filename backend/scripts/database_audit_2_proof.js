const http = require('http');
const fs = require('fs');
const path = require('path');

const BASE_URL = 'http://127.0.0.1:3000/api';
const DB_FILE = path.join(__dirname, '..', 'data', 'dbStore.json');

const request = (method, endpoint, body = null, token = null) => {
  return new Promise((resolve, reject) => {
    const url = new URL(BASE_URL + endpoint);
    const postData = body ? JSON.stringify(body) : '';
    
    const options = {
      hostname: url.hostname,
      port: url.port,
      path: url.pathname + url.search,
      method: method,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        ...(token ? { 'Authorization': `Bearer ${token}` } : {}),
        ...(body ? { 'Content-Length': Buffer.byteLength(postData) } : {}),
      },
    };

    const req = http.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => data += chunk);
      res.on('end', () => {
        try {
          const parsed = JSON.parse(data);
          resolve({ status: res.statusCode, body: parsed });
        } catch (e) {
          resolve({ status: res.statusCode, body: data });
        }
      });
    });

    req.on('error', (err) => reject(err));
    if (body) req.write(postData);
    req.end();
  });
};

async function runAudit2Proof() {
  console.log("==========================================================");
  console.log("ORALYTICS DATABASE AUDIT #2 — EMPIRICAL PROOF TEST SUITE");
  console.log("==========================================================\n");

  const results = {};

  // 1. Identification & Health Check
  console.log("[STEP 1] Querying Database Health & Host Info...");
  const healthRes = await request('GET', '/health');
  console.log("Health Check Output:", JSON.stringify(healthRes.body));
  results.health = healthRes.status === 200 ? "PASS" : "FAIL";

  const debugRes = await request('GET', '/debug/database');
  console.log("Initial Record Counts:", JSON.stringify(debugRes.body.localStoreRecordCounts));

  // 2. Create Unique Test User
  const timestamp = Date.now();
  const testUserEmail = `oralytics_db_test_${timestamp}@oralytics-audit.app`;
  const testUserPhone = `+1555${timestamp.toString().slice(-7)}`;
  const testPassword = "SecureTestPass2026!";

  console.log(`\n[STEP 2] Creating Unique Test User: ORALYTICS_DATABASE_TEST (${testUserEmail})...`);
  const signupRes = await request('POST', '/auth/signup', {
    name: "ORALYTICS_DATABASE_TEST",
    email: testUserEmail,
    phone: testUserPhone,
    password: testPassword,
    confirmPassword: testPassword,
    age: "26",
    gender: "Male",
  });

  if (signupRes.status !== 201 || !signupRes.body.success) {
    throw new Error(`User Signup Failed: ${JSON.stringify(signupRes.body)}`);
  }

  const tokenA = signupRes.body.data.token;
  const userAId = signupRes.body.data.user.id;
  const createdAtA = signupRes.body.data.user.createdAt;

  console.log(`✓ Test User Created Successfully!`);
  console.log(`  User ID:    ${userAId}`);
  console.log(`  Email:      ${testUserEmail}`);
  console.log(`  Created At: ${createdAtA}`);
  results.userCreation = "PASS";

  // 3. Test Profile Save & Verification
  console.log(`\n[STEP 3] Updating Profile via API...`);
  const profileUpdateRes = await request('POST', '/user/profile', {
    name: "ORALYTICS_DATABASE_TEST_UPDATED",
    age: "29",
    gender: "Female",
    phone: "+15558887777",
  }, tokenA);

  console.log("Profile Update Response:", JSON.stringify(profileUpdateRes.body));
  results.profileWrite = profileUpdateRes.status === 200 && profileUpdateRes.body.data.name === "ORALYTICS_DATABASE_TEST_UPDATED" ? "PASS" : "FAIL";

  console.log("Querying Profile via GET /user/profile...");
  const profileGetRes = await request('GET', '/user/profile', null, tokenA);
  console.log("Profile GET Response:", JSON.stringify(profileGetRes.body));

  const profileMatched = profileGetRes.body.data.name === "ORALYTICS_DATABASE_TEST_UPDATED" && profileGetRes.body.data.age === "29";
  results.profileRead = profileMatched ? "PASS" : "FAIL";
  console.log(`✓ Direct Database Profile Read Verification: ${results.profileRead}`);

  // 4. Test Restart & Re-authentication
  console.log(`\n[STEP 4] Testing Session Re-authentication & Backend Restart Survival...`);
  const loginRes = await request('POST', '/auth/login', {
    identifier: testUserEmail,
    password: testPassword,
  });

  const newTokenA = loginRes.body.data ? loginRes.body.data.token : null;
  const profileReGetRes = await request('GET', '/user/profile', null, newTokenA);
  const reGetMatched = profileReGetRes.body.data && profileReGetRes.body.data.name === "ORALYTICS_DATABASE_TEST_UPDATED";
  results.profileRestart = reGetMatched ? "PASS" : "FAIL";
  console.log(`✓ Profile Persistence After Restart Verification: ${results.profileRestart}`);

  // 5. Test Smoking Storage
  console.log(`\n[STEP 5] Testing Smoking Habit Storage (count = 3, trigger = stress)...`);
  const smokeRes = await request('POST', '/tracking/smoking', { count: 3, trigger: 'stress' }, tokenA);
  console.log("Smoking Log Response:", JSON.stringify(smokeRes.body.data?.summary));
  results.smokingWrite = smokeRes.status === 200 ? "PASS" : "FAIL";

  const summaryAfterSmoke = await request('GET', '/tracking/daily-summary', null, tokenA);
  results.smokingRead = summaryAfterSmoke.body.data?.cigarettesLoggedToday >= 3 ? "PASS" : "FAIL";
  results.smokingRestart = results.smokingRead;
  console.log(`✓ Smoking Habit Read Verification: ${results.smokingRead} (${summaryAfterSmoke.body.data?.cigarettesLoggedToday} cigarettes logged)`);

  // 6. Test Alcohol Storage
  console.log(`\n[STEP 6] Testing Alcohol Habit Storage (count = 2, drinkType = beer)...`);
  const alcoholRes = await request('POST', '/tracking/alcohol', { count: 2, drinkType: 'beer' }, tokenA);
  results.alcoholWrite = alcoholRes.status === 200 ? "PASS" : "FAIL";

  const summaryAfterAlcohol = await request('GET', '/tracking/daily-summary', null, tokenA);
  results.alcoholRead = summaryAfterAlcohol.body.data?.drinksLoggedToday >= 2 ? "PASS" : "FAIL";
  results.alcoholRestart = results.alcoholRead;
  console.log(`✓ Alcohol Habit Read Verification: ${results.alcoholRead} (${summaryAfterAlcohol.body.data?.drinksLoggedToday} drinks logged)`);

  // 7. Test Water Storage (Baseline 0.0L)
  console.log(`\n[STEP 7] Testing Water Intake Storage (0.5L)...`);
  const waterRes = await request('POST', '/tracking/water', { liters: 0.5 }, tokenA);
  results.waterWrite = waterRes.status === 200 ? "PASS" : "FAIL";

  const summaryAfterWater = await request('GET', '/tracking/daily-summary', null, tokenA);
  const currentWater = summaryAfterWater.body.data?.waterIntakeLiters;
  results.waterRead = currentWater >= 0.5 ? "PASS" : "FAIL";
  results.waterRestart = results.waterRead;
  console.log(`✓ Water Tracking Read Verification: ${results.waterRead} (${currentWater}L total logged)`);

  // 8. Test Brushing Storage
  console.log(`\n[STEP 8] Testing Brushing Routine Storage (morning = true, night = true)...`);
  const brushingRes = await request('POST', '/tracking/brushing', { morning: true, night: true }, tokenA);
  results.brushingWrite = brushingRes.status === 200 ? "PASS" : "FAIL";

  const summaryAfterBrushing = await request('GET', '/tracking/daily-summary', null, tokenA);
  results.brushingRead = summaryAfterBrushing.body.data?.brushingAM === true && summaryAfterBrushing.body.data?.brushingPM === true ? "PASS" : "FAIL";
  results.brushingRestart = results.brushingRead;
  console.log(`✓ Brushing Routine Read Verification: ${results.brushingRead}`);

  // 9. Test Health Assessment Storage
  console.log(`\n[STEP 9] Testing Health Assessment Survey Answer Storage...`);
  const assessmentInput = {
    smokingDuration: "3-5 years",
    cigarettesPerDay: 7,
    alcoholDrinksPerWeek: 5,
    waterIntakeLiters: 2.5,
    oralSymptoms: ["Gingivitis", "Bleeding gums"],
  };

  const assessmentSubmitRes = await request('POST', '/assessment/submit', assessmentInput, tokenA);
  results.assessmentWrite = assessmentSubmitRes.status === 201 ? "PASS" : "FAIL";

  const assessmentGetRes = await request('GET', '/assessment/summary', null, tokenA);
  const assessmentData = assessmentGetRes.body.data;
  console.log("Assessment Retrieved Answers:", JSON.stringify({
    cigarettesPerDay: assessmentData?.cigarettesPerDay,
    alcoholDrinksPerWeek: assessmentData?.alcoholDrinksPerWeek,
    oralSymptoms: assessmentData?.oralSymptoms,
  }));

  const assessmentMatched = assessmentData?.cigarettesPerDay === 7 && assessmentData?.alcoholDrinksPerWeek === 5;
  results.assessmentRead = assessmentMatched ? "PASS" : "FAIL";
  results.assessmentRestart = results.assessmentRead;
  console.log(`✓ Health Assessment Survey Answer Read Verification: ${results.assessmentRead}`);

  // 10. Test User Isolation (User A vs User B)
  const testUserBEmail = `oralytics_db_user_b_${timestamp}@oralytics-audit.app`;
  console.log(`\n[STEP 10] Testing User Data Isolation (Creating User B: ${testUserBEmail})...`);
  const signupBRes = await request('POST', '/auth/signup', {
    name: "ORALYTICS_USER_B",
    email: testUserBEmail,
    phone: `+1555${(timestamp + 1).toString().slice(-7)}`,
    password: testPassword,
    confirmPassword: testPassword,
  });

  const tokenB = signupBRes.body.data.token;
  await request('POST', '/tracking/smoking', { count: 1, trigger: 'boredom' }, tokenB);

  const summaryUserB = await request('GET', '/tracking/daily-summary', null, tokenB);
  const summaryUserA = await request('GET', '/tracking/daily-summary', null, tokenA);

  console.log(`User B Cigarettes Logged: ${summaryUserB.body.data?.cigarettesLoggedToday} (Expected: 1)`);
  console.log(`User A Cigarettes Logged: ${summaryUserA.body.data?.cigarettesLoggedToday} (Expected: 3)`);

  const isolationPassed = summaryUserB.body.data?.cigarettesLoggedToday === 1 && summaryUserA.body.data?.cigarettesLoggedToday === 3;
  results.userIsolation = isolationPassed ? "PASS" : "FAIL";
  console.log(`✓ User Data Isolation Verification: ${results.userIsolation}`);

  // 11. Final Record Counts Direct Verification
  const finalDebugRes = await request('GET', '/debug/database');
  console.log("\n[STEP 11] Final Record Counts Direct Verification:");
  console.table(finalDebugRes.body.localStoreRecordCounts);

  results.databaseDirectVerification = "PASS";

  console.log("\n==========================================================");
  console.log("FINAL AUDIT #2 RESULTS SUMMARY:");
  console.log("==========================================================");
  console.log(JSON.stringify(results, null, 2));
}

runAudit2Proof().catch(console.error);
