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

async function debugDataIntegrity() {
  const timestamp = Date.now();
  const password = "MasterIntegrityPass123!";

  const signupA = await request('POST', '/auth/signup', {
    name: "Master User A",
    email: `master_a_${timestamp}@oralytics.app`,
    phone: `+1555${timestamp.toString().slice(-7)}`,
    password, confirmPassword: password, age: "28", gender: "Male"
  });
  const tokenA = signupA.body.data ? signupA.body.data.token : null;

  const assessmentPayload = {
    smokingDuration: "5-10 years",
    cigarettesPerDay: 8,
    smokingTriggers: ["Stress", "Work"],
    alcoholDrinksPerWeek: 5,
    alcoholFrequency: "Weekly",
    waterIntakeLiters: 1.5,
    sleepHours: "Great (7-8 hrs)",
    brushingFrequency: "Twice Daily",
    flossing: true,
    mouthwashUsage: true,
    oralSymptoms: ["Dry mouth", "Tooth Stains", "Bleeding gums"],
    toothStainingLevel: "Moderate Stains",
  };

  const subRes = await request('POST', '/assessment/submit', assessmentPayload, tokenA);
  console.log("SUBMIT RESPONSE:", JSON.stringify(subRes.body));

  const assessSummary = await request('GET', '/assessment/summary', null, tokenA);
  console.log("SUMMARY RESPONSE:", JSON.stringify(assessSummary.body));

  const recA = await request('GET', '/recovery/smoking', null, tokenA);
  console.log("RECOVERY RESPONSE:", JSON.stringify(recA.body));

  const chatRes = await request('POST', '/ai/chat', { prompt: "How can I improve my gum health?" }, tokenA);
  console.log("CHAT RESPONSE:", JSON.stringify(chatRes.body));

  const histA = await request('GET', '/ai/history', null, tokenA);
  console.log("HISTORY RESPONSE A:", JSON.stringify(histA.body));
}

debugDataIntegrity().catch(console.error);
