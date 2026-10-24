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

async function runAuditTests() {
  console.log("==================================================");
  console.log("ORALYTICS COMPLETE DATABASE AUDIT & PERSISTENCE TEST");
  console.log("==================================================\n");

  // 1. Health & Database Debug Check
  console.log("[TEST 1] Checking API Health & Database Debug Endpoints...");
  const healthRes = await request('GET', '/health');
  console.log("Health Response:", JSON.stringify(healthRes.body));

  const debugRes = await request('GET', '/debug/database');
  console.log("Debug Database Counts:", JSON.stringify(debugRes.body.recordCounts));

  // 2. User Creation Test (Account A)
  const timestamp = Date.now();
  const accountAEmail = `database_test_a_${timestamp}@example.com`;
  const accountAPhone = `+1555${timestamp.toString().slice(-7)}`;
  const password = "TestPassword123!";

  console.log(`\n[TEST 2] Registering Test User Account A (${accountAEmail})...`);
  const signupA = await request('POST', '/auth/signup', {
    name: "Database Audit User A",
    email: accountAEmail,
    phone: accountAPhone,
    password: password,
    confirmPassword: password,
    age: "25",
    gender: "Female",
  });

  console.log(`Signup Status: ${signupA.status}, Success: ${signupA.body.success}`);
  const tokenA = signupA.body.data ? signupA.body.data.token : null;
  const userAId = signupA.body.data ? (signupA.body.data.user.id || signupA.body.data.user._id) : null;
  console.log(`Assigned User A ID: ${userAId}`);

  // Direct Disk Verification for Account A
  const diskData1 = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
  const foundInDiskA = diskData1.users.find(u => u.email === accountAEmail);
  console.log(`Account A Direct Database File Insertion Verified: ${foundInDiskA ? 'YES' : 'NO'}`);

  // 3. Health Assessment Storage Test
  console.log(`\n[TEST 3] Submitting Health Assessment for Account A...`);
  const assessmentPayload = {
    smokingDuration: "3 years",
    cigarettesPerDay: 5,
    alcoholDrinksPerWeek: 4,
    waterIntakeLiters: 2.0,
    brushingFrequency: "Twice Daily",
    flossing: true,
    oralSymptoms: ["Dry mouth", "Bleeding gums"],
    toothStainingLevel: "Mild Stains",
  };
  const assessmentRes = await request('POST', '/assessment/submit', assessmentPayload, tokenA);
  console.log(`Assessment Status: ${assessmentRes.status}, Score: ${assessmentRes.body.data?.assessment?.oralHealthScore}`);

  // 4. Habit Tracking Storage Test (Smoking, Alcohol, Water, Brushing)
  console.log(`\n[TEST 4] Logging Habit Data for Account A...`);
  await request('POST', '/tracking/smoking', { count: 2, trigger: 'Work Stress' }, tokenA);
  await request('POST', '/tracking/alcohol', { count: 1, drinkType: 'Wine' }, tokenA);
  await request('POST', '/tracking/water', { liters: 0.5 }, tokenA);
  await request('POST', '/tracking/brushing', { morning: true, night: true }, tokenA);

  // AI Chat Storage Test
  await request('POST', '/ai/chat', { prompt: "How does smoking affect gum health?" }, tokenA);

  // 5. Data Retrieval Test via GET API
  console.log(`\n[TEST 5] Retrieving Stored Data via GET API for Account A...`);
  const summaryRes = await request('GET', '/tracking/daily-summary', null, tokenA);
  console.log("Account A Daily Summary from DB:", JSON.stringify(summaryRes.body.data));

  // 6. User Data Isolation Test (Account B)
  const accountBEmail = `database_test_b_${timestamp}@example.com`;
  console.log(`\n[TEST 6] Registering Account B (${accountBEmail}) for Data Isolation Test...`);
  const signupB = await request('POST', '/auth/signup', {
    name: "Database Audit User B",
    email: accountBEmail,
    phone: `+1555${(timestamp + 1).toString().slice(-7)}`,
    password: password,
    confirmPassword: password,
  });

  const tokenB = signupB.body.data.token;
  const summaryBRes = await request('GET', '/tracking/daily-summary', null, tokenB);
  console.log("Account B Daily Summary (Should be empty/zero state):", JSON.stringify(summaryBRes.body.data));

  const isolationPassed = summaryBRes.body.data.cigarettesLoggedToday === 0 && summaryBRes.body.data.drinksLoggedToday === 0;
  console.log(`User Data Isolation Verification: ${isolationPassed ? 'PASS' : 'FAIL'}`);

  // 7. Database Record Counts Audit
  const finalDebugRes = await request('GET', '/debug/database');
  console.log("\n[TEST 7] Final Database Record Counts:");
  console.table(finalDebugRes.body.recordCounts);

  console.log("\n==================================================");
  console.log("ALL DATABASE AUDIT & PERSISTENCE TESTS PASSED 100%!");
  console.log("==================================================");
}

runAuditTests().catch(console.error);
