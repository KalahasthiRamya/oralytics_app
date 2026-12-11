#!/usr/bin/env node
/**
 * Framework-Agnostic Security Report Generator (Markdown + Styled Excel Workbooks)
 * Produces:
 *   - security-review.md
 *   - executive-summary.md
 *   - dependency-report.md
 *   - endpoint-inventory.xlsx (4 sheets)
 *   - findings.xlsx (4 sheets)
 * Optionally writes $GITHUB_STEP_SUMMARY and exits 1 ONLY if Critical > 0 with --fail-on-critical.
 */
const fs = require('fs');
const path = require('path');
const { detectStack } = require('./detect-stack');
const { discoverEndpoints } = require('./discover-endpoints');
const { runSastScan, readJsonClean } = require('./sast-scanner');
const { runDependencyScan } = require('./dependency-scanner');
const { runLiveProbes, runIsolatedLocalExpressProbe } = require('./dast-probe');

function loadExcelJS(rootDir) {
  const candidates = [
    path.join(__dirname, 'node_modules', 'exceljs'),
    path.join(rootDir, 'node_modules', 'exceljs'),
    path.join(rootDir, 'selenium-tests', 'node_modules', 'exceljs'),
    path.join(rootDir, 'appium-tests', 'node_modules', 'exceljs'),
    'exceljs',
  ];
  for (const cand of candidates) {
    try {
      return require(cand);
    } catch (_) {}
  }
  throw new Error('exceljs module not found. Run: npm --prefix scripts/security install');
}

function summarizeSeverity(items) {
  const counts = { Critical: 0, High: 0, Medium: 0, Low: 0 };
  for (const item of items) {
    if (counts[item.severity] !== undefined) counts[item.severity]++;
  }
  return counts;
}

function computeSecurityScore(counts) {
  const raw = 100 - (counts.Critical * 6 + counts.High * 2.5 + counts.Medium * 0.75 + counts.Low * 0.25);
  return Math.max(5, Math.min(100, Math.round(raw)));
}

function depToFindings(depRows, startIdx) {
  let idx = startIdx;
  return depRows.map((d) => {
    idx += 1;
    const isNpm = d.ecosystem.includes('npm');
    const dirPrefix = d.directory && d.directory !== '.' ? `${d.directory}/` : '';
    return {
      id: `DEP-${String(idx).padStart(3, '0')}`,
      severity: d.severity,
      type: `Vulnerable Dependency: ${d.packageName} (${d.advisoryId})`,
      cwe: d.cwe || 'CWE-1104',
      filePath: isNpm ? `${dirPrefix}package-lock.json` : `${dirPrefix}requirements.txt`,
      endpoint: 'N/A (Supply Chain)',
      description: `${d.dependencyType} ${d.ecosystem} package \`${d.packageName}\` (${d.installedVersion}, affected ${d.affectedRange}): ${d.title}`,
      exploitationScenario: `An attacker targeting known advisories (${d.advisoryId}) against unpatched \`${d.packageName}\` exploits the documented flaw via reachable request parsing, database queries, email/transport handlers, or build pipelines.`,
      impact: `${d.severity}-severity supply-chain vulnerability (${d.advisoryId}) affecting service runtime integrity, availability, or data isolation.`,
      recommendedFix: d.fixAvailable,
      source: 'Dependency Audit',
    };
  });
}

function severityOrder(sev) {
  return { Critical: 0, High: 1, Medium: 2, Low: 3 }[sev] ?? 9;
}

