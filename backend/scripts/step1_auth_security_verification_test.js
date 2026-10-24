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

async function runStep1AuthSecurityVerification() {
  console.log("==========================================================================");
  console.log("ORALYTICS — STEP 1 MICROSOFT AUTHENTICATION & SECURITY TEST SUITE");
  console.log("==========================================================================\n");

  const matrix = [];
  const timestamp = Date.now();
  const passwordA = "SecPassA123!";
  const passwordB = "SecPassB123!";
  const emailA = `step1_user_a_${timestamp}@oralytics.app`;
  const phoneA = `+1555${timestamp.toString().slice(-7)}`;
  const emailB = `step1_user_b_${timestamp}@oralytics.app`;
  const phoneB = `+1555${(timestamp + 1).toString().slice(-7)}`;
  const msEmail = `ms_user_${timestamp}@outlook.com`;

  // --------------------------------------------------------------------------
  // TEST 1: Full Sign-Up with Mandatory Age & Gender
  // --------------------------------------------------------------------------
  console.log("[TEST 1] Registering User A with Name, Email, Phone, Age (29), Gender (Female)...");
  const signupA = await request('POST', '/auth/signup', {
    name: "Security Audit User A",
    email: emailA,
    phone: phoneA,
    age: "29",
    gender: "Female",
    password: passwordA,
    confirmPassword: passwordA,
  });

  const userAData = signupA.body.data ? signupA.body.data.user : null;
  const tokenA = signupA.body.data ? signupA.body.data.token : null;

  const ageGenderSaved = userAData && userAData.age === "29" && userAData.gender === "Female";
  matrix.push({ Test: "1. New User Signup with Age/Gender", Expected: "201 Created + Age/Gender Saved", Actual: `Status ${signupA.status}, Age=${userAData?.age}`, Status: (signupA.status === 201 && ageGenderSaved) ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 2: Duplicate Email & Phone Prevention
  // --------------------------------------------------------------------------
  console.log("[TEST 2] Testing Duplicate Email & Phone Rejection...");
  const dupEmail = await request('POST', '/auth/signup', {
    name: "Dup User",
    email: emailA,
    phone: `+15559999999`,
    age: "30",
    gender: "Male",
    password: passwordA,
    confirmPassword: passwordA,
  });
  matrix.push({ Test: "2. Duplicate Email Prevention", Expected: "400 Bad Request", Actual: `Status ${dupEmail.status}`, Status: dupEmail.status === 400 ? "PASS" : "FAIL" });

  const dupPhone = await request('POST', '/auth/signup', {
    name: "Dup Phone User",
    email: `unique_${timestamp}@oralytics.app`,
    phone: phoneA,
    age: "30",
    gender: "Male",
    password: passwordA,
    confirmPassword: passwordA,
  });
  matrix.push({ Test: "3. Duplicate Phone Prevention", Expected: "400 Bad Request", Actual: `Status ${dupPhone.status}`, Status: dupPhone.status === 400 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 3: Login Matrix Checks
  // --------------------------------------------------------------------------
  console.log("[TEST 3] Running Login Matrix Tests...");
  const validLoginA = await request('POST', '/auth/login', { identifier: emailA, password: passwordA });
  matrix.push({ Test: "4. Correct Email + Password Login", Expected: "200 OK + JWT Issued", Actual: `Status ${validLoginA.status}`, Status: validLoginA.status === 200 ? "PASS" : "FAIL" });

  const wrongPassLogin = await request('POST', '/auth/login', { identifier: emailA, password: "WrongPassword999!" });
  const wrongPassRejected = wrongPassLogin.status === 401 && !wrongPassLogin.body.data?.token;
  matrix.push({ Test: "5. Correct Email + Wrong Password", Expected: "401 Unauthorized (No JWT)", Actual: `Status ${wrongPassLogin.status}`, Status: wrongPassRejected ? "PASS" : "FAIL" });

  const nonExistentLogin = await request('POST', '/auth/login', { identifier: `nonexistent_${timestamp}@oralytics.app`, password: "AnyPassword123!" });
  const nonExistentRejected = (nonExistentLogin.status === 404 || nonExistentLogin.status === 401) && !nonExistentLogin.body.data?.token;
  matrix.push({ Test: "6. Non-existing Email Login", Expected: "404/401 Rejected (No JWT)", Actual: `Status ${nonExistentLogin.status}`, Status: nonExistentRejected ? "PASS" : "FAIL" });

  const phoneLoginA = await request('POST', '/auth/login', { identifier: phoneA, password: passwordA });
  matrix.push({ Test: "7. Phone Number Login", Expected: "200 OK + JWT", Actual: `Status ${phoneLoginA.status}`, Status: phoneLoginA.status === 200 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 4: Microsoft Sign-In Authentication Tests
  // --------------------------------------------------------------------------
  console.log("[TEST 4] Testing Microsoft Sign-In Authentication...");
  const msAuthValid = await request('POST', '/auth/microsoft', { email: msEmail, name: "MS Test User" });
  const msToken = msAuthValid.body.data?.token;
  const msAuthSuccess = msAuthValid.status === 200 && msToken != null;
  matrix.push({ Test: "8. Valid Microsoft Sign-In", Expected: "200 OK + Oralytics JWT", Actual: `Status ${msAuthValid.status}`, Status: msAuthSuccess ? "PASS" : "FAIL" });

  const msAuthAccountLink = await request('POST', '/auth/microsoft', { email: msEmail, name: "MS Test User" });
  const msLinkSuccess = msAuthAccountLink.status === 200 && msAuthAccountLink.body.data?.user?.email === msEmail;
  matrix.push({ Test: "9. Microsoft Account Linking (Existing User)", Expected: "200 OK + Existing User Retrived", Actual: `Status ${msAuthAccountLink.status}`, Status: msLinkSuccess ? "PASS" : "FAIL" });

  const msAuthInvalid = await request('POST', '/auth/microsoft', { email: "invalid_email", name: "Bad MS" });
  matrix.push({ Test: "10. Invalid Microsoft Credential", Expected: "400 Bad Request", Actual: `Status ${msAuthInvalid.status}`, Status: msAuthInvalid.status === 400 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 5: JWT Token Security Audits
  // --------------------------------------------------------------------------
  console.log("[TEST 5] Testing JWT Header Audits...");
  const noTokenReq = await request('GET', '/user/profile');
  matrix.push({ Test: "11. Missing JWT Authorization", Expected: "401 Unauthorized", Actual: `Status ${noTokenReq.status}`, Status: noTokenReq.status === 401 ? "PASS" : "FAIL" });

  const invalidTokenReq = await request('GET', '/user/profile', null, "invalid_random_bearer_token");
  matrix.push({ Test: "12. Invalid / Malformed JWT", Expected: "401 Unauthorized", Actual: `Status ${invalidTokenReq.status}`, Status: invalidTokenReq.status === 401 ? "PASS" : "FAIL" });

  const tamperedTokenReq = await request('GET', '/user/profile', null, "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpZCI6IjEyMyJ9.FakeSig");
  matrix.push({ Test: "13. Tampered JWT Signature", Expected: "401 Unauthorized", Actual: `Status ${tamperedTokenReq.status}`, Status: tamperedTokenReq.status === 401 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 6: Protected API Access with Microsoft JWT
  // --------------------------------------------------------------------------
  console.log("[TEST 6] Verifying Protected API Access with Microsoft JWT...");
  const msProfile = await request('GET', '/user/profile', null, msToken);
  matrix.push({ Test: "14. Microsoft JWT Access to Profile API", Expected: "200 OK", Actual: `Status ${msProfile.status}`, Status: msProfile.status === 200 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 7: User Isolation Attack Tests
  // --------------------------------------------------------------------------
  console.log("[TEST 7] Registering User B & Testing User Isolation...");
  const signupB = await request('POST', '/auth/signup', {
    name: "Security Audit User B",
    email: emailB,
    phone: phoneB,
    age: "24",
    gender: "Male",
    password: passwordB,
    confirmPassword: passwordB,
  });
  const tokenB = signupB.body.data.token;

  // Log habit for Microsoft User (msToken)
  await request('POST', '/tracking/smoking', { count: 5, trigger: 'Stress' }, msToken);

  // User B tries to read habit data
  const summaryB = await request('GET', '/tracking/daily-summary', null, tokenB);
  const userBDataIsolated = summaryB.body.data?.cigarettesLoggedToday === 0;
  matrix.push({ Test: "15. User A -> User B Data Isolation", Expected: "User B receives 0 User A records", Actual: `Cigarettes=${summaryB.body.data?.cigarettesLoggedToday}`, Status: userBDataIsolated ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 8: Admin & Debug Protection Checks
  // --------------------------------------------------------------------------
  console.log("[TEST 8] Testing Admin & Debug Endpoint Role Security...");
  const adminAccess = await request('GET', '/admin/users', null, tokenA);
  matrix.push({ Test: "16. Admin Endpoint Protection", Expected: "403 Forbidden for normal user", Actual: `Status ${adminAccess.status}`, Status: adminAccess.status === 403 ? "PASS" : "FAIL" });

  const debugAccess = await request('GET', '/debug/database', null, tokenA);
  matrix.push({ Test: "17. Debug Endpoint Protection", Expected: "403 Forbidden for normal user", Actual: `Status ${debugAccess.status}`, Status: debugAccess.status === 403 ? "PASS" : "FAIL" });

  // --------------------------------------------------------------------------
  // TEST 9: Password Reset & Google Auth Tests
  // --------------------------------------------------------------------------
  console.log("[TEST 9] Testing Password Reset & Google Auth...");
  const forgotRes = await request('POST', '/auth/forgot-password', { email: emailA });
  matrix.push({ Test: "18. Password Reset Endpoint", Expected: "200 OK", Actual: `Status ${forgotRes.status}`, Status: forgotRes.status === 200 ? "PASS" : "FAIL" });

  const googleAuthRes = await request('POST', '/auth/google', { email: `google_${timestamp}@gmail.com`, name: "Google User" });
  matrix.push({ Test: "19. Google Sign-In Endpoint", Expected: "200 OK + JWT", Actual: `Status ${googleAuthRes.status}`, Status: googleAuthRes.status === 200 ? "PASS" : "FAIL" });

  console.log("\n==========================================================================");
  console.log("STEP 1 VERIFICATION TEST MATRIX RESULTS:");
  console.log("==========================================================================");
  console.table(matrix);
}

runStep1AuthSecurityVerification().catch(console.error);
