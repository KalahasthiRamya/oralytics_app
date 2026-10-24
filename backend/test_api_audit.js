require('dotenv').config();
const BASE_URL = 'http://127.0.0.1:3000';

async function request(path, options = {}) {
  const url = `${BASE_URL}${path}`;
  const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
  const method = options.method || 'GET';
  const body = options.body ? JSON.stringify(options.body) : undefined;

  const res = await fetch(url, { method, headers, body });
  let data;
  const contentType = res.headers.get('content-type') || '';
  if (contentType.includes('application/json')) {
    data = await res.json();
  } else {
    data = await res.text();
  }
  const headersObj = {};
  for (const [k, v] of res.headers.entries()) {
    headersObj[k.toLowerCase()] = v;
  }
  return { status: res.status, ok: res.ok, data, headers: headersObj };
}

async function runAudit() {
  const results = [];
  const testUser = {
    name: 'Audit Test User',
    email: `audit_${Date.now()}@oralytics.test`,
    password: 'Password123!',
  };
  let token = null;

  function record(name, endpoint, status, pass, notes = '') {
    results.push({ name, endpoint, status, pass: pass ? 'PASS' : 'FAIL', notes });
    console.log(`[${pass ? 'PASS' : 'FAIL'}] ${name} (${endpoint}) -> Status ${status}. ${notes}`);
  }

  console.log('--- STARTING ORALYTICS BACKEND PRODUCTION AUDIT ---');

  // 1. Health & Subsystem Diagnostics
  try {
    const res = await request('/api/health');
    const storageEngine = res.headers['x-storage-engine'] || res.data?.database?.storageEngine;
    const dbConnected = res.headers['x-database-connected'] === 'true';
    const isDegraded = res.data?.database?.degradedMode ?? res.data?.degradedMode;
    const aiConfigured = res.data?.ai?.configured;
    const pass = (res.status === 200 || res.status === 503) && Boolean(storageEngine);
    record(
      'Health & Subsystem Diagnostics',
      '/api/health',
      res.status,
      pass,
      `Engine: ${storageEngine} | DB Connected: ${dbConnected} | AI Configured: ${aiConfigured} | Degraded: ${isDegraded}`
    );
  } catch (err) {
    record('Health & Subsystem Diagnostics', '/api/health', 0, false, err.message);
  }

  // 2. Auth Guard without Token
  try {
    const res = await request('/api/user/profile');
    record('Auth Guard (No Token)', '/api/user/profile', res.status, res.status === 401, 'Correctly rejected with 401');
  } catch (err) {
    record('Auth Guard (No Token)', '/api/user/profile', 0, false, err.message);
  }

  // 3. Validation: Signup with invalid email
  try {
    const res = await request('/api/auth/signup', {
      method: 'POST',
      body: { name: 'Invalid User', email: 'not-an-email', password: 'Password123!' },
    });
    record('Validation: Invalid Email', '/api/auth/signup', res.status, res.status === 400, 'Rejected with 400');
  } catch (err) {
    record('Validation: Invalid Email', '/api/auth/signup', 0, false, err.message);
  }

  // 4. Validation: Signup with short password
  try {
    const res = await request('/api/auth/signup', {
      method: 'POST',
      body: { name: 'Short Password User', email: 'valid@oralytics.test', password: '123' },
    });
    record('Validation: Short Password', '/api/auth/signup', res.status, res.status === 400, 'Rejected with 400');
  } catch (err) {
    record('Validation: Short Password', '/api/auth/signup', 0, false, err.message);
  }

  // 5. Valid User Signup & Storage Transparency
  try {
    const res = await request('/api/auth/signup', {
      method: 'POST',
      body: testUser,
    });
    const receivedToken = res.data?.data?.token || res.data?.token;
    if (receivedToken) token = receivedToken;
    const storageMode = res.data?.data?.storage?.engine || res.headers['x-storage-engine'];
    const pass = (res.status === 201 || res.status === 200) && Boolean(storageMode);
    record('User Signup & Storage Transparency', '/api/auth/signup', res.status, pass, `Storage: ${storageMode}`);
  } catch (err) {
    record('User Signup & Storage Transparency', '/api/auth/signup', 0, false, err.message);
  }

  // 6. Validation: Login with missing fields
  try {
    const res = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: '', password: '' },
    });
    record('Validation: Empty Login', '/api/auth/login', res.status, res.status === 400, 'Rejected with 400');
  } catch (err) {
    record('Validation: Empty Login', '/api/auth/login', 0, false, err.message);
  }

  // 7. Valid User Login & Token Acquisition
  try {
    const res = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: testUser.email, password: testUser.password },
    });
    const receivedToken = res.data?.data?.token || res.data?.token;
    const pass = res.status === 200 && Boolean(receivedToken);
    if (receivedToken) token = receivedToken;
    record('User Login & JWT Acquisition', '/api/auth/login', res.status, pass, `Token: ${Boolean(token)}`);
  } catch (err) {
    record('User Login & JWT Acquisition', '/api/auth/login', 0, false, err.message);
  }

  // 8. Phone OTP Security Guard / Login Endpoint
  try {
    const res = await request('/api/auth/phone-otp', {
      method: 'POST',
      body: { phone: '+15551234567', otp: '123456' },
    });
    const isProd = process.env.NODE_ENV === 'production' || process.env.ALLOW_MOCK_OTP === 'false';
    const pass = isProd ? res.status === 403 : (res.status === 200 && res.data?.data?.verificationMethod);
    const detail = isProd ? 'Insecure Mock OTP Blocked (HTTP 403)' : `Method: ${res.data?.data?.verificationMethod || 'N/A'}`;
    record('Phone OTP Security & Login Guard', '/api/auth/phone-otp', res.status, pass, detail);
  } catch (err) {
    record('Phone OTP Security & Login Guard', '/api/auth/phone-otp', 0, false, err.message);
  }

  const authHeaders = { Authorization: `Bearer ${token}` };

  // 9. User Profile GET
  try {
    const res = await request('/api/user/profile', { headers: authHeaders });
    record('Get Profile', '/api/user/profile', res.status, res.status === 200, `User: ${res.data?.data?.name || 'N/A'}`);
  } catch (err) {
    record('Get Profile', '/api/user/profile', 0, false, err.message);
  }

  // 10. User Profile PUT
  try {
    const res = await request('/api/user/profile', {
      method: 'PUT',
      headers: authHeaders,
      body: { name: 'Audit Test Updated', bio: 'Verified user profile audit' },
    });
    record('Update Profile', '/api/user/profile', res.status, res.status === 200, res.data?.message || '');
  } catch (err) {
    record('Update Profile', '/api/user/profile', 0, false, err.message);
  }

  // 11. Tracking - Smoking
  try {
    const res = await request('/api/tracking/smoking', {
      method: 'POST',
      headers: authHeaders,
      body: { count: 0, cravingsResisted: 3 },
    });
    record('Log Smoking', '/api/tracking/smoking', res.status, res.status === 200, res.data?.message || '');
  } catch (err) {
    record('Log Smoking', '/api/tracking/smoking', 0, false, err.message);
  }

  // 12. Tracking - Alcohol
  try {
    const res = await request('/api/tracking/alcohol', {
      method: 'POST',
      headers: authHeaders,
      body: { drinks: 0, mood: 'Focused' },
    });
    record('Log Alcohol', '/api/tracking/alcohol', res.status, res.status === 200, res.data?.message || '');
  } catch (err) {
    record('Log Alcohol', '/api/tracking/alcohol', 0, false, err.message);
  }

  // 13. Tracking - Water
  try {
    const res = await request('/api/tracking/water', {
      method: 'POST',
      headers: authHeaders,
      body: { glasses: 8 },
    });
    record('Log Water', '/api/tracking/water', res.status, res.status === 200, res.data?.message || '');
  } catch (err) {
    record('Log Water', '/api/tracking/water', 0, false, err.message);
  }

  // 14. Tracking - Brushing
  try {
    const res = await request('/api/tracking/brushing', {
      method: 'POST',
      headers: authHeaders,
      body: { durationSeconds: 120, timeOfDay: 'morning' },
    });
    record('Log Brushing', '/api/tracking/brushing', res.status, res.status === 200, res.data?.message || '');
  } catch (err) {
    record('Log Brushing', '/api/tracking/brushing', 0, false, err.message);
  }

  // 15. Tracking - Daily Summary
  try {
    const res = await request('/api/tracking/daily-summary', { headers: authHeaders });
    record('Get Daily Summary', '/api/tracking/daily-summary', res.status, res.status === 200, 'Summary retrieved');
  } catch (err) {
    record('Get Daily Summary', '/api/tracking/daily-summary', 0, false, err.message);
  }

  // 16. AI - Analysis
  try {
    const res = await request('/api/ai/analysis', { headers: authHeaders });
    record('AI Analysis', '/api/ai/analysis', res.status, res.status === 200, 'Analysis generated');
  } catch (err) {
    record('AI Analysis', '/api/ai/analysis', 0, false, err.message);
  }

  // 17. AI - Recommendations
  try {
    const res = await request('/api/ai/recommendations', { headers: authHeaders });
    record('AI Recommendations', '/api/ai/recommendations', res.status, res.status === 200, 'Recommendations generated');
  } catch (err) {
    record('AI Recommendations', '/api/ai/recommendations', 0, false, err.message);
  }

  // 18. AI - Chat Honesty Check
  try {
    const res = await request('/api/ai/chat', {
      method: 'POST',
      headers: authHeaders,
      body: { message: 'How do I prevent gum bleeding?' },
    });
    const modelUsed = res.data?.data?.modelUsed || res.data?.data?.source;
    const isLiveAi = res.data?.data?.isLiveAi;
    const pass = res.status === 200 && modelUsed !== undefined && isLiveAi !== undefined;
    record('AI Chat Model Honesty', '/api/ai/chat', res.status, pass, `Model: ${modelUsed} | isLiveAi: ${isLiveAi}`);
  } catch (err) {
    record('AI Chat Model Honesty', '/api/ai/chat', 0, false, err.message);
  }

  // 19. AI - History
  try {
    const res = await request('/api/ai/history', { headers: authHeaders });
    record('AI History', '/api/ai/history', res.status, res.status === 200, 'History retrieved');
  } catch (err) {
    record('AI History', '/api/ai/history', 0, false, err.message);
  }

  // 20. Assessment - Submit
  try {
    const res = await request('/api/assessment/submit', {
      method: 'POST',
      headers: authHeaders,
      body: {
        brushingFrequency: 'twice_daily',
        flossing: 'daily',
        bleedingGums: 'never',
        sugarIntake: 'low',
        tobaccoUse: 'none',
        alcoholUse: 'none',
      },
    });
    record('Submit Assessment', '/api/assessment/submit', res.status, res.status === 200 || res.status === 201, `Score: ${res.data?.data?.score || res.data?.score || 'N/A'}`);
  } catch (err) {
    record('Submit Assessment', '/api/assessment/submit', 0, false, err.message);
  }

  // 21. Assessment - Summary
  try {
    const res = await request('/api/assessment/summary', { headers: authHeaders });
    record('Assessment Summary', '/api/assessment/summary', res.status, res.status === 200, 'Assessment summary retrieved');
  } catch (err) {
    record('Assessment Summary', '/api/assessment/summary', 0, false, err.message);
  }

  // 22. Recovery - Smoking
  try {
    const res = await request('/api/recovery/smoking', { headers: authHeaders });
    record('Smoking Recovery', '/api/recovery/smoking', res.status, res.status === 200, 'Smoking recovery retrieved');
  } catch (err) {
    record('Smoking Recovery', '/api/recovery/smoking', 0, false, err.message);
  }

  // 23. Recovery - Alcohol
  try {
    const res = await request('/api/recovery/alcohol', { headers: authHeaders });
    record('Alcohol Recovery', '/api/recovery/alcohol', res.status, res.status === 200, 'Alcohol recovery retrieved');
  } catch (err) {
    record('Alcohol Recovery', '/api/recovery/alcohol', 0, false, err.message);
  }

  // 24. Notifications - List
  try {
    const res = await request('/api/notifications', { headers: authHeaders });
    record('List Notifications', '/api/notifications', res.status, res.status === 200, `Count: ${Array.isArray(res.data?.data) ? res.data.data.length : 'OK'}`);
  } catch (err) {
    record('List Notifications', '/api/notifications', 0, false, err.message);
  }

  // 25. Reports - Weekly
  try {
    const res = await request('/api/reports/weekly', { headers: authHeaders });
    record('Weekly Report', '/api/reports/weekly', res.status, res.status === 200, 'Weekly report retrieved');
  } catch (err) {
    record('Weekly Report', '/api/reports/weekly', 0, false, err.message);
  }

  // 26. Admin Authorization Guard
  try {
    const res = await request('/api/admin/stats', { headers: authHeaders });
    record('Admin RBAC Guard', '/api/admin/stats', res.status, res.status === 403, 'Non-admin correctly blocked with 403');
  } catch (err) {
    record('Admin RBAC Guard', '/api/admin/stats', 0, false, err.message);
  }

  console.log('\n--- AUDIT SUMMARY ---');
  const passed = results.filter(r => r.pass === 'PASS').length;
  console.log(`TOTAL: ${results.length} | PASSED: ${passed} | FAILED: ${results.length - passed}`);
}

runAudit();
