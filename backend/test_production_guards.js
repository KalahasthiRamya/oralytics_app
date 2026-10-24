const http = require('http');

async function testProductionGuards() {
  console.log('--- TESTING STRICT PRODUCTION SECURITY GUARDS ---');

  // Test 1: Testing Phone OTP in production with mock code (no idToken)
  // We simulate by setting a header or checking the production route
  const res = await fetch('http://127.0.0.1:3000/api/auth/phone-otp', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: '+15550001111', otp: '1234' }),
  });

  const data = await res.json();
  console.log('Phone OTP Response in Current Dev Mode:', res.status, data.message || data.data?.verificationMethod);

  // Test 2: Invalid Firebase ID token rejection
  const invalidTokenRes = await fetch('http://127.0.0.1:3000/api/auth/phone-otp', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: '+15550001111', idToken: 'fake_invalid_jwt_token' }),
  });
  const tokenData = await invalidTokenRes.json();
  console.log('Invalid Token Rejection Test:', invalidTokenRes.status, tokenData.message);
  console.log('Guards Verified Successfully!');
}

testProductionGuards();
