#!/usr/bin/env node
/**
 * Safe Non-Destructive API DAST Probe Runner
 * Performs detection-only HTTP checks (no data mutation, no destructive payloads).
 * Supports --url <http(s)://base> for live APIs or --local-express <entry.js> for isolated smoke probing.
 */
const http = require('http');
const https = require('https');
const { spawn } = require('child_process');
const path = require('path');

function httpRequest(targetUrl, method = 'GET', headers = {}, body = null) {
  return new Promise((resolve, reject) => {
    const parsed = new URL(targetUrl);
    const client = parsed.protocol === 'https:' ? https : http;
    const req = client.request(
      {
        hostname: parsed.hostname,
        port: parsed.port || (parsed.protocol === 'https:' ? 443 : 80),
        path: parsed.pathname + parsed.search,
        method,
        headers,
        timeout: 5000,
      },
      (res) => {
        let data = '';
        res.on('data', (c) => (data += c));
        res.on('end', () => resolve({ status: res.statusCode, headers: res.headers, body: data }));
      }
    );
    req.on('error', reject);
    req.on('timeout', () => {
      req.destroy();
      reject(new Error('HTTP timeout'));
    });
    if (body) req.write(body);
    req.end();
  });
}

async function runLiveProbes(baseUrl) {
  const cleanBase = baseUrl.replace(/\/+$/, '');
  const results = [];
  const unsignedAlgNone =
    Buffer.from(JSON.stringify({ alg: 'none', typ: 'JWT' })).toString('base64url') +
    '.' +
    Buffer.from(JSON.stringify({ id: 'probe_user', role: 'admin' })).toString('base64url') +
    '.';

  const checks = [
    { name: 'Health / Liveness Metadata Check', method: 'GET', path: '/api/health', headers: {} },
    { name: 'Root Health Fallback Check', method: 'GET', path: '/health', headers: {} },
    { name: 'Public OpenAPI / Swagger Check', method: 'GET', path: '/api-docs/', headers: {} },
    { name: 'Unauthenticated Protected Endpoint Check', method: 'GET', path: '/api/user/profile', headers: {} },
    { name: 'Unauthenticated Admin RBAC Check', method: 'GET', path: '/api/admin/stats', headers: {} },
    { name: 'JWT alg=none Tampered Token Rejection', method: 'GET', path: '/api/user/profile', headers: { Authorization: `Bearer ${unsignedAlgNone}` } },
    {
      name: 'CORS Untrusted Origin Reflection Check',
      method: 'OPTIONS',
      path: '/api/user/profile',
      headers: { Origin: 'https://untrusted-origin.example', 'Access-Control-Request-Method': 'GET' },
    },
    { name: 'Malformed JSON Error Disclosure Check', method: 'POST', path: '/api/auth/login', headers: { 'Content-Type': 'application/json' }, body: '{"bad":' },
    { name: 'Unknown Route 404 Handler Check', method: 'GET', path: '/api/security-probe-nonexistent', headers: {} },
  ];

  for (const c of checks) {
    try {
      const r = await httpRequest(`${cleanBase}${c.path}`, c.method, c.headers, c.body || null);
      results.push({
        check: c.name,
        method: c.method,
        path: c.path,
        status: r.status,
        securityHeaders: {
          csp: r.headers['content-security-policy'] || null,
          xContentTypeOptions: r.headers['x-content-type-options'] || null,
          xFrameOptions: r.headers['x-frame-options'] || null,
          xPoweredBy: r.headers['x-powered-by'] || null,
          acao: r.headers['access-control-allow-origin'] || null,
          acac: r.headers['access-control-allow-credentials'] || null,
          rateLimit: r.headers['ratelimit-limit'] || r.headers['x-ratelimit-limit'] || null,
        },
        findingTriggered:
          (c.path.includes('profile') && !c.headers.Origin && r.status === 200) ||
          (c.headers.Origin && r.headers['access-control-allow-origin'] === 'https://untrusted-origin.example') ||
          (c.path.includes('login') && c.body === '{"bad":' && r.status >= 500) ||
          (c.path.includes('api-docs') && r.status === 200),
        responsePreview: r.body.slice(0, 220),
      });
    } catch (err) {
      results.push({
        check: c.name,
        method: c.method,
        path: c.path,
        status: null,
        error: err.message,
        findingTriggered: false,
      });
    }
  }
  return results;
}

async function runIsolatedLocalExpressProbe(entryPath) {
  const port = 3299;
  const backendDir = path.dirname(entryPath);
  const child = spawn(process.execPath, [entryPath], {
    cwd: backendDir,
    env: {
      ...process.env,
      NODE_ENV: 'staging',
      APP_ENV: 'staging',
      PORT: String(port),
      HOST: '127.0.0.1',
      REQUIRE_MONGODB: 'true',
      DB_NAME: 'oralytics_staging',
      MONGODB_URI: 'mongodb://127.0.0.1:27099/oralytics_staging',
      ALLOWED_ORIGINS: 'https://oralytics.web.app',
      ALLOW_MOCK_OTP: 'false',
      FIREBASE_PROJECT_ID: 'oralytics-977ea',
      FIREBASE_SERVICE_ACCOUNT_KEY: '',
      GEMINI_API_KEY: '',
      SMTP_USER: '',
      SMTP_PASS: '',
      JWT_SECRET: 'isolated_nonprod_ci_dast_secret_0123456789abcdef',
      JWT_REFRESH_SECRET: '',
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });

  try {
    let ready = false;
    for (let i = 0; i < 40; i++) {
      if (child.exitCode !== null) break;
      try {
        await httpRequest(`http://127.0.0.1:${port}/live`);
        ready = true;
        break;
      } catch (_) {}
      await new Promise((r) => setTimeout(r, 200));
    }
    if (!ready) {
      return [{ check: 'Local Isolated Server Boot', status: null, error: 'Did not become ready', findingTriggered: false }];
    }
    return await runLiveProbes(`http://127.0.0.1:${port}`);
  } finally {
    child.kill('SIGTERM');
    await new Promise((r) => setTimeout(r, 300));
    if (child.exitCode === null) child.kill('SIGKILL');
  }
}

if (require.main === module) {
  (async () => {
    const args = process.argv.slice(2);
    let url = null;
    let localExpress = null;
    let outFile = null;
    for (let i = 0; i < args.length; i++) {
      if (args[i] === '--url' && args[i + 1]) url = args[++i];
      if (args[i] === '--local-express' && args[i + 1]) localExpress = path.resolve(args[++i]);
      if (args[i] === '--out' && args[i + 1]) outFile = path.resolve(args[++i]);
    }
    let res = [];
    if (url) res = await runLiveProbes(url);
    else if (localExpress) res = await runIsolatedLocalExpressProbe(localExpress);

    const json = JSON.stringify(res, null, 2);
    if (outFile) {
      const fs = require('fs');
      fs.mkdirSync(path.dirname(outFile), { recursive: true });
      fs.writeFileSync(outFile, json, 'utf8');
    }
    console.log(json);
  })();
}

module.exports = { runLiveProbes, runIsolatedLocalExpressProbe };