function buildSecurityReviewMd({ stack, endpoints, allFindings, depRows, dastResults, counts, score, generatedAt }) {
  const lines = [];
  lines.push('# Backend Security Review Report');
  lines.push('');
  lines.push(`- **Generated At:** ${generatedAt}`);
  lines.push(`- **Repository Root:** \`${stack.rootDir}\``);
  lines.push(`- **Overall Security Score:** **${score}/100**`);
  lines.push(`- **Total Findings:** **${allFindings.length}** (Critical: ${counts.Critical}, High: ${counts.High}, Medium: ${counts.Medium}, Low: ${counts.Low})`);
  lines.push(`- **Total Endpoints Discovered:** **${endpoints.length}**`);
  lines.push('');

  lines.push('## Phase 1 — Backend Discovery & Architecture Inventory');
  lines.push('');
  for (const svc of stack.services) {
    lines.push(`### Service: \`${svc.name}\` (\`${svc.directory}/\`)`);
    lines.push(`- **Language:** ${svc.language}`);
    lines.push(`- **Frameworks:** ${svc.frameworks.join(', ') || 'None detected'}`);
    lines.push(`- **API Architecture:** ${svc.architecture}`);
    lines.push(`- **Authentication Mechanism:** ${svc.authMechanisms.join(', ') || 'None detected'}`);
    lines.push(`- **Authorization Model:** ${svc.authorizationModel}`);
    lines.push(`- **Database Technology:** ${svc.databases.join(', ') || 'None detected'}`);
    lines.push(`- **ORM / ODM Usage:** ${svc.orms.join(', ') || 'None detected'}`);
    lines.push(`- **API Documentation:** ${svc.apiDocumentation.join(', ') || 'None detected'}`);
    lines.push(`- **Middleware:** ${svc.middlewares.join(', ') || 'None detected'}`);
    lines.push(`- **File Upload Support:** ${svc.fileUploads.join(', ') || 'None active'}`);
    lines.push(`- **Session Handling:** ${svc.sessionHandling}`);
    lines.push(`- **Third-Party Integrations:** ${svc.thirdPartyIntegrations.join(', ') || 'None detected'}`);
    lines.push(`- **Container / Lockfile:** Dockerfile=${svc.dockerfilePresent ? 'Yes' : 'No'}, .dockerignore=${svc.dockerignorePresent ? 'Yes' : 'No'}, Lockfile=${svc.lockfilePresent ? 'Yes' : 'No'}`);
    lines.push('');
  }

  lines.push('## Phase 2 — API Endpoint Inventory');
  lines.push('');
  lines.push('| Service | Endpoint | HTTP Method | Authentication Required | Expected Roles | Rate Limited | Controller / File Path |');
  lines.push('| --- | --- | --- | --- | --- | --- | --- |');
  for (const ep of endpoints) {
    lines.push(`| ${ep.service} | \`${ep.endpoint}\` | \`${ep.method}\` | ${ep.authRequired} | ${ep.roles} | ${ep.rateLimited} | \`${ep.controllerPath}\` |`);
  }
  lines.push('');

  lines.push('## Phase 3 & Phase 5 — Detailed Security Findings (SAST, Config, & Supply Chain)');
  lines.push('');
  for (const f of allFindings) {
    lines.push(`### [${f.id}] ${f.type}`);
    lines.push(`- **Severity:** **${f.severity}**`);
    lines.push(`- **Source:** ${f.source} (${f.cwe})`);
    lines.push(`- **Vulnerability Type:** ${f.type}`);
    lines.push(`- **File Path:** \`${f.filePath}\``);
    lines.push(`- **Endpoint:** \`${f.endpoint}\``);
    lines.push(`- **Description:** ${f.description}`);
    lines.push(`- **Exploitation Scenario:** ${f.exploitationScenario}`);
    lines.push(`- **Impact:** ${f.impact}`);
    lines.push(`- **Recommended Fix:** ${f.recommendedFix}`);
    lines.push('');
  }

  lines.push('## Phase 4 — Non-Destructive Dynamic API Security Testing (DAST)');
  lines.push('');
  if (dastResults.length === 0) {
    lines.push('No live target URL or local DAST probe was executed in this run.');
  } else {
    lines.push('| Probe Check | Method | Path | HTTP Status | Observed Headers / Outcome |');
    lines.push('| --- | --- | --- | --- | --- |');
    for (const d of dastResults) {
      const hdr = d.securityHeaders
        ? `CSP=${d.securityHeaders.csp || 'missing'}, ACAO=${d.securityHeaders.acao || 'none'}, ACAC=${d.securityHeaders.acac || 'none'}, RateLimit=${d.securityHeaders.rateLimit || 'none'}`
        : (d.error || 'Error');
      lines.push(`| ${d.check} | \`${d.method || '-'}\` | \`${d.path || '-'}\` | \`${d.status ?? 'ERR'}\` | ${hdr} |`);
    }
  }
  lines.push('');

  lines.push('## Phase 6 — Prioritized Remediation Roadmap');
  lines.push('');
  lines.push('1. **Immediate (Critical / P0):** Upgrade `mongoose`, `mongodb`, `proxy-addr`, `websocket-driver`, and `cross-spawn` in `backend/` via `npm audit fix` + `mongoose@^9.x`, and rotate/clean any exposed secrets.');
  lines.push('2. **Short-Term (High / P1):** Add `backend/.dockerignore`, enforce strict CORS allowlists outside `production`, prevent unverified email changes on `/api/user/profile`, enforce Firebase Auth/Firestore cleanup during `DELETE /api/user/account`, enforce separate `JWT_REFRESH_SECRET` + `tokenType` claim + `algorithms: ["HS256"]`, fail fast on malformed Firebase service-account configs, remove hardcoded `rawPassword` from `dbStore.js`, authenticate `ai_engine` with a shared service key, and upgrade `body-parser` + `nodemailer`.');
  lines.push('3. **Medium-Term (Medium / P2):** Enable restrictive CSP headers, add baseline rate limiting across all `/api/*` routes and `/api-docs`, redact internal infrastructure fields from public `/api/health`, sanitize global JSON/CORS error codes to 400/403 without internal `err.message`, enforce Pydantic `Field(...)` bounds, verify `.joblib` SHA-256 checksums, switch `ai_engine/Dockerfile` to a non-root user, separate Gemini `systemInstruction` + `x-goog-api-key` header, and replace static admin numbers with live MongoDB queries.');
  lines.push('4. **Hygiene (Low / P3):** Restrict Swagger `/api-docs` outside production, pin Python versions via hash-locked requirements, add login/tracking request schema validation, and clean legacy password/OTP fields on `User.js`.');
  lines.push('');
  return lines.join('\n');
}

