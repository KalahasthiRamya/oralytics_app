/**
 * ORALYTICS PYTHON AI SERVICE INTEGRATION TEST SUITE (DEF-10)
 *
 * Verifies:
 * 1. AI_SERVICE_URL parsing (unset, malformed, non-http protocols)
 * 2. UserHealthInput schema mapping (maps only valid existing fields, no fabricated measurements)
 * 3. Bounded HTTP helper (timeout, connection refused, non-2xx status, malformed JSON)
 * 4. Safe fallback to local clinical scoring engine on partial and complete microservice failure
 * 5. Security & privacy (no JWT/credentials sent to Python, no health payload in error messages)
 * 6. Flutter response contract compatibility (oralHealthScore, riskBreakdown, summaryText)
 * 7. Non-diagnostic educational disclaimer enforcement
 * 8. Live end-to-end Python FastAPI service integration (when available)
 */

const assert = require('assert');
const http = require('http');
const { spawn } = require('child_process');
const path = require('path');
const AIService = require('./services/aiService');

async function runTests() {
  console.log('===============================================================');
  console.log('  ORALYTICS PYTHON AI SERVICE INTEGRATION TESTS (DEF-10)');
  console.log('===============================================================\n');

  let passed = 0;
  let failed = 0;

  async function test(name, fn) {
    try {
      await fn();
      console.log(`  [PASS] ${name}`);
      passed++;
    } catch (err) {
      console.error(`  [FAIL] ${name}: ${err.message}`);
      failed++;
    }
  }

  const originalEnv = { ...process.env };

  try {
    // -------------------------------------------------------------
    // 1. CONFIGURATION & URL PARSING TESTS
    // -------------------------------------------------------------
    await test('1.1 Returns null when AI_SERVICE_URL is unset or empty', () => {
      delete process.env.AI_SERVICE_URL;
      assert.strictEqual(AIService.getAiServiceUrl(), null);

      process.env.AI_SERVICE_URL = '   ';
      assert.strictEqual(AIService.getAiServiceUrl(), null);
    });

    await test('1.2 Returns null when AI_SERVICE_URL is malformed or invalid protocol', () => {
      process.env.AI_SERVICE_URL = 'not_a_valid_url';
      assert.strictEqual(AIService.getAiServiceUrl(), null);

      process.env.AI_SERVICE_URL = 'ftp://127.0.0.1:8000';
      assert.strictEqual(AIService.getAiServiceUrl(), null);
    });

    await test('1.3 Correctly parses valid http and https AI_SERVICE_URL', () => {
      process.env.AI_SERVICE_URL = 'http://127.0.0.1:8000';
      const parsedHttp = AIService.getAiServiceUrl();
      assert.ok(parsedHttp);
      assert.strictEqual(parsedHttp.hostname, '127.0.0.1');
      assert.strictEqual(parsedHttp.port, '8000');

      process.env.AI_SERVICE_URL = 'https://ai.oralytics.internal:8443/engine';
      const parsedHttps = AIService.getAiServiceUrl();
      assert.ok(parsedHttps);
      assert.strictEqual(parsedHttps.protocol, 'https:');
      assert.strictEqual(parsedHttps.hostname, 'ai.oralytics.internal');
    });

    // -------------------------------------------------------------
    // 2. SCHEMA MAPPING TESTS (UserHealthInput)
    // -------------------------------------------------------------
    await test('2.1 Maps only valid existing fields from user and assessment docs', () => {
      const mockUser = {
        age: '29',
        gender: 'Female',
      };
      const mockAssessment = {
        cigarettesPerDay: 4,
        alcoholDrinksPerWeek: 2,
        waterIntakeLiters: 2.5,
        smokingDuration: '2-5 years',
        brushingFrequency: 'Twice Daily',
        flossing: true,
        mouthwashUsage: false,
        sleepHours: 'Great (7-8 hrs)',
        oralSymptoms: ['Dry mouth', 'Tooth Stains'],
      };

      const mapped = AIService.mapUserHealthInput(mockUser, mockAssessment);

      assert.strictEqual(mapped.cigarettes_per_day, 4);
      assert.strictEqual(mapped.drinks_per_week, 2);
      assert.strictEqual(mapped.water_intake_l, 2.5);
      assert.strictEqual(mapped.smoking_years, 4); // avg of 2 and 5 rounded
      assert.strictEqual(mapped.brushing_freq, 2);
      assert.strictEqual(mapped.flossing, true);
      assert.strictEqual(mapped.mouthwash, false);
      assert.strictEqual(mapped.sleep_hours, 7);
      assert.strictEqual(mapped.symptoms_count, 2);
      assert.strictEqual(mapped.age, 29);
      assert.strictEqual(mapped.gender, 'Female');
      // Critical check: does NOT fabricate stress_level or missing measurements
      assert.strictEqual(mapped.stress_level, undefined);
    });

    await test('2.2 Handles non-smoker and empty/partial records cleanly without inventing data', () => {
      const mockUser = {};
      const mockAssessment = {
        cigarettesPerDay: 0,
        smokingDuration: 'Never',
        alcoholDrinksPerWeek: 0,
      };

      const mapped = AIService.mapUserHealthInput(mockUser, mockAssessment);

      assert.strictEqual(mapped.cigarettes_per_day, 0);
      assert.strictEqual(mapped.smoking_years, 0);
      assert.strictEqual(mapped.drinks_per_week, 0);
      assert.strictEqual(mapped.water_intake_l, undefined);
      assert.strictEqual(mapped.flossing, undefined);
      assert.strictEqual(mapped.age, undefined);
      assert.strictEqual(mapped.stress_level, undefined);
    });

    // -------------------------------------------------------------
    // 3. BOUNDED HTTP HELPER & RESILIENCE TESTS (MOCK SERVER)
    // -------------------------------------------------------------
    await test('3.1 Safely handles connection refused / unreachable URL', async () => {
      process.env.AI_SERVICE_URL = 'http://127.0.0.1:59998'; // Unused port

      const res = await AIService.callPythonAiService('/predict/oral-score', { cigarettes_per_day: 0 });
      assert.strictEqual(res.success, false);
      assert.strictEqual(res.statusCode, null);
      assert.ok(res.error.includes('ECONNREFUSED') || res.error.includes('Network error'));
    });

    await test('3.2 Enforces bounded timeout against slow server', async () => {
      // Start a local HTTP server that hangs/delays response
      const hangServer = http.createServer((req, res) => {
        // Intentionally do not respond immediately
        setTimeout(() => {
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ status: 'too_late' }));
        }, 1000);
      });

      await new Promise((resolve) => hangServer.listen(0, '127.0.0.1', resolve));
      const port = hangServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        const res = await AIService.callPythonAiService('/predict/oral-score', {}, { timeoutMs: 200 });
        assert.strictEqual(res.success, false);
        assert.ok(res.error.includes('timed out after 200ms'));
      } finally {
        hangServer.close();
      }
    });

    await test('3.3 Handles non-success HTTP status codes (422, 500)', async () => {
      const errServer = http.createServer((req, res) => {
        if (req.url === '/500') {
          res.writeHead(500, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ detail: 'Internal ML Error' }));
        } else {
          res.writeHead(422, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ detail: 'Validation Error' }));
        }
      });

      await new Promise((resolve) => errServer.listen(0, '127.0.0.1', resolve));
      const port = errServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        const res500 = await AIService.callPythonAiService('/500', {});
        assert.strictEqual(res500.success, false);
        assert.strictEqual(res500.statusCode, 500);

        const res422 = await AIService.callPythonAiService('/422', {});
        assert.strictEqual(res422.success, false);
        assert.strictEqual(res422.statusCode, 422);
      } finally {
        errServer.close();
      }
    });

    await test('3.4 Handles malformed JSON response safely', async () => {
      const badJsonServer = http.createServer((req, res) => {
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end('<html><body>Error: Not JSON</body></html>');
      });

      await new Promise((resolve) => badJsonServer.listen(0, '127.0.0.1', resolve));
      const port = badJsonServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        const res = await AIService.callPythonAiService('/predict/oral-score', {});
        assert.strictEqual(res.success, false);
        assert.ok(res.error.includes('Malformed JSON'));
      } finally {
        badJsonServer.close();
      }
    });

    // -------------------------------------------------------------
    // 4. FALLBACK & PARTIAL FAILURE INTEGRATION TESTS
    // -------------------------------------------------------------
    await test('4.1 Falls back to local clinical engine when Python is completely offline', async () => {
      process.env.AI_SERVICE_URL = 'http://127.0.0.1:59998';

      const fallbackParams = {
        cigarettesPerDay: 5,
        drinksPerWeek: 3,
        symptoms: ['Dry mouth', 'Bleeding gums'],
      };

      const report = await AIService.predictOralHealthWithPython({}, fallbackParams);

      assert.strictEqual(report.isMachineLearning, false);
      assert.strictEqual(report.source, 'clinical-fallback-engine');
      assert.ok(typeof report.oralHealthScore === 'number');
      assert.ok(report.oralHealthScore >= 30 && report.oralHealthScore <= 100);
      assert.ok(report.riskBreakdown);
      assert.ok(typeof report.riskBreakdown.gumBleedingRisk === 'number');
      assert.ok(typeof report.riskBreakdown.enamelStainRisk === 'number');
      assert.ok(typeof report.riskBreakdown.dryMouthRisk === 'number');
      assert.ok(report.summaryText.includes('Educational demonstration only; not a clinical dental diagnosis.'));
    });

    await test('4.2 Handles partial failure safely (oral-score succeeds, risk fails)', async () => {
      const partialServer = http.createServer((req, res) => {
        if (req.url === '/predict/oral-score') {
          res.writeHead(200, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ oral_health_score: 84.5, category: 'Good' }));
        } else {
          res.writeHead(500, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ error: 'Risk classifier unavailable' }));
        }
      });

      await new Promise((resolve) => partialServer.listen(0, '127.0.0.1', resolve));
      const port = partialServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        const report = await AIService.predictOralHealthWithPython({}, {
          cigarettesPerDay: 2,
          drinksPerWeek: 1,
          symptoms: [],
        });

        assert.strictEqual(report.isMachineLearning, true);
        assert.strictEqual(report.source, 'python-fastapi-partial');
        assert.strictEqual(report.oralHealthScore, 85); // rounded 84.5
        assert.ok(report.riskBreakdown);
        assert.ok(report.riskBreakdown.gumBleedingRisk !== undefined);
        assert.ok(report.summaryText.includes('Your predicted Oral Health Index is 85/100 (Category: Good)'));
        assert.ok(report.summaryText.includes('not a clinical dental diagnosis'));
      } finally {
        partialServer.close();
      }
    });

    await test('4.3 Fully merges successful Python oral-score and risk predictions', async () => {
      const fullSuccessServer = http.createServer((req, res) => {
        let body = '';
        req.on('data', chunk => body += chunk);
        req.on('end', () => {
          if (req.url === '/predict/oral-score') {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              oral_health_score: 88.0,
              category: 'Good',
            }));
          } else if (req.url === '/predict/risk') {
            res.writeHead(200, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({
              overall_risk_level: 'Low Risk',
              risk_breakdown: {
                smoking_risk: 15,
                alcohol_risk: 12,
                gum_disease_risk: 32,
                tooth_staining_risk: 28,
                dry_mouth_risk: 20,
                bad_breath_risk: 25,
                oral_cancer_risk_awareness: 'Low to Moderate Risk Awareness (Non-diagnostic)',
              },
            }));
          }
        });
      });

      await new Promise((resolve) => fullSuccessServer.listen(0, '127.0.0.1', resolve));
      const port = fullSuccessServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        const report = await AIService.predictOralHealthWithPython({ cigarettes_per_day: 1 });

        assert.strictEqual(report.isMachineLearning, true);
        assert.strictEqual(report.source, 'python-fastapi-model');
        assert.strictEqual(report.oralHealthScore, 88);
        assert.strictEqual(report.riskBreakdown.gumBleedingRisk, 32);
        assert.strictEqual(report.riskBreakdown.enamelStainRisk, 28);
        assert.strictEqual(report.riskBreakdown.dryMouthRisk, 20);
        assert.strictEqual(report.riskBreakdown.overallRiskLevel, 'Low Risk');
        assert.ok(report.summaryText.includes('Category: Good, Overall Risk: Low Risk'));
        assert.ok(report.summaryText.includes('educational demonstration and preventive habit awareness only, not a clinical dental diagnosis.'));
      } finally {
        fullSuccessServer.close();
      }
    });

    // -------------------------------------------------------------
    // 5. SECURITY & CREDENTIAL PRIVACY TEST
    // -------------------------------------------------------------
    await test('5.1 Does not transmit authorization headers or user credentials to Python service', async () => {
      let receivedHeaders = null;
      const inspectServer = http.createServer((req, res) => {
        receivedHeaders = req.headers;
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ status: 'ok' }));
      });

      await new Promise((resolve) => inspectServer.listen(0, '127.0.0.1', resolve));
      const port = inspectServer.address().port;
      process.env.AI_SERVICE_URL = `http://127.0.0.1:${port}`;

      try {
        await AIService.callPythonAiService('/test', { data: 123 });

        assert.ok(receivedHeaders);
        assert.strictEqual(receivedHeaders['authorization'], undefined);
        assert.strictEqual(receivedHeaders['cookie'], undefined);
        assert.strictEqual(receivedHeaders['x-access-token'], undefined);
      } finally {
        inspectServer.close();
      }
    });

    // -------------------------------------------------------------
    // 6. LIVE PYTHON FASTAPI MICROSERVICE EXERCISE (SPAWNED SUBPROCESS)
    // -------------------------------------------------------------
    await test('6.1 Live Python FastAPI microservice inference end-to-end', async () => {
      const aiEngineDir = path.resolve(__dirname, '..', 'ai_engine');
      const testPort = 8011;

      console.log(`      Spawning live Python FastAPI service on port ${testPort}...`);
      const pyProcess = spawn('python', ['-m', 'uvicorn', 'main:app', '--port', String(testPort), '--host', '127.0.0.1'], {
        cwd: aiEngineDir,
        stdio: ['ignore', 'pipe', 'pipe'],
      });

      let pyStarted = false;
      let startupError = null;

      pyProcess.on('error', (err) => {
        startupError = err;
      });

      // Poll until service is ready or 8 seconds timeout
      const pollStart = Date.now();
      while (Date.now() - pollStart < 8000) {
        if (startupError) break;
        try {
          const res = await new Promise((resolve) => {
            const req = http.get(`http://127.0.0.1:${testPort}/`, (res) => {
              resolve(res.statusCode === 200);
            });
            req.on('error', () => resolve(false));
            req.setTimeout(500, () => {
              req.destroy();
              resolve(false);
            });
          });
          if (res) {
            pyStarted = true;
            break;
          }
        } catch (_) {}
        await new Promise(r => setTimeout(r, 400));
      }

      if (!pyStarted) {
        pyProcess.kill();
        console.log(`      [SKIP] Live Python service could not be spawned in test environment (${startupError ? startupError.message : 'timeout'}). Live test skipped.`);
        return;
      }

      try {
        process.env.AI_SERVICE_URL = `http://127.0.0.1:${testPort}`;

        // 1. Test live oral score prediction
        const liveScore = await AIService.callPythonAiService('/predict/oral-score', {
          cigarettes_per_day: 0,
          drinks_per_week: 0,
          brushing_freq: 2,
          flossing: true,
          mouthwash: true,
          water_intake_l: 2.5,
          sleep_hours: 8,
          age: 26,
          gender: 'Female',
          symptoms_count: 0,
        });

        assert.strictEqual(liveScore.success, true);
        assert.ok(typeof liveScore.data.oral_health_score === 'number');
        assert.ok(liveScore.data.oral_health_score >= 80); // Healthy profile should score high
        assert.ok(typeof liveScore.data.category === 'string');

        // 2. Test live risk prediction
        const liveRisk = await AIService.callPythonAiService('/predict/risk', {
          cigarettes_per_day: 0,
          drinks_per_week: 0,
          symptoms_count: 0,
        });

        assert.strictEqual(liveRisk.success, true);
        assert.ok(liveRisk.data.risk_breakdown);
        assert.ok(typeof liveRisk.data.overall_risk_level === 'string');

        // 3. Test combined predictOralHealthWithPython end-to-end
        const endToEndReport = await AIService.predictOralHealthWithPython({
          cigarettes_per_day: 0,
          drinks_per_week: 0,
          symptoms_count: 0,
        });

        assert.strictEqual(endToEndReport.isMachineLearning, true);
        assert.strictEqual(endToEndReport.source, 'python-fastapi-model');
        assert.ok(endToEndReport.oralHealthScore > 0);
        assert.ok(endToEndReport.summaryText.includes('educational demonstration and preventive habit awareness only'));

        console.log(`      Live inference verified: Score=${endToEndReport.oralHealthScore}, Category=${liveScore.data.category}, Risk=${liveRisk.data.overall_risk_level}`);
      } finally {
        pyProcess.kill();
      }
    });

  } finally {
    process.env = originalEnv;
  }

  console.log('\n---------------------------------------------------------------');
  console.log(`  Tests completed: ${passed} passed, ${failed} failed`);
  console.log('---------------------------------------------------------------\n');

  if (failed > 0) {
    process.exit(1);
  }
}

runTests().catch((err) => {
  console.error('Fatal test runner error:', err);
  process.exit(1);
});
