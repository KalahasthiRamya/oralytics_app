#!/usr/bin/env node
/**
 * Oralytics Baseline / Load Test Runner (100 Virtual Users x 60 Seconds)
 * Measures RPS, Average / Min / Max / P50 / P95 / P99 response times,
 * status codes, per-endpoint latency, and generates Markdown + Excel reports.
 *
 * Non-destructive read-only GET workload.
 * Usage:
 *   node load-tests/baseline-load-test.js --local --vus 100 --duration 60 --think-ms 150
 *   node load-tests/baseline-load-test.js --url http://127.0.0.1:3000 --vus 100 --duration 60
 */
const fs = require('fs');
const http = require('http');
const https = require('https');
const path = require('path');
const { spawn } = require('child_process');

const ROOT_DIR = path.resolve(__dirname, '..');

function loadModule(pkgName) {
  const candidates = [
    path.join(__dirname, 'node_modules', pkgName),
    path.join(ROOT_DIR, 'backend', 'node_modules', pkgName),
    path.join(ROOT_DIR, 'selenium-tests', 'node_modules', pkgName),
    path.join(ROOT_DIR, 'appium-tests', 'node_modules', pkgName),
    path.join(ROOT_DIR, 'scripts', 'security', 'node_modules', pkgName),
    pkgName,
  ];
  for (const c of candidates) {
    try {
      return require(c);
    } catch (_) {}
  }
  throw new Error(`Required module "${pkgName}" not found.`);
}

const jwt = loadModule('jsonwebtoken');
const ExcelJS = loadModule('exceljs');

function parseArgs() {
  const args = process.argv.slice(2);
  const opts = {
    local: false,
    url: null,
    vus: 100,
    durationSec: 60,
    thinkMs: 150,
    outDir: path.join(__dirname, 'results'),
  };
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === '--local') opts.local = true;
    else if (a === '--url' && args[i + 1]) opts.url = args[++i];
    else if (a === '--vus' && args[i + 1]) opts.vus = Math.max(1, parseInt(args[++i], 10));
    else if (a === '--duration' && args[i + 1]) opts.durationSec = Math.max(1, parseInt(args[++i], 10));
    else if (a === '--think-ms' && args[i + 1]) opts.thinkMs = Math.max(0, parseInt(args[++i], 10));
    else if (a === '--out' && args[i + 1]) opts.outDir = path.resolve(args[++i]);
  }
  if (!opts.url && !opts.local) opts.local = true;
  return opts;
}

function sendHttpGet(client, agent, parsedUrl, reqPath, headers) {
  return new Promise((resolve) => {
    const startNs = process.hrtime.bigint();
    const req = client.request(
      {
        hostname: parsedUrl.hostname,
        port: parsedUrl.port || (parsedUrl.protocol === 'https:' ? 443 : 80),
        path: reqPath,
        method: 'GET',
        headers,
        agent,
        timeout: 10000,
      },
      (res) => {
        res.on('data', () => {});
        res.on('end', () => {
          const elapsedMs = Number(process.hrtime.bigint() - startNs) / 1e6;
          resolve({ ok: true, status: res.statusCode, ms: elapsedMs, error: null });
        });
      }
    );
    req.on('timeout', () => {
      req.destroy();
      const elapsedMs = Number(process.hrtime.bigint() - startNs) / 1e6;
      resolve({ ok: false, status: 0, ms: elapsedMs, error: 'TIMEOUT' });
    });
    req.on('error', (err) => {
      const elapsedMs = Number(process.hrtime.bigint() - startNs) / 1e6;
      resolve({ ok: false, status: 0, ms: elapsedMs, error: err.code || err.message });
    });
    req.end();
  });
}

async function waitForReady(client, agent, parsedUrl) {
  for (let i = 0; i < 40; i++) {
    const r = await sendHttpGet(client, agent, parsedUrl, '/live', {});
    if (r.ok && r.status === 200) return true;
    await new Promise((res) => setTimeout(res, 200));
  }
  throw new Error('Target server did not become ready within 8s');
}

function percentile(sortedArr, p) {
  if (sortedArr.length === 0) return 0;
  const idx = Math.min(sortedArr.length - 1, Math.floor((p / 100) * sortedArr.length));
  return sortedArr[idx];
}

function computeStats(samples) {
  if (samples.length === 0) {
    return { count: 0, avgMs: 0, minMs: 0, maxMs: 0, p50Ms: 0, p95Ms: 0, p99Ms: 0 };
  }
  const sorted = [...samples].sort((a, b) => a - b);
  const sum = sorted.reduce((acc, v) => acc + v, 0);
  return {
    count: sorted.length,
    avgMs: Number((sum / sorted.length).toFixed(2)),
    minMs: Number(sorted[0].toFixed(2)),
    maxMs: Number(sorted[sorted.length - 1].toFixed(2)),
    p50Ms: Number(percentile(sorted, 50).toFixed(2)),
    p95Ms: Number(percentile(sorted, 95).toFixed(2)),
    p99Ms: Number(percentile(sorted, 99).toFixed(2)),
  };
}