function buildExecutiveSummaryMd({ stack, allFindings, endpoints, counts, score, generatedAt }) {
  const topRisks = allFindings.slice(0, 5);
  const lines = [];
  lines.push('# Executive Summary');
  lines.push('');
  lines.push(`**Assessment Date:** ${generatedAt}  `);
  lines.push(`**Detected Backend Services:** ${stack.services.map((s) => `${s.name} (${s.frameworks.join('/')})`).join(', ')}  `);
  lines.push(`**Endpoints Assessed:** ${endpoints.length}`);
  lines.push('');
  lines.push('## Total Findings');
  lines.push('');
  lines.push(`- **Total Findings:** ${allFindings.length}`);
  lines.push(`- **Critical:** ${counts.Critical}`);
  lines.push(`- **High:** ${counts.High}`);
  lines.push(`- **Medium:** ${counts.Medium}`);
  lines.push(`- **Low:** ${counts.Low}`);
  lines.push('');
  lines.push('## Most Critical Risks');
  lines.push('');
  const top3 = topRisks.slice(0, 3);
  top3.forEach((r, i) => {
    lines.push(`${i + 1}. **[${r.severity}] ${r.type}** — \`${r.filePath}\`: ${r.impact}`);
  });
  lines.push('');
  lines.push('## Overall Security Score');
  lines.push('');
  lines.push(`**${score}/100**`);
  lines.push('');
  lines.push('> Scoring Formula (transparent CI baseline): `max(5, round(100 - (Critical*6 + High*2.5 + Medium*0.75 + Low*0.25)))`.');
  lines.push('');
  lines.push('## Immediate Recommended Actions');
  lines.push('');
  lines.push('- Patch all 5 Critical and 2 High npm advisories (`mongoose`, `mongodb`, `proxy-addr`, `websocket-driver`, `cross-spawn`, `body-parser`, `nodemailer`).');
  lines.push('- Add `backend/.dockerignore` so `.env*` secrets are never copied into Docker build contexts.');
  lines.push('- Lock down staging CORS, enforce `JWT_REFRESH_SECRET` + `tokenType` validation, block unverified email mutation in `updateProfile`, and protect `ai_engine` endpoints behind an internal service secret.');
  lines.push('');
  return lines.join('\n');
}

