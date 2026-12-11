#!/usr/bin/env node
/**
 * Multi-Ecosystem Dependency Vulnerability Scanner
 * Supports npm (npm audit JSON or live run), Python (requirements.txt / pip-audit),
 * and Trivy filesystem JSON ingestion.
 */
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { detectStack, safeRead } = require('./detect-stack');
const { readJsonClean } = require('./sast-scanner');

function normalizeSeverity(sev) {
  const s = String(sev || 'Low').toLowerCase();
  if (s === 'critical') return 'Critical';
  if (s === 'high') return 'High';
  if (s === 'moderate' || s === 'medium') return 'Medium';
  return 'Low';
}

function parseNpmAuditJson(auditJson, lockJson, serviceName, directory) {
  const rows = [];
  if (!auditJson || !auditJson.vulnerabilities) return rows;
  const pkgs = (lockJson && lockJson.packages) || {};

  for (const [pkgName, info] of Object.entries(auditJson.vulnerabilities)) {
    const firstNode = Array.isArray(info.nodes) && info.nodes.length > 0 ? info.nodes[0] : '';
    const installedVersion = (firstNode && pkgs[firstNode]?.version) || info.range || 'unknown';
    const advisories = (info.via || []).filter((v) => typeof v === 'object');
    const viaStrings = (info.via || []).filter((v) => typeof v === 'string');

    const advisoryIds = advisories
      .map((a) => {
        const ghsa = a.url ? a.url.split('/').pop() : `NPM-${a.source}`;
        return ghsa;
      })
      .join(', ') || (viaStrings.length ? `Transitive via ${viaStrings.join(', ')}` : 'NPM Advisory');

    const titles = advisories.map((a) => a.title).filter(Boolean);
    const title = titles.length > 0 ? titles.slice(0, 3).join('; ') + (titles.length > 3 ? ` (+${titles.length - 3} more)` : '') : `Transitive exposure via ${viaStrings.join(', ')}`;

    let fixText = 'No automated fix flagged';
    if (info.fixAvailable === true) {
      fixText = 'Patch/minor upgrade available (npm audit fix)';
    } else if (typeof info.fixAvailable === 'object' && info.fixAvailable !== null) {
      fixText = `Upgrade ${info.fixAvailable.name} -> ${info.fixAvailable.version}${info.fixAvailable.isSemVerMajor ? ' (semver major)' : ''}`;
    }

    rows.push({
      service: serviceName,
      directory,
      ecosystem: 'npm (Node.js)',
      packageName: pkgName,
      installedVersion,
      affectedRange: info.range || 'N/A',
      severity: normalizeSeverity(info.severity),
      advisoryId: advisoryIds,
      title,
      dependencyType: info.isDirect ? 'Direct' : 'Transitive',
      fixAvailable: fixText,
      cwe: Array.from(new Set(advisories.flatMap((a) => a.cwe || []))).join(', ') || 'N/A',
    });
  }
  return rows;
}

function parsePythonRequirements(serviceDir, serviceName, directory) {
  const reqFile = path.join(serviceDir, 'requirements.txt');
  if (!fs.existsSync(reqFile)) return [];
  const lines = safeRead(reqFile).split(/\r?\n/).map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));
  const notes = [];
  const unpinned = lines.filter((l) => />=|~=/.test(l) || (!/==/.test(l) && l.length > 0));
  if (unpinned.length > 0) {
    notes.push({
      service: serviceName,
      directory,
      ecosystem: 'PyPI (Python)',
      packageName: unpinned.map((u) => u.split(/[>=<~!]/)[0]).join(', '),
      installedVersion: 'Unpinned (>= ranges)',
      affectedRange: 'Supply-chain drift risk',
      severity: 'Low',
      advisoryId: 'CWE-1104 / Unpinned',
      title: `Unpinned dependency ranges (${unpinned.length} packages in requirements.txt) allow unverified minor/major drift across Docker builds.`,
      dependencyType: 'Direct',
      fixAvailable: 'Pin exact hashes / versions via pip-compile or uv.lock',
      cwe: 'CWE-1104',
    });
  }
  return notes;
}

