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

async function checkAIHistory() {
  const timestamp = Date.now();
  const password = "MasterIntegrityPass123!";

  const signupA = await request('POST', '/auth/signup', {
    name: "Master User A",
    email: `master_a_${timestamp}@oralytics.app`,
    phone: `+1555${timestamp.toString().slice(-7)}`,
    password, confirmPassword: password, age: "28", gender: "Male"
  });
  const tokenA = signupA.body.data.token;

  const signupB = await request('POST', '/auth/signup', {
    name: "Healthy User B",
    email: `healthy_b_${timestamp}@oralytics.app`,
    phone: `+1555${(timestamp + 1).toString().slice(-7)}`,
    password, confirmPassword: password, age: "25", gender: "Female"
  });
  const tokenB = signupB.body.data.token;

  const chatA = await request('POST', '/ai/chat', { prompt: "How to fix bleeding gums?" }, tokenA);
  console.log("CHAT A STATUS:", chatA.status);

  const histA = await request('GET', '/ai/history', null, tokenA);
  console.log("HIST A DATA LENGTH:", histA.body.data?.length);

  const histB = await request('GET', '/ai/history', null, tokenB);
  console.log("HIST B DATA LENGTH:", histB.body.data?.length);
}

checkAIHistory().catch(console.error);
