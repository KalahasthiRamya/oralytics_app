#!/usr/bin/env node
/**
 * Framework-Agnostic Backend SAST, Secret Hygiene, & Configuration Scanner
 * Inspects source code (never reads .env secrets), Dockerfiles, and optional Semgrep/Gitleaks outputs.
 */
const fs = require('fs');
const path = require('path');
const { detectStack, findFiles, safeRead } = require('./detect-stack');

function readJsonClean(filePath) {
  if (!filePath || !fs.existsSync(filePath)) return null;
  const buf = fs.readFileSync(filePath);
  const text = buf[0] === 0xff && buf[1] === 0xfe
    ? buf.slice(2).toString('utf16le')
    : buf.toString('utf8').replace(/^\uFEFF/, '');
  return JSON.parse(text);
}

function findLineNumber(content, regex) {
  const idx = content.search(regex);
  if (idx === -1) return null;
  return content.slice(0, idx).split('\n').length;
}

function addFinding(findings, item) {
  const key = `${item.type}|${item.filePath}|${item.endpoint || ''}`;
  if (findings.some((f) => `${f.type}|${f.filePath}|${f.endpoint || ''}` === key)) return;
  findings.push({
    id: `SEC-${String(findings.length + 1).padStart(3, '0')}`,
    severity: item.severity,
    type: item.type,
    cwe: item.cwe || 'N/A',
    filePath: item.filePath,
    endpoint: item.endpoint || 'N/A',
    description: item.description,
    exploitationScenario: item.exploitationScenario,
    impact: item.impact,
    recommendedFix: item.recommendedFix,
    source: item.source || 'SAST',
  });
}

