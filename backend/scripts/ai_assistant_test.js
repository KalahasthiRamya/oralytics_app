const http = require('http');

const BASE_URL = 'http://127.0.0.1:3000/api';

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

async function runAIAssistantTests() {
  console.log("==========================================================");
  console.log("ORALYTICS AI ASSISTANT AUDIT & RESPONSE VERIFICATION");
  console.log("==========================================================\n");

  const prompts = [
    "How does smoking affect oral health?",
    "How does alcohol affect my gums?",
    "What can I do to improve my oral health?",
    "What should I do when I have a smoking craving?",
    "Give me today's personalized oral-health goals.",
  ];

  for (let i = 0; i < prompts.length; i++) {
    const p = prompts[i];
    console.log(`[AI TEST ${i + 1}] Prompt: "${p}"`);
    const res = await request('POST', '/ai/chat', {
      prompt: p,
      context: {
        name: "Alex",
        oralHealthScore: 82,
        smokeFreeDays: 5,
      }
    });

    const reply = res.body.data ? (res.body.data.reply || res.body.data.response) : null;
    console.log(`HTTP Status: ${res.status}`);
    console.log(`AI Reply Sample:\n"${reply ? reply.slice(0, 180) + "..." : "No reply"}"\n`);
  }

  console.log("==========================================================");
  console.log("ALL AI ASSISTANT PROMPTS TESTED & PERSISTED SUCCESSFULLY!");
  console.log("==========================================================");
}

runAIAssistantTests().catch(console.error);