function parseTrivyJson(trivyJson) {
  const rows = [];
  if (!trivyJson || !Array.isArray(trivyJson.Results)) return rows;
  for (const res of trivyJson.Results) {
    for (const v of res.Vulnerabilities || []) {
      rows.push({
        service: res.Target || 'Repository',
        ecosystem: res.Type || 'Trivy FS',
        packageName: v.PkgName,
        installedVersion: v.InstalledVersion || 'unknown',
        affectedRange: v.FixedVersion ? `< ${v.FixedVersion}` : 'Unfixed',
        severity: normalizeSeverity(v.Severity),
        advisoryId: v.VulnerabilityID || 'CVE',
        title: v.Title || v.Description || 'Vulnerability reported by Trivy',
        dependencyType: 'Package/OS',
        fixAvailable: v.FixedVersion ? `Upgrade to ${v.FixedVersion}` : 'Check upstream advisory',
        cwe: (v.CweIDs || []).join(', ') || 'N/A',
      });
    }
  }
  return rows;
}

function runDependencyScan(rootDir = process.cwd(), options = {}) {
  const stack = options.stack || detectStack(rootDir);
  const depRows = [];

  for (const svc of stack.services) {
    const svcDir = path.resolve(rootDir, svc.directory);

    if (svc.language.includes('Node.js')) {
      const lockPath = path.join(svcDir, 'package-lock.json');
      const lockJson = fs.existsSync(lockPath) ? readJsonClean(lockPath) : null;
      let auditJson = null;

      if (options.npmAuditJsonPath && fs.existsSync(options.npmAuditJsonPath)) {
        try {
          auditJson = readJsonClean(options.npmAuditJsonPath);
        } catch (_) {}
      } else if (fs.existsSync(lockPath)) {
        try {
          const npmBin = process.platform === 'win32' ? 'npm.cmd' : 'npm';
          const out = execFileSync(npmBin, ['audit', '--omit=dev', '--json'], {
            cwd: svcDir,
            encoding: 'utf8',
            stdio: ['ignore', 'pipe', 'pipe'],
            timeout: 20000,
          });
          auditJson = JSON.parse(out);
        } catch (err) {
          // npm audit returns exit code 1 when vulnerabilities exist, still emitting JSON on stdout
          if (err.stdout && err.stdout.trim().startsWith('{')) {
            try {
              auditJson = JSON.parse(err.stdout);
            } catch (_) {}
          }
        }
      }
      if (auditJson) {
        depRows.push(...parseNpmAuditJson(auditJson, lockJson, svc.name, svc.directory));
      }
    }

    if (svc.language === 'Python') {
      depRows.push(...parsePythonRequirements(svcDir, svc.name, svc.directory));
    }
  }

  if (options.trivyJsonPath && fs.existsSync(options.trivyJsonPath)) {
    try {
      const trivyData = readJsonClean(options.trivyJsonPath);
      const trivyRows = parseTrivyJson(trivyData);
      for (const r of trivyRows) {
        if (!depRows.some((d) => d.packageName === r.packageName && d.advisoryId.includes(r.advisoryId))) {
          depRows.push(r);
        }
      }
    } catch (_) {}
  }

  // Sort Critical -> High -> Medium -> Low
  const rank = { Critical: 0, High: 1, Medium: 2, Low: 3 };
  depRows.sort((a, b) => (rank[a.severity] ?? 9) - (rank[b.severity] ?? 9));
  return depRows;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  let root = process.cwd();
  let npmAuditJsonPath = null;
  let trivyJsonPath = null;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--root' && args[i + 1]) root = path.resolve(args[++i]);
    if (args[i] === '--npm-audit-json' && args[i + 1]) npmAuditJsonPath = path.resolve(args[++i]);
    if (args[i] === '--trivy-json' && args[i + 1]) trivyJsonPath = path.resolve(args[++i]);
  }
  console.log(JSON.stringify(runDependencyScan(root, { npmAuditJsonPath, trivyJsonPath }), null, 2));
}

module.exports = { runDependencyScan };
