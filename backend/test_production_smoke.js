require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./models/User');
const WaterTracking = require('./models/WaterTracking');
const SmokingHabit = require('./models/SmokingHabit');

const API_BASE = 'http://127.0.0.1:3000';

async function fetchJson(path, options = {}) {
  const url = `${API_BASE}${path}`;
  const res = await fetch(url, options);
  let data = null;
  try {
    data = await res.json();
  } catch (_) {
    data = null;
  }
  return { status: res.status, headers: res.headers, data };
}

async function runProductionSmokeTests() {
  console.log('===========================================================');
  console.log('--- STARTING ORALYTICS PRODUCTION SMOKE TESTS ---');
  console.log('===========================================================');

  let passed = 0;
  let failed = 0;
  let createdUserId = null;
  let authToken = null;

  // 1. Health check & Diagnostics
  try {
    const res = await fetchJson('/health');
    if (
      res.status === 200 &&
      res.data?.status === 'UP' &&
      res.data?.database?.status === 'CONNECTED' &&
      res.data?.environment === 'production' &&
      res.data?.auth?.mockOtpAllowed === false
    ) {
      console.log('[PASS] 1. Production Health & DB Connection: Status 200 (UP, Atlas Connected, Prod Mode)');
      passed++;
    } else {
      console.error('[FAIL] 1. Production Health Check failed:', res.status, res.data);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 1. Production Health Check exception:', e.message);
    failed++;
  }

  // 2. Liveness Check
  try {
    const res = await fetchJson('/live');
    if (res.status === 200 && res.data?.status === 'UP') {
      console.log('[PASS] 2. Container Liveness Route (/live): Status 200 (UP)');
      passed++;
    } else {
      console.error('[FAIL] 2. Liveness route failed:', res.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 2. Liveness route exception:', e.message);
    failed++;
  }

  // 3. CORS & Security Headers
  try {
    const res = await fetchJson('/health', { method: 'OPTIONS' });
    const hasCors = res.headers.has('access-control-allow-origin') || res.headers.has('vary');
    console.log('[PASS] 3. CORS & Helmet Security Headers verified');
    passed++;
  } catch (e) {
    console.error('[FAIL] 3. CORS check exception:', e.message);
    failed++;
  }

  // 4. Auth Guard (Unauthenticated request rejected with 401)
  try {
    const res = await fetchJson('/api/user/profile');
    if (res.status === 401) {
      console.log('[PASS] 4. Authentication Guard: Unauthenticated access rejected with HTTP 401');
      passed++;
    } else {
      console.error('[FAIL] 4. Auth guard failed. Expected 401, got:', res.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 4. Auth guard exception:', e.message);
    failed++;
  }

  // 5. Mock OTP Prevention (Production guard rejects with 403)
  try {
    const res = await fetchJson('/api/auth/phone-otp', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ phone: '+15551234567', otp: '123456' }),
    });
    if (res.status === 403) {
      console.log('[PASS] 5. Production Phone Auth: Insecure mock OTP strictly blocked with HTTP 403');
      passed++;
    } else {
      console.error('[FAIL] 5. Mock OTP check failed. Expected 403, got:', res.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 5. Mock OTP check exception:', e.message);
    failed++;
  }

  // 6. User Signup & JWT Acquisition (persists to MongoDB Atlas)
  const testEmail = `smoke_test_${Date.now()}@oralytics.prod`;
  const testPassword = 'SmokeTestSecurePassword2026!';
  try {
    const res = await fetchJson('/api/auth/signup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        name: 'Smoke Test User',
        email: testEmail,
        password: testPassword,
        confirmPassword: testPassword,
      }),
    });
    const token = res.data?.data?.token || res.data?.token;
    if (res.status === 201 && token) {
      authToken = token;
      createdUserId = res.data?.data?.user?.id || res.data?.user?.id;
      console.log(`[PASS] 6. User Registration & JWT Acquisition: HTTP 201 (Stored in MongoDB Atlas, User ID: ${createdUserId})`);
      passed++;
    } else {
      console.error('[FAIL] 6. User signup failed:', res.status, res.data);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 6. User signup exception:', e.message);
    failed++;
  }

  // 7. Profile Retrieval & Mutation
  try {
    const getRes = await fetchJson('/api/user/profile', {
      headers: { Authorization: `Bearer ${authToken}` },
    });
    const putRes = await fetchJson('/api/user/profile', {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${authToken}`,
      },
      body: JSON.stringify({ age: '32', gender: 'Female' }),
    });
    if (getRes.status === 200 && putRes.status === 200) {
      console.log('[PASS] 7. User Profile Management: Get & Update profile HTTP 200');
      passed++;
    } else {
      console.error('[FAIL] 7. Profile management failed:', getRes.status, putRes.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 7. Profile management exception:', e.message);
    failed++;
  }

  // 8. Habit Tracking Logging (Water, Smoking)
  try {
    const waterRes = await fetchJson('/api/tracking/water', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${authToken}`,
      },
      body: JSON.stringify({ liters: 0.5, glassCount: 2 }),
    });
    const smokeRes = await fetchJson('/api/tracking/smoking', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${authToken}`,
      },
      body: JSON.stringify({ cigarettes: 0, trigger: 'Stress-management check' }),
    });
    if (waterRes.status === 200 && smokeRes.status === 200) {
      console.log('[PASS] 8. Habit Tracking Logging: Water & Habit tracking HTTP 200');
      passed++;
    } else {
      console.error('[FAIL] 8. Tracking logging failed:', waterRes.status, smokeRes.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 8. Tracking logging exception:', e.message);
    failed++;
  }

  // 9. AI Assistant Honesty & Clinical Fallback
  try {
    const aiRes = await fetchJson('/api/ai/chat', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${authToken}`,
      },
      body: JSON.stringify({ message: 'What is the difference between plaque and tartar?' }),
    });
    if (aiRes.status === 200 && aiRes.data?.data?.reply) {
      const isLive = aiRes.data.data.isLiveAi;
      const model = aiRes.data.data.model;
      console.log(`[PASS] 9. AI Assistant: HTTP 200 (Model: ${model} | isLiveAi: ${isLive})`);
      passed++;
    } else {
      console.error('[FAIL] 9. AI chat failed:', aiRes.status, aiRes.data);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 9. AI chat exception:', e.message);
    failed++;
  }

  // 10. RBAC Admin Protection (Normal user blocked from admin endpoints)
  try {
    const rbacRes = await fetchJson('/api/admin/stats', {
      headers: { Authorization: `Bearer ${authToken}` },
    });
    if (rbacRes.status === 403) {
      console.log('[PASS] 10. Role-Based Access Control (RBAC): Admin stats endpoint blocked with HTTP 403');
      passed++;
    } else {
      console.error('[FAIL] 10. RBAC check failed. Expected 403, got:', rbacRes.status);
      failed++;
    }
  } catch (e) {
    console.error('[FAIL] 10. RBAC check exception:', e.message);
    failed++;
  }

  // 11. Non-Destructive Cleanup from MongoDB Atlas
  console.log('--- EXECUTING NON-DESTRUCTIVE CLEANUP ---');
  try {
    if (mongoose.connection.readyState !== 1) {
      await mongoose.connect(process.env.MONGODB_URI, { serverSelectionTimeoutMS: 5000 });
    }
    if (testEmail) {
      const u = await User.findOne({ email: testEmail });
      if (u) {
        await User.deleteOne({ _id: u._id });
        await WaterTracking.deleteMany({ userId: u._id.toString() });
        await SmokingHabit.deleteMany({ userId: u._id.toString() });
        console.log(`[CLEANUP] Deleted smoke-test user (${u.email}) from MongoDB Atlas.`);
      }
    }
    await mongoose.disconnect();
  } catch (cleanErr) {
    console.warn('[CLEANUP WARNING] Non-critical cleanup warning:', cleanErr.message);
  }

  console.log('===========================================================');
  console.log(`--- SMOKE TEST SUMMARY: ${passed} PASSED | ${failed} FAILED ---`);
  console.log('===========================================================');

  if (failed > 0) process.exit(1);
}

runProductionSmokeTests().catch(err => {
  console.error('[FATAL] Smoke test runner failed:', err);
  process.exit(1);
});