async function generateOutputs(outDir, summary, endpointRows, bucketRows) {
  fs.mkdirSync(outDir, { recursive: true });

  // 1. Markdown Report
  const md = [
    '# Oralytics Baseline / Load Test Report',
    '',
    `- **Executed At:** ${summary.executedAt}`,
    `- **Target:** \`${summary.target}\``,
    `- **Virtual Users (Concurrent):** ${summary.vus}`,
    `- **Test Duration:** ${summary.durationSec}s (Actual: ${summary.actualDurationSec}s)`,
    `- **Total Requests Sent:** ${summary.totalRequests}`,
    `- **Throughput (RPS):** **${summary.rps} req/sec**`,
    `- **Network / Socket Errors:** ${summary.networkErrors}`,
    '',
    '## Response Time Summary',
    '',
    `- **Average:** ${summary.avgMs} ms`,
    `- **Min (Fastest):** ${summary.minMs} ms`,
    `- **Max (Slowest):** ${summary.maxMs} ms`,
    `- **Median (P50):** ${summary.p50Ms} ms`,
    `- **P95:** ${summary.p95Ms} ms`,
    `- **P99:** ${summary.p99Ms} ms`,
    '',
    '## HTTP Status Distribution',
    '',
    '| HTTP Status | Count | Meaning |',
    '| --- | ---: | --- |',
    ...Object.entries(summary.statusCounts).map(([code, cnt]) => {
      const meaning =
        code === '200' ? 'OK' :
        code === '401' ? 'Unauthorized (No Token)' :
        code === '403' ? 'Forbidden / Email Guard' :
        code === '429' ? 'Rate Limited' :
        code === '503' ? 'Degraded Health (Mongo Disconnected)' :
        code === '0' ? 'Network/Timeout Error' : 'Other';
      return `| \`${code}\` | ${cnt} | ${meaning} |`;
    }),
    '',
    '## Per-Endpoint Performance Breakdown',
    '',
    '| Endpoint | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | P95 (ms) | P99 (ms) | Errors |',
    '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |',
    ...endpointRows.map(
      (r) => `| \`${r.endpoint}\` | ${r.requests} | ${r.rps} | ${r.avgMs} | ${r.minMs} | ${r.maxMs} | ${r.p95Ms} | ${r.p99Ms} | ${r.errors} |`
    ),
    '',
    '## 5-Second Time-Series Throughput',
    '',
    '| Window | Requests | RPS | Avg (ms) | Min (ms) | Max (ms) | Errors |',
    '| --- | ---: | ---: | ---: | ---: | ---: | ---: |',
    ...bucketRows.map(
      (b) => `| ${b.window} | ${b.requests} | ${b.rps} | ${b.avgMs} | ${b.minMs} | ${b.maxMs} | ${b.errors} |`
    ),
    '',
  ].join('\n');

  fs.writeFileSync(path.join(outDir, 'baseline_load_report.md'), md, 'utf8');

  // 2. Excel Report
  const wb = new ExcelJS.Workbook();
  wb.creator = 'Oralytics Baseline Load Test Runner';

  const s1 = wb.addWorksheet('Load Test Summary');
  s1.columns = [
    { header: 'Metric', key: 'metric', width: 34 },
    { header: 'Value', key: 'value', width: 28 },
    { header: 'Interpretation / Target', key: 'notes', width: 52 },
  ];
  const summaryData = [
    { metric: 'Virtual Users (Concurrent)', value: summary.vus, notes: 'Simulated concurrent clients running continuously' },
    { metric: 'Configured Duration', value: `${summary.durationSec}s`, notes: 'Continuous steady-state load window' },
    { metric: 'Actual Elapsed Duration', value: `${summary.actualDurationSec}s`, notes: 'Measured wall-clock test duration' },
    { metric: 'Total Requests Completed', value: summary.totalRequests, notes: 'Requests across selected backend routes' },
    { metric: 'Throughput (RPS)', value: `${summary.rps} req/sec`, notes: 'Requests handled per second by the API' },
    { metric: 'Average Response Time', value: `${summary.avgMs} ms`, notes: 'Mean round-trip response latency' },
    { metric: 'Min Response Time (Fastest)', value: `${summary.minMs} ms`, notes: 'Fastest completed request latency' },
    { metric: 'Max Response Time (Slowest)', value: `${summary.maxMs} ms`, notes: 'Slowest completed request latency' },
    { metric: 'P50 Response Time (Median)', value: `${summary.p50Ms} ms`, notes: '50% of requests finished faster than this' },
    { metric: 'P95 Response Time', value: `${summary.p95Ms} ms`, notes: '95% of requests finished faster than this' },
    { metric: 'P99 Response Time', value: `${summary.p99Ms} ms`, notes: '99% of requests finished faster than this' },
    { metric: 'Network / Socket Errors', value: summary.networkErrors, notes: 'Connection timeouts, resets, or socket errors' },
  ];
  summaryData.forEach((row) => s1.addRow(row));
  styleHeader(s1, 'FF0F172A');

  const s2 = wb.addWorksheet('Endpoint Metrics');
  s2.columns = [
    { header: 'Endpoint', key: 'endpoint', width: 32 },
    { header: 'Requests', key: 'requests', width: 14 },
    { header: 'RPS', key: 'rps', width: 12 },
    { header: 'Avg (ms)', key: 'avgMs', width: 12 },
    { header: 'Min (ms)', key: 'minMs', width: 12 },
    { header: 'Max (ms)', key: 'maxMs', width: 12 },
    { header: 'P95 (ms)', key: 'p95Ms', width: 12 },
    { header: 'P99 (ms)', key: 'p99Ms', width: 12 },
    { header: 'Network Errors', key: 'errors', width: 16 },
  ];
  endpointRows.forEach((r) => s2.addRow(r));
  styleHeader(s2, 'FF0F766E');

  const s3 = wb.addWorksheet('Time-Series (5s Buckets)');
  s3.columns = [
    { header: 'Time Window', key: 'window', width: 18 },
    { header: 'Requests', key: 'requests', width: 14 },
    { header: 'RPS', key: 'rps', width: 12 },
    { header: 'Avg (ms)', key: 'avgMs', width: 12 },
    { header: 'Min (ms)', key: 'minMs', width: 12 },
    { header: 'Max (ms)', key: 'maxMs', width: 12 },
    { header: 'Errors', key: 'errors', width: 12 },
  ];
  bucketRows.forEach((b) => s3.addRow(b));
  styleHeader(s3, 'FF1D4ED8');

  await wb.xlsx.writeFile(path.join(outDir, 'baseline_load_report.xlsx'));
}