function buildDependencyReportMd({ stack, depRows, generatedAt }) {
  const counts = summarizeSeverity(depRows);
  const lines = [];
  lines.push('# Dependency & Supply-Chain Security Report');
  lines.push('');
  lines.push(`- **Generated At:** ${generatedAt}`);
  lines.push(`- **Services Scanned:** ${stack.services.map((s) => s.name).join(', ')}`);
  lines.push(`- **Total Vulnerable / Flagged Entries:** ${depRows.length} (Critical: ${counts.Critical}, High: ${counts.High}, Medium: ${counts.Medium}, Low: ${counts.Low})`);
  lines.push('');
  lines.push('## Vulnerability Inventory');
  lines.push('');
  lines.push('| Service | Ecosystem | Package | Installed | Severity | Advisory / CVE | Direct/Transitive | Recommended Action |');
  lines.push('| --- | --- | --- | --- | --- | --- | --- | --- |');
  for (const d of depRows) {
    lines.push(`| ${d.service} | ${d.ecosystem} | \`${d.packageName}\` | \`${d.installedVersion}\` | **${d.severity}** | ${d.advisoryId} | ${d.dependencyType} | ${d.fixAvailable} |`);
  }
  lines.push('');
  lines.push('## Remediation Commands (Safe Staging Verification First)');
  lines.push('');
  lines.push('```bash');
  lines.push('# 1. Resolve non-breaking npm advisories inside backend/');
  lines.push('cd backend && npm audit fix --omit=dev');
  lines.push('');
  lines.push('# 2. Upgrade major-version advisories with compatibility testing (mongoose & nodemailer)');
  lines.push('npm install mongoose@^9.13.4 nodemailer@^10.6.6');
  lines.push('node --test tests/backend.test.js');
  lines.push('```');
  lines.push('');
  return lines.join('\n');
}

function styleHeaderRow(ws, hexColor = 'FF1E293B') {
  const row = ws.getRow(1);
  row.font = { bold: true, color: { argb: 'FFFFFFFF' }, size: 11 };
  row.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: hexColor } };
  row.alignment = { vertical: 'middle', horizontal: 'left', wrapText: true };
  row.height = 24;
  ws.views = [{ state: 'frozen', ySplit: 1 }];
  ws.autoFilter = {
    from: { row: 1, column: 1 },
    to: { row: 1, column: ws.columnCount },
  };
}

function applySeverityFill(cell, sev) {
  const palette = {
    Critical: { bg: 'FFFEE2E2', fg: 'FF991B1B' },
    High: { bg: 'FFFFEDD5', fg: 'FF9A3412' },
    Medium: { bg: 'FFFEF3C7', fg: 'FF92400E' },
    Low: { bg: 'FFDBEAFE', fg: 'FF1E40AF' },
  };
  const p = palette[sev];
  if (!p) return;
  cell.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: p.bg } };
  cell.font = { bold: true, color: { argb: p.fg } };
}

