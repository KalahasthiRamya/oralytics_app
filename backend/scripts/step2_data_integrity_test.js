const http = require('http');

const BASE_URL = 'http://127.0.0.1:3000/api';

const request = (method, endpoint, body = null, token = null) => {
  return new Promise((resolve, reject) => {
    const url = new URL(BASE_URL + endpoint);
    const postData = body ? JSON.stringify(body) : '';
    const startTime = Date.now();
    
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
        const latency = Date.now() - startTime;
        try {
          const parsed = JSON.parse(data);
          resolve({ status: res.statusCode, body: parsed, latency, headers: res.headers });
        } catch (e) {
          resolve({ status: res.statusCode, body: data, latency, headers: res.headers });
        }
      });
    });

    req.on('error', (err) => reject(err));
    if (body) req.write(postData);
    req.end();
  });
};

async function runStep2DataIntegrityAudit() {
  console.log("==========================================================================");
  console.log("ORALYTICS — STEP 2 END-TO-END BACKEND API & DATA INTEGRITY TEST SUITE");
  console.log("==========================================================================\n");

  const matrix = [];
  const timestamp = Date.now();

  // Create User A
  const emailA = `step2_user_a_${timestamp}@oralytics.app`;
  const passwordA = "Step2Pass123!";
  const signupA = await request('POST', '/auth/signup', {
    name: "Step 2 Audit User A",
    email: emailA,
    phone: `+1555${timestamp.toString().slice(-7)}`,
    age: "32",
    gender: "Male",
    password: passwordA,
    confirmPassword: passwordA,
  });
  const tokenA = signupA.body.data.token;

  // Create User B
  const emailB = `step2_user_b_${timestamp}@oralytics.app`;
  const passwordB = "Step2Pass123!";
  const signupB = await request('POST', '/auth/signup', {
    name: "Step 2 Audit User B",
    email: emailB,
    phone: `+1555${(timestamp + 1).toString().slice(-7)}`,
    age: "26",
    gender: "Female",
    password: passwordB,
    confirmPassword: passwordB,
  });
  const tokenB = signupB.body.data.token;

  // --------------------------------------------------------------------------
  // AREA 1: User Profile API Persistence
  // --------------------------------------------------------------------------
  console.log("[AREA 1] Testing User Profile Persistence & Retrieval...");
  const updateProfileA = await request('PUT', '/user/profile', {
    name: "Alex Johnson Modified",
    age: "33",
    gender: "Male",
  }, tokenA);

  const getProfileA = await request('GET', '/user/profile', null, tokenA);
  const profileSuccess = getProfileA.status === 200 && getProfileA.body.data?.name === "Alex Johnson Modified" && getProfileA.body.data?.age === "33";
  matrix.push({ Area: "1. User Profile API", Endpoint: "GET/PUT /api/user/profile", Expected: "Updated name & age persisted", Actual: `Status ${getProfileA.status}, Name=${getProfileA.body.data?.name}`, Status: profileSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 2: Health Assessment Persistence & Score Calculation
  // --------------------------------------------------------------------------
  console.log("[AREA 2] Submitting Health Assessment for User A...");
  const assessmentPayloadA = {
    brushingFrequency: 'Twice daily',
    flossingFrequency: 'Daily',
    mouthwashUse: 'Daily',
    gumBleeding: 'Occasionally',
    toothSensitivity: 'None',
    smokingStatus: 'Daily smoker',
    cigarettesPerDay: 8,
    yearsSmoking: 5,
    alcoholConsumption: 'Moderate drinker',
    drinksPerWeek: 4,
    sugarIntake: 'Moderate',
    dryMouthFrequency: 'Sometimes',
    lastDentalVisit: '6-12 months ago',
    dentalPain: 'None',
    existingConditions: ['Stains'],
  };

  const submitAssessmentA = await request('POST', '/assessment/submit', assessmentPayloadA, tokenA);
  const getAssessmentA = await request('GET', '/assessment/summary', null, tokenA);
  const assessmentSuccess = (submitAssessmentA.status === 201 || submitAssessmentA.status === 200) && getAssessmentA.status === 200 && getAssessmentA.body.data?.oralHealthScore != null;
  matrix.push({ Area: "2. Health Assessment", Endpoint: "POST/GET /api/assessment", Expected: "Assessment saved & score computed", Actual: `Status ${getAssessmentA.status}, Score=${getAssessmentA.body.data?.oralHealthScore}`, Status: assessmentSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 3: Habit Tracking Persistence (Smoking, Alcohol, Water, Brushing)
  // --------------------------------------------------------------------------
  console.log("[AREA 3] Logging Habits for User A...");
  await request('POST', '/tracking/smoking', { count: 3, trigger: 'Stress' }, tokenA);
  await request('POST', '/tracking/alcohol', { units: 2, beverageType: 'Beer' }, tokenA);
  await request('POST', '/tracking/water', { liters: 1.5 }, tokenA);
  await request('POST', '/tracking/brushing', { durationSeconds: 120, timeOfDay: 'Morning' }, tokenA);

  const getDailySummaryA = await request('GET', '/tracking/daily-summary', null, tokenA);
  const trackingSuccess = getDailySummaryA.status === 200 && 
    getDailySummaryA.body.data?.cigarettesLoggedToday === 3 && 
    getDailySummaryA.body.data?.drinksLoggedToday === 2 && 
    getDailySummaryA.body.data?.waterIntakeLiters === 1.5;
  
  matrix.push({ Area: "3. Habit Tracking", Endpoint: "POST/GET /api/tracking", Expected: "Cig=3, Alc=2, H2O=1.5", Actual: `Status ${getDailySummaryA.status}, Cig=${getDailySummaryA.body.data?.cigarettesLoggedToday}, H2O=${getDailySummaryA.body.data?.waterIntakeLiters}L`, Status: trackingSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 4: Smoking & Alcohol Recovery Calculations
  // --------------------------------------------------------------------------
  console.log("[AREA 4] Verifying Recovery Calculations...");
  const smokingRecA = await request('GET', '/recovery/smoking', null, tokenA);
  const alcoholRecA = await request('GET', '/recovery/alcohol', null, tokenA);
  const recoverySuccess = smokingRecA.status === 200 && alcoholRecA.status === 200 && smokingRecA.body.data?.moneySaved != null && alcoholRecA.body.data?.unitsSaved != null;
  matrix.push({ Area: "4. Recovery Analytics", Endpoint: "GET /api/recovery/*", Expected: "Calculated money saved & units saved", Actual: `Status ${smokingRecA.status}, Smoking Saved=$${smokingRecA.body.data?.moneySaved}, Alcohol Units Saved=${alcoholRecA.body.data?.unitsSaved}`, Status: recoverySuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 5: Analytics & Weekly Reports API
  // --------------------------------------------------------------------------
  console.log("[AREA 5] Fetching Weekly Reports...");
  const weeklyReportA = await request('GET', '/reports/weekly', null, tokenA);
  const reportSuccess = weeklyReportA.status === 200 && weeklyReportA.body.data?.overallScore != null;
  matrix.push({ Area: "5. Weekly Reports", Endpoint: "GET /api/reports/weekly", Expected: "7-day trend metrics returned", Actual: `Status ${weeklyReportA.status}, OverallScore=${weeklyReportA.body.data?.overallScore}`, Status: reportSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 6: PDF Report Export API
  // --------------------------------------------------------------------------
  console.log("[AREA 6] Testing PDF Report Export...");
  const pdfReportA = await request('GET', '/reports/export-pdf', null, tokenA);
  const pdfSuccess = pdfReportA.status === 200 && pdfReportA.headers['content-type'] === 'application/pdf';
  matrix.push({ Area: "6. PDF Export API", Endpoint: "GET /api/reports/export-pdf", Expected: "Binary PDF stream returned", Actual: `Status ${pdfReportA.status}, Content-Type=${pdfReportA.headers['content-type']}`, Status: pdfSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 7: Generative AI Assistant & Isolation
  // --------------------------------------------------------------------------
  console.log("[AREA 7] Sending AI Chat Message & Fetching Chat History...");
  const aiChatA = await request('POST', '/ai/chat', { prompt: "How do I prevent gum bleeding?" }, tokenA);
  const aiHistoryA = await request('GET', '/ai/history', null, tokenA);
  const aiSuccess = aiChatA.status === 200 && aiHistoryA.status === 200 && aiHistoryA.body.data?.length > 0;
  matrix.push({ Area: "7. AI Assistant API", Endpoint: "POST/GET /api/ai/*", Expected: "Medical guidance & chat stored", Actual: `Status ${aiChatA.status}, History count=${aiHistoryA.body.data?.length}`, Status: aiSuccess ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // AREA 8: Account Switching & Isolation Audit
  // --------------------------------------------------------------------------
  console.log("[AREA 8] Auditing User B Isolation from User A Data...");
  const dailySummaryB = await request('GET', '/tracking/daily-summary', null, tokenB);
  const aiHistoryB = await request('GET', '/ai/history', null, tokenB);
  const isolationSuccess = dailySummaryB.body.data?.cigarettesLoggedToday === 0 && (aiHistoryB.body.data?.length || 0) === 0;
  matrix.push({ Area: "8. Account Isolation", Endpoint: "GET /api/tracking & /ai", Expected: "User B receives 0 User A data", Actual: `User B Cigarettes=${dailySummaryB.body.data?.cigarettesLoggedToday}, AI Hist=${aiHistoryB.body.data?.length}`, Status: isolationSuccess ? "PASS" : "FAIL" });

  console.log("\n==========================================================================");
  console.log("STEP 2 END-TO-END DATA INTEGRITY TEST MATRIX RESULTS:");
  console.log("==========================================================================");
  console.table(matrix);
}

runStep2DataIntegrityAudit().catch(console.error);