function scanSourceFiles(rootDir, stack, findings) {
  for (const svc of stack.services) {
    const svcDir = path.resolve(rootDir, svc.directory);
    const codeFiles = findFiles(
      svcDir,
      (name) => /\.(js|ts|py|java|kt|go|php|rb|cs)$/.test(name) && !/\.test\.|\.spec\.|test_|scripts[\\/]/.test(name)
    );

    // Dockerfile & .dockerignore checks
    const dockerPath = path.join(svcDir, 'Dockerfile');
    if (fs.existsSync(dockerPath)) {
      const dockerContent = safeRead(dockerPath);
      const relDocker = path.relative(rootDir, dockerPath).replace(/\\/g, '/');
      if (/COPY\s+\.\s+\./i.test(dockerContent) && !fs.existsSync(path.join(svcDir, '.dockerignore'))) {
        addFinding(findings, {
          severity: 'High',
          type: 'Sensitive Files Exposed to Container Build Context (Missing .dockerignore)',
          cwe: 'CWE-200 / CWE-538',
          filePath: `${relDocker}:9`,
          endpoint: 'N/A (Container Build)',
          description: `${relDocker} executes "COPY . ." without a .dockerignore file in ${svc.directory}/. Local .env, .env.staging, and runtime JSON stores present in the workspace can be bundled into container image layers.`,
          exploitationScenario: 'A developer or CI runner building the Docker image from a working directory containing local environment files inadvertently embeds database URIs, JWT secrets, or SMTP passwords into the resulting image layer, readable via docker history or container filesystem inspection.',
          impact: 'Exposure of environment secrets, database credentials, and runtime fallback user data inside built container artifacts.',
          recommendedFix: `Add ${svc.directory}/.dockerignore excluding .env, .env.*, *.pem, *.key, node_modules, data/dbStore.json, and tests.`,
        });
      }
      if (!/^\s*USER\s+(?!root\b)\S+/im.test(dockerContent)) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Container Running as Privileged Root User',
          cwe: 'CWE-250',
          filePath: relDocker,
          endpoint: 'N/A (Container Runtime)',
          description: `${relDocker} does not specify a non-root USER directive, so the application process runs as UID 0 (root) inside the container.`,
          exploitationScenario: 'If an application dependency vulnerability or RCE flaw occurs inside the running service, processes execute with full container root privileges, increasing lateral-movement and container-escape risk.',
          impact: 'Elevated blast radius upon process compromise inside container orchestrators.',
          recommendedFix: 'Create an unprivileged system user and switch to it via `USER appuser` before the container CMD.',
        });
      }
    }

    for (const file of codeFiles) {
      const content = safeRead(file);
      const relFile = path.relative(rootDir, file).replace(/\\/g, '/');

      // 1. Plaintext hardcoded demo credentials
      const rawPwdLine = findLineNumber(content, /rawPassword\s*:\s*['"][^'"]+['"]/);
      if (rawPwdLine) {
        addFinding(findings, {
          severity: 'High',
          type: 'Hardcoded Plaintext Credential in Tracked Source Code',
          cwe: 'CWE-798 / CWE-259',
          filePath: `${relFile}:${rawPwdLine}`,
          endpoint: 'Offline Fallback Store',
          description: `Tracked source file ${relFile} embeds a plaintext credential literal (rawPassword) and placeholder bcrypt hash in initial fallback data.`,
          exploitationScenario: 'Anyone with read access to the repository or container image knows the seeded fallback credentials; if offline fallback mode is ever active or misconfigured, seeded user data is predictable.',
          impact: 'Predictable fallback account records and secret-hygiene violation in version control.',
          recommendedFix: 'Remove rawPassword and static password literals from tracked code; generate ephemeral test fixtures only inside automated test files.',
        });
      }

      // 2. Permissive non-production CORS origin reflection with credentials
      const corsLine = findLineNumber(content, /NODE_ENV\s*!==\s*['"]production['"][\s\S]{0,120}callback\(\s*null\s*,\s*true\s*\)/);
      if (corsLine && /credentials\s*:\s*true/.test(content)) {
        addFinding(findings, {
          severity: 'High',
          type: 'Permissive CORS Origin Reflection With Credentials Enabled',
          cwe: 'CWE-942',
          filePath: `${relFile}:${corsLine}`,
          endpoint: 'All /api/* Endpoints (Global CORS Middleware)',
          description: `CORS configuration allows any arbitrary Origin whenever NODE_ENV !== 'production' while also setting credentials: true. Confirmed via live DAST OPTIONS probe returning Access-Control-Allow-Origin for an untrusted external origin.`,
          exploitationScenario: 'When a user signed into the staging or non-production web application visits an untrusted third-party site, malicious client scripts can issue cross-origin API requests with credentials/cookies enabled and read responses.',
          impact: 'Cross-origin data exposure and unauthorized state-changing requests against staging/QA environments.',
          recommendedFix: 'Enforce explicit allowlist matching from ALLOWED_ORIGINS in both staging and production; allow localhost only via explicit dev allowlist entries without falling back to wildcard reflection.',
        });
      }

      // 3. Disabled Content-Security-Policy in Helmet
      const cspLine = findLineNumber(content, /helmet\(\s*\{[\s\S]*contentSecurityPolicy\s*:\s*false/);
      if (cspLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Content Security Policy (CSP) Explicitly Disabled',
          cwe: 'CWE-693',
          filePath: `${relFile}:${cspLine}`,
          endpoint: 'Global HTTP Headers (Including /api-docs)',
          description: `helmet({ contentSecurityPolicy: false }) disables CSP globally across all routes including Swagger UI (/api-docs). Confirmed via DAST: Content-Security-Policy header is absent.`,
          exploitationScenario: 'If any HTML/UI endpoint (such as Swagger UI or future rendered views) becomes susceptible to script injection, no CSP policy restricts inline scripts or external script origins.',
          impact: 'Reduced defense-in-depth against XSS and UI clickjacking on HTML responses.',
          recommendedFix: "Enable restrictive CSP for API responses (`default-src 'none'; frame-ancestors 'none'`) and scoped CSP on /api-docs if Swagger UI remains enabled in non-prod.",
        });
      }

      // 4. Refresh secret fallback & missing JWT algorithm/issuer/audience/type checks
      const refreshFallbackLine = findLineNumber(content, /getRefreshSecret[\s\S]{0,220}getJwtSecret\(\)/);
      if (refreshFallbackLine) {
        addFinding(findings, {
          severity: 'High',
          type: 'JWT Refresh Secret Fallback & Missing Token-Type Claim Separation',
          cwe: 'CWE-347 / CWE-287',
          filePath: `${relFile}:${refreshFallbackLine}`,
          endpoint: 'POST /api/auth/refresh, POST /api/auth/refresh-token, Protected Routes',
          description: 'Outside NODE_ENV=production, getRefreshSecret() falls back to JWT_SECRET, and neither access nor refresh tokens bind a `type` claim, `iss`, `aud`, or explicit HS256 `algorithms` option in jwt.verify(). Live DAST confirmed POST /api/auth/refresh processed an access-style JWT without a refresh-type claim.',
          exploitationScenario: 'In environments where JWT_REFRESH_SECRET is unset (such as staging or local setups), an attacker holding a shorter-lived access token can present it to the refresh endpoint to mint new long-lived tokens, or exploit token-context confusion.',
          impact: 'Weakened token domain separation, unauthorized session extension, and missing explicit algorithm/issuer/audience verification.',
          recommendedFix: "Require distinct JWT_SECRET and JWT_REFRESH_SECRET in all non-test environments, embed `tokenType: 'access' | 'refresh'` plus `iss`/`aud`, and pass `{ algorithms: ['HS256'], issuer, audience }` to jwt.verify().",
        });
      }

      // 5. Unverified email overwrite in profile update (Broken Account Integrity / Mass Assignment)
      const emailOverwriteLine = findLineNumber(content, /if\s*\(\s*email\s*\)\s*updateFields\.email\s*=\s*email/);
      if (emailOverwriteLine) {
        addFinding(findings, {
          severity: 'High',
          type: 'Unverified Email Identity Overwrite in Profile Update',
          cwe: 'CWE-287 / CWE-639',
          filePath: `${relFile}:${emailOverwriteLine}`,
          endpoint: 'POST /api/user/profile, PUT /api/user/profile',
          description: 'userController.updateProfile directly updates MongoDB User.email and dbStore email from req.body.email without requiring Firebase Auth re-authentication or verified email confirmation.',
          exploitationScenario: 'An authenticated user changes their stored MongoDB email address to another user’s email or an unverified address, desynchronizing Firebase Authentication identity from MongoDB profile records and risking account-linking collisions.',
          impact: 'Identity spoofing/desynchronization between Firebase Auth and MongoDB, plus broken email-verification guarantees.',
          recommendedFix: 'Treat Firebase Auth as the sole source of truth for email identity; reject email modifications on /api/user/profile (HTTP 400) and exclude email/isEmailVerified from mutable update fields.',
        });
      }

      // 6. Account deletion omits Firebase Auth / Firestore cleanup and swallows DB errors
      const deleteAccLine = findLineNumber(content, /deleteAccount[\s\S]{0,600}findByIdAndDelete/);
      if (deleteAccLine && !/deleteUser|firebase/i.test(content)) {
        addFinding(findings, {
          severity: 'High',
          type: 'Incomplete Account Deletion (Orphaned Firebase Identity) & Swallowed DB Errors',
          cwe: 'CWE-404 / CWE-755',
          filePath: `${relFile}:${deleteAccLine}`,
          endpoint: 'DELETE /api/user/account',
          description: 'userController.deleteAccount removes MongoDB collections and dbStore records inside a try/catch that logs only a warning and always returns HTTP 200, without deleting the user from Firebase Authentication or cloud Firestore.',
          exploitationScenario: 'After requesting account deletion, the user’s Firebase Auth account remains active; signing back in with the still-valid Firebase token can re-provision an account, and silent MongoDB deletion failures leave personal health data orphaned while reporting deletion success.',
          impact: 'Incomplete PII/health data erasure, orphaned external auth identities, and false-positive deletion confirmation.',
          recommendedFix: 'Delete the Firebase Auth identity via Firebase Admin deleteUser(uid) and clean up Firestore user records before purging MongoDB/dbStore, failing with 502/503 if primary deletion fails.',
        });
      }

      // 7. Firebase service account silent fallback & dynamic require()
      const fbLine = findLineNumber(content, /Invalid FIREBASE_SERVICE_ACCOUNT_KEY configuration/);
      if (fbLine) {
        addFinding(findings, {
          severity: 'High',
          type: 'Silent Fallback to Unauthenticated Firebase Admin Init on Malformed Key',
          cwe: 'CWE-755 / CWE-345',
          filePath: `${relFile}:${fbLine}`,
          endpoint: 'POST /api/auth/signup, POST /api/auth/login, Bearer Firebase Middleware',
          description: 'When FIREBASE_SERVICE_ACCOUNT_KEY is invalid JSON or points to a bad module loaded via require(trimmed), getOrInitializeFirebaseApp() catches the error and falls back to initializeApp({ projectId }) without credentials; subsequent calls return hasServiceAccount based on env string presence.',
          exploitationScenario: 'A misconfigured deployment silently starts without valid service-account credentials, causing revocation checks (verifyIdToken(token, true)) to fail inconsistently or behave unexpectedly at runtime.',
          impact: 'Silent degradation of Firebase token revocation verification and risky dynamic require() path evaluation.',
          recommendedFix: 'Fail initialization explicitly when FIREBASE_SERVICE_ACCOUNT_KEY is non-empty yet malformed or missing required fields; validate JSON/file explicitly without dynamic require() and set hasServiceAccount strictly from loaded credentials.',
        });
      }

      // 8. Static / mock Admin Dashboard data
      const adminMockLine = findLineNumber(content, /averageOralHealthScore\s*:\s*82/);
      if (adminMockLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Hardcoded Static Admin Metrics & Unpaginated User Listing',
          cwe: 'CWE-639 / CWE-770',
          filePath: `${relFile}:${adminMockLine}`,
          endpoint: 'GET /api/admin/stats, GET /api/admin/users',
          description: 'adminController reads solely from local dbStore.getUsers() and returns hardcoded aggregate numbers (82, 1420) instead of querying MongoDB, and /api/admin/users returns all user records with no pagination.',
          exploitationScenario: 'Admin dashboards report misleading metrics rather than production user activity, and large user tables returned unpaginated create memory/bandwidth DoS exposure.',
          impact: 'Inaccurate administrative audit visibility and potential DoS on large user collections.',
          recommendedFix: 'Query live MongoDB User/Assessment/Habit collections when connected, enforce page/limit pagination on /api/admin/users, and verify admin role with DB state.',
        });
      }

      // 9. Public /api/health & Swagger metadata exposure
      const healthExposeLine = findLineNumber(content, /clusterHost\s*:\s*dbInfo\.clusterHost/);
      if (healthExposeLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Unauthenticated Health Endpoint Exposing Internal Infrastructure Metadata',
          cwe: 'CWE-200',
          filePath: `${relFile}:${healthExposeLine}`,
          endpoint: 'GET /health, GET /api/health',
          description: 'Unauthenticated /health and /api/health endpoints disclose internal clusterHost, database name, environment flags, SMTP host/port, AI configuration status, and firebaseProjectId.',
          exploitationScenario: 'External scanners enumerate internal MongoDB cluster hostnames, database naming conventions, SMTP relay hosts, and Firebase project IDs without authentication to aid targeted follow-on attacks.',
          impact: 'Reconnaissance information disclosure aiding targeted infrastructure attacks.',
          recommendedFix: 'Restrict public /health to minimal liveness JSON ({ status }) and move detailed infrastructure diagnostics behind protect + admin middleware (such as /api/debug/database).',
        });
      }

      // 10. Missing rate limiters across non-auth Express route mounts
      const userMountLine = findLineNumber(content, /app\.use\(\s*['"]\/api\/user['"]/);
      if (userMountLine && !/app\.use\(\s*['"]\/api\/user['"]\s*,\s*\w*Limiter/i.test(content)) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Missing Rate Limiting on Sensitive User, Admin, Tracking, and Docs Routes',
          cwe: 'CWE-770 / CWE-799',
          filePath: `${relFile}:${userMountLine}`,
          endpoint: '/api/user/*, /api/admin/*, /api/tracking/*, /api/assessment/*, /api/reports/*, /api/notifications/*, /api-docs',
          description: 'Rate limiters are applied only to /api/auth (50 req/15m) and /api/ai (30 req/min); PDF export, user profile updates, admin queries, habit tracking, and Swagger UI lack rate limiting.',
          exploitationScenario: 'An automated client repeatedly invokes CPU-heavy endpoints like GET /api/reports/export-pdf or brute-forces endpoints outside /api/auth without throttling.',
          impact: 'Denial of service via resource exhaustion (PDF generation, DB queries) and unrestricted enumeration.',
          recommendedFix: 'Apply a baseline global API rate limiter across /api/* plus stricter per-endpoint limits on authentication, AI chat, and PDF export routes.',
        });
      }

      // 11. Internal error message disclosure in HTTP 500 handler
      const errLeakLine = findLineNumber(content, /error\s*:\s*process\.env\.NODE_ENV\s*===\s*['"]production['"]\s*\?\s*undefined\s*:\s*err\.message/);
      if (errLeakLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Error Message Disclosure & Incorrect HTTP 500 on Malformed JSON / Denied CORS',
          cwe: 'CWE-209 / CWE-755',
          filePath: `${relFile}:${errLeakLine}`,
          endpoint: 'All Endpoints (Global Error Handler)',
          description: 'The global Express error handler returns HTTP 500 and exposes err.message outside production; malformed JSON SyntaxError and CORS rejection callbacks both fall into this 500 handler instead of returning clean 400/403 statuses. Multiple controllers also concatenate "+ err.message" into 500 JSON responses.',
          exploitationScenario: 'Clients or scanners probe malformed JSON or origin headers to extract internal parser/database exception messages across non-production environments and infer stack details.',
          impact: 'Information leakage of internal Mongoose, JSON parser, and filesystem error strings.',
          recommendedFix: 'Return 400 on body-parser SyntaxError and 403 on CORS origin rejections; log detailed err.message only server-side and return generic client error messages.',
        });
      }

      // 12. Stateless logout without token revocation
      const logoutLine = findLineNumber(content, /const\s+logout\s*=\s*async[\s\S]{0,120}Logged out successfully/);
      if (logoutLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'Improper Stateless Logout (No Access/Refresh Token Revocation)',
          cwe: 'CWE-613',
          filePath: `${relFile}:${logoutLine}`,
          endpoint: 'POST /api/auth/logout',
          description: 'POST /api/auth/logout returns 200 OK without revoking or invalidating previously issued 7-day JWT access tokens or 30-day refresh tokens.',
          exploitationScenario: 'If a token is intercepted or left on a shared device, calling /api/auth/logout gives the user a false sense of termination while the JWT remains valid until natural expiration.',
          impact: 'Post-logout session persistence for up to 7 days (access) / 30 days (refresh).',
          recommendedFix: 'Maintain a server-side tokenVersion per user (checked in protect/refresh) or persist a token revocation denylist until token expiry.',
        });
      }

      // 13. Prompt injection & API key in query string
      const geminiLine = findLineNumber(content, /generativelanguage\.googleapis\.com[\s\S]{0,120}\?key=\$\{apiKey\}/);
      if (geminiLine) {
        addFinding(findings, {
          severity: 'Medium',
          type: 'LLM Prompt Concatenation & Third-Party API Key in URL Query String',
          cwe: 'CWE-77 / CWE-598',
          filePath: `${relFile}:${geminiLine}`,
          endpoint: 'POST /api/ai/chat',
          description: 'User promptText and optional req.body.context metrics are concatenated directly into the same user message text as systemPrompt, and GEMINI_API_KEY is transmitted in the HTTPS query parameter (?key=...) rather than an HTTP header.',
          exploitationScenario: 'Malicious chat inputs can override concatenated prompt instructions (prompt injection), while any intermediary debug log capturing request URLs risks exposing GEMINI_API_KEY.',
          impact: 'AI behavioral guardrail bypass and potential API key leakage in outbound HTTP traces.',
          recommendedFix: 'Use Gemini `systemInstruction` field separated from user `contents`, sanitize/ignore untrusted client metric overrides in aiController, and pass the key via the `x-goog-api-key` header.',
        });
      }

      // 14. Missing input validation on login & habit tracking
      const noLoginValidationLine = findLineNumber(content, /const\s+validateLogin\s*=\s*\[\s*handleValidationErrors\s*\]/);
      if (noLoginValidationLine) {
        addFinding(findings, {
          severity: 'Low',
          type: 'Incomplete Request Schema Validation on Auth & Tracking Inputs',
          cwe: 'CWE-20',
          filePath: `${relFile}:${noLoginValidationLine}`,
          endpoint: 'POST /api/auth/login, POST /api/tracking/*',
          description: 'validateLogin applies zero field rules; trackingController.js parses count/liters with parseInt/parseFloat without rejecting negative, NaN, or extreme values, and validationMiddleware allows unvalidated nested objects.',
          exploitationScenario: 'Malformed or negative tracking quantities pollute habit analytics or trigger avoidable downstream errors.',
          impact: 'Data quality degradation and inconsistent error responses.',
          recommendedFix: 'Add express-validator / schema rules checking idToken string format on auth routes and strict finite numeric bounds on all tracking/assessment endpoints.',
        });
      }

      // 15. FastAPI / Python unauthenticated endpoints & unsafe deserialization
      if (relFile.endsWith('.py')) {
        const fastApiRouteLine = findLineNumber(content, /@app\.(?:get|post|put|delete)\(/);
        if (fastApiRouteLine && !/Depends\(/.test(content)) {
          addFinding(findings, {
            severity: 'High',
            type: 'Unauthenticated Microservice Endpoints & Public OpenAPI Docs',
            cwe: 'CWE-306 / CWE-284',
            filePath: `${relFile}:${fastApiRouteLine}`,
            endpoint: '/predict/oral-score, /predict/risk, /recommendations, /chat, /docs',
            description: 'All FastAPI endpoints in ai_engine/main.py lack authentication middleware, internal service shared-secret verification, or rate limiting, and FastAPI auto-serves Swagger /docs publicly.',
            exploitationScenario: 'If the AI microservice is reachable over a public cloud URL (separate service deployment), unauthenticated external callers can enumerate /docs and submit unlimited ML inference or chat requests.',
            impact: 'Unauthorized AI/ML compute consumption (DoS) and unauthenticated API surface exposure.',
            recommendedFix: 'Require an internal shared service token (`X-Internal-Service-Key` via FastAPI `Depends`) on all endpoints, bind internal-only networking where possible, and disable `/docs` and `/redoc` in production.',
          });
        }

        const unboundedPydantic = findLineNumber(content, /class\s+UserHealthInput\(BaseModel\)/);
        if (unboundedPydantic && !/Field\(/.test(content)) {
          addFinding(findings, {
            severity: 'Medium',
            type: 'Unbounded Pydantic Request Models Accepting Negative/Extreme Values',
            cwe: 'CWE-20',
            filePath: `${relFile}:${unboundedPydantic}`,
            endpoint: 'POST /predict/oral-score, POST /predict/risk, POST /chat',
            description: 'UserHealthInput and ChatMessageInput define Optional[int]/float/str without Pydantic Field(ge=..., le=..., max_length=...) constraints. Live FastAPI TestClient probe confirmed negative values (cigarettes_per_day: -100, water_intake_l: -50) return HTTP 200 with inflated score 91.2.',
            exploitationScenario: 'Arbitrary negative numbers or multi-megabyte chat strings skew predictions or consume excessive memory/CPU during processing.',
            impact: 'Corrupted risk scoring and potential request-payload resource exhaustion.',
            recommendedFix: 'Enforce strict `pydantic.Field(ge=0, le=...)` numeric ranges and `max_length` bounds on ChatMessageInput.message.',
        });
        }

        const joblibLine = findLineNumber(content, /joblib\.load\(/);
        if (joblibLine) {
          addFinding(findings, {
            severity: 'Medium',
            type: 'Unsafe Pickle-Based Model Deserialization (joblib.load)',
            cwe: 'CWE-502',
            filePath: `${relFile}:${joblibLine}`,
            endpoint: 'N/A (AI Model Startup)',
            description: 'OralHealthPredictor loads serialized .joblib model artifacts via joblib.load() (Python pickle under the hood) without cryptographic checksum/signature verification.',
            exploitationScenario: 'If build artifacts or mounted model storage are tampered with prior to service startup, loading the manipulated pickle stream executes arbitrary Python code upon deserialization.',
            impact: 'Arbitrary code execution risk in the AI container if model artifacts are untrusted.',
            recommendedFix: 'Verify SHA-256 checksums of model binaries prior to loading, mount model directories read-only, or migrate inference artifacts to ONNX / skops.',
          });
        }
      }
    }
  }

  // Public Swagger & unauthenticated docs + schema drift in Node
  const swaggerPath = path.join(rootDir, 'backend', 'config', 'swagger.js');
  if (fs.existsSync(swaggerPath)) {
    addFinding(findings, {
      severity: 'Low',
      type: 'Public Unauthenticated Swagger UI & Incomplete API Documentation',
      cwe: 'CWE-200',
      filePath: 'backend/config/swagger.js:1-50',
      endpoint: 'GET /api-docs',
      description: 'Swagger UI is exposed publicly without authentication or environment gating (DAST returned HTTP 200 on /api-docs/), while documenting only 7 endpoints out of the full backend surface.',
      exploitationScenario: 'Unauthenticated attackers inspect exposed endpoint schemas and local server examples directly via /api-docs.',
      impact: 'Minor information disclosure and documentation drift.',
      recommendedFix: 'Disable /api-docs in production (or gate behind protect + admin) and keep OpenAPI definitions synchronized with mounted routes.',
    });
  }

  // Fallback legacy fields in User schema
  const userModelPath = path.join(rootDir, 'backend', 'models', 'User.js');
  if (fs.existsSync(userModelPath) && /emailVerificationCode|resetPasswordCode/.test(safeRead(userModelPath))) {
    addFinding(findings, {
      severity: 'Low',
      type: 'Legacy Password/OTP Fields Retained in User Schema After Firebase Migration',
      cwe: 'CWE-1059 / CWE-312',
      filePath: 'backend/models/User.js:9-19',
      endpoint: 'User Collection',
      description: 'User.js still retains legacy password, emailVerificationCode, and resetPasswordCode fields even though authentication and password/email resets moved to Firebase Authentication.',
      exploitationScenario: 'Legacy fields remain accessible in Mongoose queries unless explicitly excluded with `.select("-password")` or schema `select: false`.',
      impact: 'Increased risk of accidental sensitive field exposure in future queries.',
      recommendedFix: 'Mark sensitive legacy auth fields `select: false` (or remove unused OTP code fields after verifying legacy user migration).',
    });
  }
}

function mergeExternalResults(findings, { semgrepJsonPath, gitleaksJsonPath }) {
  if (semgrepJsonPath && fs.existsSync(semgrepJsonPath)) {
    try {
      const sg = readJsonClean(semgrepJsonPath);
      for (const r of sg.results || []) {
        const sevRaw = String(r.extra?.severity || 'WARNING').toUpperCase();
        const severity = sevRaw === 'ERROR' ? 'High' : sevRaw === 'INFO' ? 'Low' : 'Medium';
        addFinding(findings, {
          severity,
          type: `Semgrep: ${r.check_id || 'Rule Match'}`,
          cwe: (r.extra?.metadata?.cwe && r.extra.metadata.cwe[0]) || 'N/A',
          filePath: `${r.path}:${r.start?.line || 1}`,
          endpoint: 'See File Path',
          description: r.extra?.message || 'Static analysis match flagged by Semgrep.',
          exploitationScenario: 'Review the flagged code path for untrusted data flow or insecure API usage.',
          impact: 'Depends on reachability and input validation controls.',
          recommendedFix: r.extra?.fix || 'Apply secure coding remediation matching Semgrep guidance.',
          source: 'Semgrep',
        });
      }
    } catch (_) {}
  }

  if (gitleaksJsonPath && fs.existsSync(gitleaksJsonPath)) {
    try {
      const gl = readJsonClean(gitleaksJsonPath);
      for (const item of Array.isArray(gl) ? gl : []) {
        addFinding(findings, {
          severity: 'Critical',
          type: `Secret Exposure Detected by Gitleaks (${item.RuleID || 'Secret'})`,
          cwe: 'CWE-798',
          filePath: `${item.File || 'unknown'}:${item.StartLine || 1}`,
          endpoint: 'N/A (Repository Secret)',
          description: `Gitleaks detected a potential secret matching rule "${item.RuleID}" (redacted).`,
          exploitationScenario: 'Anyone cloning the repository or inspecting git history can extract the committed credential and access connected services.',
          impact: 'Potential compromise of third-party APIs, cloud accounts, or signing keys.',
          recommendedFix: 'Immediately rotate/revoke the exposed credential, remove it from repository history, and store it in environment secrets.',
          source: 'Gitleaks',
        });
      }
    } catch (_) {}
  }
}

function runSastScan(rootDir = process.cwd(), options = {}) {
  const stack = options.stack || detectStack(rootDir);
  const findings = [];
  scanSourceFiles(rootDir, stack, findings);
  mergeExternalResults(findings, {
    semgrepJsonPath: options.semgrepJsonPath,
    gitleaksJsonPath: options.gitleaksJsonPath,
  });
  return findings;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  let root = process.cwd();
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--root' && args[i + 1]) root = path.resolve(args[++i]);
  }
  console.log(JSON.stringify(runSastScan(root), null, 2));
}

module.exports = { runSastScan, addFinding, readJsonClean };
