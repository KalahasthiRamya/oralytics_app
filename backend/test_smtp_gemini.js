require('dotenv').config();
const nodemailer = require('nodemailer');
const https = require('https');

async function testSMTP() {
  console.log('--- TESTING SMTP CONFIGURATION ---');
  console.log(`Host: ${process.env.SMTP_HOST}:${process.env.SMTP_PORT}`);
  console.log(`User configured: ${Boolean(process.env.SMTP_USER)}`);
  console.log(`Pass configured: ${Boolean(process.env.SMTP_PASS)}`);

  const transporter = nodemailer.createTransport({
    host: process.env.SMTP_HOST || 'smtp.gmail.com',
    port: parseInt(process.env.SMTP_PORT, 10) || 587,
    secure: process.env.SMTP_PORT == 465,
    auth: {
      user: process.env.SMTP_USER,
      pass: process.env.SMTP_PASS,
    },
    connectionTimeout: 8000,
    greetingTimeout: 8000,
    socketTimeout: 8000,
  });

  try {
    const verified = await transporter.verify();
    console.log('SMTP Verification Result: SUCCESS (transporter verified)');
    return { success: true };
  } catch (err) {
    console.log(`SMTP Verification Result: FAILED (${err.code || 'ERROR'}: ${err.message})`);
    return { success: false, error: err.message, code: err.code };
  }
}

async function testGemini() {
  console.log('\n--- TESTING GEMINI API KEY ---');
  const apiKey = process.env.GEMINI_API_KEY;
  const isPlaceholder = apiKey && (apiKey.includes('Placeholder') || apiKey.includes('Key2026') || apiKey.length < 20);
  console.log(`Key present: ${Boolean(apiKey)} | Appears placeholder: ${isPlaceholder}`);

  return new Promise((resolve) => {
    const postData = JSON.stringify({
      contents: [{ parts: [{ text: 'Hello, respond with one word: Oralytics' }] }]
    });

    const options = {
      hostname: 'generativelanguage.googleapis.com',
      port: 443,
      path: `/v1beta/models/gemini-1.5-flash:generateContent?key=${apiKey}`,
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(postData),
      },
      timeout: 10000,
    };

    const req = https.request(options, (res) => {
      let body = '';
      res.on('data', (d) => body += d);
      res.on('end', () => {
        console.log(`Gemini HTTP Status: ${res.statusCode}`);
        if (res.statusCode === 200) {
          console.log('Gemini API Result: SUCCESS (Live response received)');
          resolve({ success: true, status: res.statusCode });
        } else {
          try {
            const parsed = JSON.parse(body);
            console.log(`Gemini API Error details: ${parsed.error?.message || parsed.error?.status || 'Unknown error'}`);
          } catch (_) {
            console.log(`Gemini Raw error: ${body.substring(0, 150)}`);
          }
          resolve({ success: false, status: res.statusCode });
        }
      });
    });

    req.on('error', (e) => {
      console.log(`Gemini Network Request Error: ${e.message}`);
      resolve({ success: false, error: e.message });
    });

    req.on('timeout', () => {
      req.destroy();
      console.log('Gemini Request Timeout');
      resolve({ success: false, error: 'Timeout' });
    });

    req.write(postData);
    req.end();
  });
}

async function main() {
  await testSMTP();
  await testGemini();
}

main();