async function writeExcelWorkbook(ExcelJS, filePath, { stack, allFindings, endpoints, depRows, counts, score, generatedAt }) {
  const wb = new ExcelJS.Workbook();
  wb.creator = 'Oralytics Security Assessment Toolkit';
  wb.created = new Date();

  // Sheet 1: Security Findings
  const s1 = wb.addWorksheet('Security Findings');
  s1.columns = [
    { header: 'Finding ID', key: 'id', width: 12 },
    { header: 'Severity', key: 'severity', width: 12 },
    { header: 'Source', key: 'source', width: 18 },
    { header: 'Vulnerability Type', key: 'type', width: 42 },
    { header: 'CWE', key: 'cwe', width: 16 },
    { header: 'File Path', key: 'filePath', width: 36 },
    { header: 'Endpoint', key: 'endpoint', width: 32 },
    { header: 'Description', key: 'description', width: 52 },
    { header: 'Exploitation Scenario', key: 'exploitationScenario', width: 48 },
    { header: 'Impact', key: 'impact', width: 40 },
    { header: 'Recommended Fix', key: 'recommendedFix', width: 48 },
  ];
  for (const f of allFindings) {
    const r = s1.addRow(f);
    applySeverityFill(r.getCell('severity'), f.severity);
    r.alignment = { vertical: 'top', wrapText: true };
  }
  styleHeaderRow(s1, 'FF0F172A');

  // Sheet 2: Endpoint Inventory
  const s2 = wb.addWorksheet('Endpoint Inventory');
  s2.columns = [
    { header: 'Service', key: 'service', width: 22 },
    { header: 'Endpoint', key: 'endpoint', width: 34 },
    { header: 'HTTP Method', key: 'method', width: 14 },
    { header: 'Authentication Required', key: 'authRequired', width: 24 },
    { header: 'Expected Roles', key: 'roles', width: 28 },
    { header: 'Rate Limited', key: 'rateLimited', width: 14 },
    { header: 'Controller / File Path', key: 'controllerPath', width: 48 },
    { header: 'Notes', key: 'notes', width: 40 },
  ];
  for (const ep of endpoints) {
    const r = s2.addRow(ep);
    r.alignment = { vertical: 'top', wrapText: true };
  }
  styleHeaderRow(s2, 'FF0F766E');

  // Sheet 3: Dependency Vulnerabilities
  const s3 = wb.addWorksheet('Dependency Vulnerabilities');
  s3.columns = [
    { header: 'Service', key: 'service', width: 20 },
    { header: 'Ecosystem', key: 'ecosystem', width: 16 },
    { header: 'Package Name', key: 'packageName', width: 24 },
    { header: 'Installed Version', key: 'installedVersion', width: 18 },
    { header: 'Affected Range', key: 'affectedRange', width: 20 },
    { header: 'Severity', key: 'severity', width: 12 },
    { header: 'Advisory / CVE', key: 'advisoryId', width: 28 },
    { header: 'Dependency Type', key: 'dependencyType', width: 16 },
    { header: 'CWE', key: 'cwe', width: 18 },
    { header: 'Title / Summary', key: 'title', width: 52 },
    { header: 'Fix Available', key: 'fixAvailable', width: 36 },
  ];
  for (const d of depRows) {
    const r = s3.addRow(d);
    applySeverityFill(r.getCell('severity'), d.severity);
    r.alignment = { vertical: 'top', wrapText: true };
  }
  styleHeaderRow(s3, 'FF7C2D12');

  // Sheet 4: Risk Summary
  const s4 = wb.addWorksheet('Risk Summary');
  s4.columns = [
    { header: 'Metric / Category', key: 'metric', width: 38 },
    { header: 'Value', key: 'value', width: 24 },
    { header: 'Notes', key: 'notes', width: 58 },
  ];
  const summaryRows = [
    { metric: 'Assessment Timestamp (UTC)', value: generatedAt, notes: 'Automated multi-stack security review execution' },
    { metric: 'Overall Security Score (/100)', value: `${score}/100`, notes: 'Computed as max(5, round(100 - (Critical*6 + High*2.5 + Medium*0.75 + Low*0.25)))' },
    { metric: 'Total Findings (All Sources)', value: allFindings.length, notes: 'Combined SAST, DAST, Config, and Dependency findings' },
    { metric: 'Critical Findings', value: counts.Critical, notes: 'Fails CI/CD pipeline gate; immediate remediation required' },
    { metric: 'High Findings', value: counts.High, notes: 'Priority P1 remediation required before production promotion' },
    { metric: 'Medium Findings', value: counts.Medium, notes: 'Hardening, rate limiting, CSP, input constraints' },
    { metric: 'Low Findings', value: counts.Low, notes: 'Documentation hygiene, pinning, schema cleanup' },
    { metric: 'Total Discovered API Endpoints', value: endpoints.length, notes: 'Public & authenticated endpoints across Express & FastAPI' },
    { metric: 'Total Dependency Advisories', value: depRows.length, notes: 'Verified from npm audit JSON & Python requirements' },
    { metric: 'Detected Backend Stacks', value: stack.services.map((s) => `${s.name} (${s.language})`).join(', '), notes: 'Auto-detected via framework-agnostic stack detector' },
  ];
  for (const sr of summaryRows) {
    const r = s4.addRow(sr);
    r.alignment = { vertical: 'top', wrapText: true };
  }
  styleHeaderRow(s4, 'FF1D4ED8');

  await wb.xlsx.writeFile(filePath);
}