function styleHeader(ws, fgColor) {
  const row = ws.getRow(1);
  row.font = { bold: true, color: { argb: 'FFFFFFFF' } };
  row.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: fgColor } };
  row.height = 22;
  ws.views = [{ state: 'frozen', ySplit: 1 }];
}

async function main() {
  const opts = parseArgs();
  const backendDir = path.join(ROOT_DIR, 'backend');
  const testSecret = 'load_test_ephemeral_secret_0123456789abcdef';
  const testUserId = '65f000000000000000000001';
  let child = null;
  let serverLogs = '';
  let targetUrl = opts.url;

  if (opts.local) {
    const port = 3399;
    targetUrl = `http://127.0.0.1:${port}`;
    const hasConfiguredMongo = Boolean((process.env.MONGODB_URI || '').trim());
    child = spawn(
      process.execPath,
      ['-r', path.join(__dirname, 'local-server-runner.js'), path.join(backendDir, 'server.js')],
      {
        cwd: backendDir,
        env: {
          ...process.env,
          NODE_ENV: 'development',
          APP_ENV: 'development',
          PORT: String(port),
          HOST: '127.0.0.1',
          REQUIRE_MONGODB: 'false',
          DB_NAME: process.env.DB_NAME || 'oralytics_loadtest',
          MONGODB_URI: hasConfiguredMongo ? process.env.MONGODB_URI : 'mongodb://127.0.0.1:27099/oralytics_loadtest',
          LOADTEST_USER_ID: testUserId,
          ALLOWED_ORIGINS: 'https://oralytics.web.app',
          ALLOW_MOCK_OTP: 'false',
          FIREBASE_SERVICE_ACCOUNT_KEY: '',
          GEMINI_API_KEY: '',
          SMTP_USER: '',
          SMTP_PASS: '',
          JWT_SECRET: testSecret,
          JWT_REFRESH_SECRET: 'load_test_ephemeral_refresh_0123456789abcdef',
        },
        stdio: ['ignore', 'pipe', 'pipe'],
      }
    );
    child.stdout.on('data', (d) => {
      if (serverLogs.length < 4000) serverLogs += d.toString();
    });
    child.stderr.on('data', (d) => {
      if (serverLogs.length < 4000) serverLogs += d.toString();
    });
  }

  const parsed = new URL(targetUrl);
  const isHttps = parsed.protocol === 'https:';
  const client = isHttps ? https : http;
  const agent = new client.Agent({ keepAlive: true, maxSockets: Math.max(250, opts.vus * 2) });

  try {
    try {
      await waitForReady(client, agent, parsed);
    } catch (readyErr) {
      if (serverLogs) console.error('Server logs:\n', serverLogs);
      throw readyErr;
    }

    // Wait briefly for MongoDB connection if MONGODB_URI was configured (e.g. GitHub Actions service container)
    let includeHealthEndpoint = true;
    if (opts.local) {
      let healthOk = false;
      const maxChecks = (process.env.MONGODB_URI || '').trim() ? 15 : 2;
      for (let i = 0; i < maxChecks; i++) {
        const h = await sendHttpGet(client, agent, parsed, '/api/health', {});
        if (h.ok && h.status === 200) {
          healthOk = true;
          break;
        }
        await new Promise((r) => setTimeout(r, 250));
      }
      includeHealthEndpoint = healthOk;
    }

    const sampleToken = jwt.sign({ id: testUserId }, testSecret, { expiresIn: '1h' });
    const routeMix = [
      { path: '/live', headers: {} },
      ...(includeHealthEndpoint ? [{ path: '/api/health', headers: {} }] : []),
      { path: '/api/user/profile', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
      { path: '/api/tracking/daily-summary', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
      { path: '/api/assessment/summary', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
      { path: '/api/recovery/smoking', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
      { path: '/api/reports/weekly', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
      { path: '/api/notifications', headers: opts.local ? { Authorization: `Bearer ${sampleToken}` } : {} },
    ];

    const allLatencies = [];
    const statusCounts = {};
    const perEndpoint = new Map(routeMix.map((r) => [r.path, { latencies: [], errors: 0 }]));
    const buckets = new Map();
    let networkErrors = 0;

    const startTime = Date.now();
    const endTime = startTime + opts.durationSec * 1000;

    async function runVirtualUser(vuId) {
      let iter = 0;
      while (Date.now() < endTime) {
        const route = routeMix[(vuId + iter) % routeMix.length];
        iter += 1;
        const res = await sendHttpGet(client, agent, parsed, route.path, route.headers);
        const bucketIdx = Math.min(
          Math.ceil(opts.durationSec / 5) - 1,
          Math.max(0, Math.floor((Date.now() - startTime) / 5000))
        );
        if (!buckets.has(bucketIdx)) {
          buckets.set(bucketIdx, { latencies: [], errors: 0 });
        }
        const b = buckets.get(bucketIdx);
        const ep = perEndpoint.get(route.path);

        allLatencies.push(res.ms);
        b.latencies.push(res.ms);
        ep.latencies.push(res.ms);

        const codeKey = String(res.status || 0);
        statusCounts[codeKey] = (statusCounts[codeKey] || 0) + 1;
        if (!res.ok) {
          networkErrors += 1;
          b.errors += 1;
          ep.errors += 1;
        }

        if (opts.thinkMs > 0 && Date.now() + opts.thinkMs < endTime) {
          await new Promise((r) => setTimeout(r, opts.thinkMs));
        }
      }
    }

    const workers = [];
    for (let vu = 0; vu < opts.vus; vu++) {
      workers.push(runVirtualUser(vu));
    }
    await Promise.all(workers);

    const actualDurationSec = Number(((Date.now() - startTime) / 1000).toFixed(2));
    const overall = computeStats(allLatencies);
    const rps = Number((overall.count / actualDurationSec).toFixed(2));

    const summary = {
      executedAt: new Date().toISOString(),
      target: targetUrl,
      vus: opts.vus,
      durationSec: opts.durationSec,
      actualDurationSec,
      totalRequests: overall.count,
      rps,
      ...overall,
      networkErrors,
      statusCounts,
    };

    const endpointRows = Array.from(perEndpoint.entries()).map(([endpoint, data]) => {
      const s = computeStats(data.latencies);
      return {
        endpoint,
        requests: s.count,
        rps: Number((s.count / actualDurationSec).toFixed(2)),
        avgMs: s.avgMs,
        minMs: s.minMs,
        maxMs: s.maxMs,
        p95Ms: s.p95Ms,
        p99Ms: s.p99Ms,
        errors: data.errors,
      };
    });

    const bucketRows = Array.from(buckets.entries())
      .sort((a, b) => a[0] - b[0])
      .map(([idx, data]) => {
        const s = computeStats(data.latencies);
        return {
          window: `${idx * 5}s - ${(idx + 1) * 5}s`,
          requests: s.count,
          rps: Number((s.count / 5).toFixed(2)),
          avgMs: s.avgMs,
          minMs: s.minMs,
          maxMs: s.maxMs,
          errors: data.errors,
        };
      });

    await generateOutputs(opts.outDir, summary, endpointRows, bucketRows);
    console.log(JSON.stringify(summary, null, 2));
  } finally {
    agent.destroy();
    if (child) {
      child.kill('SIGTERM');
      await new Promise((r) => setTimeout(r, 300));
      if (child.exitCode === null) child.kill('SIGKILL');
    }
  }
}

main().catch((err) => {
  console.error('Load test failed:', err);
  process.exit(1);
});