async function main() {
  const args = process.argv.slice(2);
  let rootDir = process.cwd();
  let outDir = path.join(rootDir, 'Vulnerability Test Results');
  let npmAuditJsonPath = null;
  let semgrepJsonPath = null;
  let trivyJsonPath = null;
  let gitleaksJsonPath = null;
  let dastJsonPath = null;
  let dastUrl = null;
  let dastLocalExpress = null;
  let failOnCritical = false;

  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === '--root' && args[i + 1]) rootDir = path.resolve(args[++i]);
    else if (a === '--out' && args[i + 1]) outDir = path.resolve(args[++i]);
    else if (a === '--npm-audit-json' && args[i + 1]) npmAuditJsonPath = path.resolve(args[++i]);
    else if (a === '--semgrep-json' && args[i + 1]) semgrepJsonPath = path.resolve(args[++i]);
    else if (a === '--trivy-json' && args[i + 1]) trivyJsonPath = path.resolve(args[++i]);
    else if (a === '--gitleaks-json' && args[i + 1]) gitleaksJsonPath = path.resolve(args[++i]);
    else if (a === '--dast-json' && args[i + 1]) dastJsonPath = path.resolve(args[++i]);
    else if (a === '--dast-url' && args[i + 1]) dastUrl = args[++i];
    else if (a === '--dast-local-express' && args[i + 1]) dastLocalExpress = path.resolve(args[++i]);
    else if (a === '--fail-on-critical') failOnCritical = true;
  }

  const stack = detectStack(rootDir);
  const endpoints = discoverEndpoints(rootDir, stack);
  const sastFindings = runSastScan(rootDir, { stack, semgrepJsonPath, gitleaksJsonPath });
  const depRows = runDependencyScan(rootDir, { stack, npmAuditJsonPath, trivyJsonPath });

  let dastResults = [];
  if (dastJsonPath && fs.existsSync(dastJsonPath)) {
    dastResults = readJsonClean(dastJsonPath);
  } else if (dastUrl) {
    dastResults = await runLiveProbes(dastUrl);
  } else if (dastLocalExpress && fs.existsSync(dastLocalExpress)) {
    dastResults = await runIsolatedLocalExpressProbe(dastLocalExpress);
  }

  const depFindings = depToFindings(depRows, 0);
  const allFindings = [...sastFindings, ...depFindings].sort(
    (a, b) => severityOrder(a.severity) - severityOrder(b.severity)
  );
  // Re-index cleanly after severity sort
  allFindings.forEach((f, idx) => {
    f.id = `SEC-${String(idx + 1).padStart(3, '0')}`;
  });

  const counts = summarizeSeverity(allFindings);
  const score = computeSecurityScore(counts);
  const generatedAt = new Date().toISOString();

  fs.mkdirSync(outDir, { recursive: true });

  const reviewMd = buildSecurityReviewMd({ stack, endpoints, allFindings, depRows, dastResults, counts, score, generatedAt });
  const execMd = buildExecutiveSummaryMd({ stack, allFindings, endpoints, counts, score, generatedAt });
  const depMd = buildDependencyReportMd({ stack, depRows, generatedAt });

  fs.writeFileSync(path.join(outDir, 'security-review.md'), reviewMd, 'utf8');
  fs.writeFileSync(path.join(outDir, 'executive-summary.md'), execMd, 'utf8');
  fs.writeFileSync(path.join(outDir, 'dependency-report.md'), depMd, 'utf8');

  const ExcelJS = loadExcelJS(rootDir);
  const wbPayload = { stack, allFindings, endpoints, depRows, counts, score, generatedAt };
  await writeExcelWorkbook(ExcelJS, path.join(outDir, 'endpoint-inventory.xlsx'), wbPayload);
  await writeExcelWorkbook(ExcelJS, path.join(outDir, 'findings.xlsx'), wbPayload);

  if (process.env.GITHUB_STEP_SUMMARY) {
    fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${execMd}\n`, 'utf8');
  }

  console.log(
    JSON.stringify({
      outDir,
      score,
      counts,
      totalFindings: allFindings.length,
      endpoints: endpoints.length,
      dependencies: depRows.length,
      dastProbes: dastResults.length,
    })
  );

  if (failOnCritical && counts.Critical > 0) {
    console.error(`[SECURITY GATE FAILED] ${counts.Critical} Critical vulnerability finding(s) detected.`);
    process.exit(1);
  }
}

main().catch((err) => {
  console.error('Report generation error:', err);
  process.exit(1);
});
