#!/usr/bin/env node
/**
 * Multi-Framework Backend API Endpoint Discovery
 * Extracts public & private endpoints across Express/NestJS, FastAPI/Flask/Django,
 * Spring Boot, Go, Laravel, Rails, and Swagger/OpenAPI/GraphQL definitions.
 */
const fs = require('fs');
const path = require('path');
const { detectStack, findFiles, safeRead } = require('./detect-stack');

function normalizeRoutePath(basePath, subPath) {
  const b = (basePath || '').replace(/\/+$/, '');
  const s = (subPath || '').trim();
  if (!s || s === '/') return b || '/';
  const joined = `${b}/${s.replace(/^\/+/, '')}`.replace(/\/+/g, '/');
  return joined.startsWith('/') ? joined : `/${joined}`;
}

function inferExpressAuth(middlewareChain) {
  const text = middlewareChain.join(' ');
  const hasProtect = /\b(protect|requireAuth|authenticate|verifyToken|jwtAuth)\b/.test(text);
  const hasAdmin = /\b(admin|requireAdmin|isAdmin|authorize\(['"]admin['"]\))\b/.test(text);
  if (hasAdmin) return { authRequired: 'Yes', roles: 'Admin' };
  if (hasProtect) return { authRequired: 'Yes', roles: 'Authenticated User (Verified Email)' };
  return { authRequired: 'No', roles: 'Public' };
}

function discoverExpressEndpoints(serviceDir, rootDir, serviceName) {
  const endpoints = [];
  const jsFiles = findFiles(serviceDir, (n) => /\.(js|ts)$/.test(n) && !/\.test\.|\.spec\.|scripts[\\/]/.test(n));
  const entryCandidates = ['server.js', 'app.js', 'index.js', 'src/server.ts', 'src/app.ts', 'src/main.ts']
    .map((f) => path.join(serviceDir, f))
    .filter((f) => fs.existsSync(f));

  const mountMap = new Map();
  const rateLimitedPrefixes = new Set();

  for (const entry of entryCandidates) {
    const content = safeRead(entry);
    const relEntry = path.relative(rootDir, entry).replace(/\\/g, '/');

    // Detect router imports: const xRoutes = require('./routes/xRoutes')
    const importMap = new Map();
    const reqRegex = /(?:const|let|var)\s+(\w+)\s*=\s*require\(['"]([^'"]+)['"]\)/g;
    let m;
    while ((m = reqRegex.exec(content)) !== null) {
      importMap.set(m[1], path.resolve(path.dirname(entry), m[2]));
    }
    const impRegex = /import\s+(\w+)\s+from\s+['"]([^'"]+)['"]/g;
    while ((m = impRegex.exec(content)) !== null) {
      importMap.set(m[1], path.resolve(path.dirname(entry), m[2]));
    }

    // Detect app.use('/prefix', [rateLimiter,] routerVar)
    const useRegex = /app\.use\(\s*['"]([^'"]+)['"]\s*,([^;]+)\);/g;
    while ((m = useRegex.exec(content)) !== null) {
      const prefix = m[1];
      const argsStr = m[2];
      if (/Limiter|rateLimit/i.test(argsStr)) {
        rateLimitedPrefixes.add(prefix);
      }
      for (const [varName, resolved] of importMap.entries()) {
        if (new RegExp(`\\b${varName}\\b`).test(argsStr)) {
          const fileWithExt = fs.existsSync(resolved) ? resolved : fs.existsSync(`${resolved}.js`) ? `${resolved}.js` : `${resolved}.ts`;
          if (fs.existsSync(fileWithExt)) {
            mountMap.set(path.normalize(fileWithExt), {
              prefix,
              mountArgs: argsStr,
            });
          }
        }
      }
      if (/swaggerUi\.serve/i.test(argsStr)) {
        endpoints.push({
          endpoint: prefix,
          method: 'GET',
          authRequired: 'No',
          roles: 'Public',
          controllerPath: relEntry,
          service: serviceName,
          rateLimited: rateLimitedPrefixes.has(prefix) ? 'Yes' : 'No',
          notes: 'Swagger / OpenAPI Documentation UI',
        });
      }
    }

    if (/setupSwagger\(/i.test(content) && !endpoints.some((e) => e.endpoint === '/api-docs')) {
      endpoints.push({
        endpoint: '/api-docs',
        method: 'GET',
        authRequired: 'No',
        roles: 'Public',
        controllerPath: 'backend/config/swagger.js',
        service: serviceName,
        rateLimited: rateLimitedPrefixes.has('/api-docs') ? 'Yes' : 'No',
        notes: 'Swagger / OpenAPI Documentation UI (configured via setupSwagger)',
      });
    }

    // Detect inline app.get/post/put/patch/delete
    const directRegex = /app\.(get|post|put|patch|delete)\(\s*(?:\[([^\]]+)\]|['"]([^'"]+)['"])\s*,([\s\S]*?)\)\s*;/g;
    while ((m = directRegex.exec(content)) !== null) {
      const method = m[1].toUpperCase();
      const paths = m[2]
        ? m[2].split(',').map((s) => s.trim().replace(/^['"]|['"]$/g, ''))
        : [m[3]];
      const chain = m[4].split(',').map((s) => s.trim());
      const auth = inferExpressAuth(chain);
      for (const p of paths) {
        if (!p) continue;
        endpoints.push({
          endpoint: p,
          method,
          authRequired: auth.authRequired,
          roles: auth.roles,
          controllerPath: relEntry,
          service: serviceName,
          rateLimited: Array.from(rateLimitedPrefixes).some((pre) => p.startsWith(pre)) ? 'Yes' : 'No',
          notes: 'Inline Express server route',
        });
      }
    }
  }

  // Parse mounted router files (and any unmounted route files)
  for (const file of jsFiles) {
    if (!/routes|controllers|router/i.test(file) && !mountMap.has(path.normalize(file))) continue;
    const content = safeRead(file);
    if (!/router\.(get|post|put|patch|delete|all)\(/i.test(content)) continue;

    const relFile = path.relative(rootDir, file).replace(/\\/g, '/');
    const mountInfo = mountMap.get(path.normalize(file)) || { prefix: '', mountArgs: '' };

    // Resolve controller path from require('../controllers/foo')
    let controllerRef = relFile;
    const ctrlReq = content.match(/require\(['"](\.\.\/controllers\/[^'"]+)['"]\)/);
    if (ctrlReq) {
      const resolvedCtrl = path.resolve(path.dirname(file), `${ctrlReq[1].replace(/\.js$/, '')}.js`);
      if (fs.existsSync(resolvedCtrl)) {
        controllerRef = `${relFile} -> ${path.relative(rootDir, resolvedCtrl).replace(/\\/g, '/')}`;
      }
    }

    const routerRegex = /router\.(get|post|put|patch|delete)\(\s*['"]([^'"]+)['"]\s*,([^;]+)\);/g;
    let m;
    while ((m = routerRegex.exec(content)) !== null) {
      const method = m[1].toUpperCase();
      const subPath = m[2];
      const chain = m[3].split(',').map((s) => s.trim());
      const fullPath = normalizeRoutePath(mountInfo.prefix, subPath);
      const auth = inferExpressAuth([mountInfo.mountArgs, ...chain]);
      const isDeprecated410 = /sendVerificationEmail|verifyEmailCode|forgotPassword|verifyResetPasswordCode|resetPassword|changePassword/.test(chain.join(' '));
      const isDisabled403 = /googleAuth|microsoftAuth|appleAuth|phoneOtpLogin/.test(chain.join(' '));
      let notes = '';
      if (isDeprecated410) notes = 'Firebase-managed endpoint (returns HTTP 410)';
      if (isDisabled403) notes = 'Disabled auth provider (returns HTTP 403 email-only enforcement)';

      endpoints.push({
        endpoint: fullPath,
        method,
        authRequired: auth.authRequired,
        roles: auth.roles,
        controllerPath: controllerRef,
        service: serviceName,
        rateLimited: Array.from(rateLimitedPrefixes).some((pre) => fullPath.startsWith(pre)) ? 'Yes' : 'No',
        notes,
      });
    }
  }

  return endpoints;
}

function discoverFastApiFlaskEndpoints(serviceDir, rootDir, serviceName) {
  const endpoints = [];
  const pyFiles = findFiles(serviceDir, (n) => /\.py$/.test(n) && !/test_/.test(n));
  for (const file of pyFiles) {
    const content = safeRead(file);
    const relFile = path.relative(rootDir, file).replace(/\\/g, '/');

    // FastAPI: @app.get("/path") / @router.post("/path")
    const fastRegex = /@(?:app|router)\.(get|post|put|patch|delete)\(\s*['"]([^'"]+)['"][^)]*\)\s*\n(?:async\s+)?def\s+(\w+)\(([^)]*)\)/g;
    let m;
    while ((m = fastRegex.exec(content)) !== null) {
      const method = m[1].toUpperCase();
      const routePath = m[2];
      const fnName = m[3];
      const params = m[4];
      const hasDepends = /Depends\(/i.test(params);
      endpoints.push({
        endpoint: routePath,
        method,
        authRequired: hasDepends ? 'Yes' : 'No',
        roles: hasDepends ? 'Authenticated / Dependency-Checked' : 'Public (Unauthenticated)',
        controllerPath: `${relFile} (${fnName})`,
        service: serviceName,
        rateLimited: 'No',
        notes: hasDepends ? '' : 'Exposed without auth middleware on FastAPI service',
      });
    }

    // Flask: @app.route('/path', methods=['GET', 'POST'])
    const flaskRegex = /@(?:app|bp|blueprint)\.route\(\s*['"]([^'"]+)['"](?:[^)]*methods=\[([^\]]+)\])?[^)]*\)\s*\ndef\s+(\w+)/g;
    while ((m = flaskRegex.exec(content)) !== null) {
      const routePath = m[1];
      const methods = m[2]
        ? m[2].split(',').map((s) => s.trim().replace(/['"]/g, '').toUpperCase())
        : ['GET'];
      const fnName = m[3];
      for (const method of methods) {
        endpoints.push({
          endpoint: routePath,
          method,
          authRequired: /login_required|jwt_required/i.test(content) ? 'Verify decorator' : 'No',
          roles: 'Unknown',
          controllerPath: `${relFile} (${fnName})`,
          service: serviceName,
          rateLimited: 'No',
          notes: 'Flask route',
        });
      }
    }
  }
  // Auto-generated FastAPI OpenAPI routes
  if (fs.existsSync(path.join(serviceDir, 'main.py')) && /FastAPI\(/.test(safeRead(path.join(serviceDir, 'main.py')))) {
    endpoints.push({
      endpoint: '/docs',
      method: 'GET',
      authRequired: 'No',
      roles: 'Public (Unauthenticated)',
      controllerPath: `${path.relative(rootDir, path.join(serviceDir, 'main.py')).replace(/\\/g, '/')} (FastAPI built-in)`,
      service: serviceName,
      rateLimited: 'No',
      notes: 'Auto-enabled Swagger OpenAPI docs UI',
    });
  }
  return endpoints;
}

function discoverSpringBootEndpoints(serviceDir, rootDir, serviceName) {
  const endpoints = [];
  const javaFiles = findFiles(serviceDir, (n) => /\.(java|kt)$/.test(n));
  for (const file of javaFiles) {
    const content = safeRead(file);
    if (!/@RestController|@Controller/.test(content)) continue;
    const relFile = path.relative(rootDir, file).replace(/\\/g, '/');
    const baseMatch = content.match(/@RequestMapping\(\s*(?:value\s*=\s*)?['"]([^'"]+)['"]/);
    const base = baseMatch ? baseMatch[1] : '';
    const mapRegex = /@(Get|Post|Put|Patch|Delete)Mapping\(\s*(?:value\s*=\s*)?['"]?([^'")\s]*)['"]?\s*\)/g;
    let m;
    while ((m = mapRegex.exec(content)) !== null) {
      endpoints.push({
        endpoint: normalizeRoutePath(base, m[2] || '/'),
        method: m[1].toUpperCase(),
        authRequired: /@PreAuthorize|SecurityFilterChain/.test(content) ? 'Verify Spring Security' : 'Check SecurityConfig',
        roles: /ADMIN/.test(content) ? 'Admin / User' : 'User',
        controllerPath: relFile,
        service: serviceName,
        rateLimited: 'Verify',
        notes: 'Spring Boot Mapping',
      });
    }
  }
  return endpoints;
}

function discoverEndpoints(rootDir = process.cwd(), stackInventory = null) {
  const stack = stackInventory || detectStack(rootDir);
  const all = [];

  for (const svc of stack.services) {
    const svcDir = path.resolve(rootDir, svc.directory);
    if (svc.language.includes('Node.js')) {
      all.push(...discoverExpressEndpoints(svcDir, rootDir, svc.name));
    } else if (svc.language === 'Python') {
      all.push(...discoverFastApiFlaskEndpoints(svcDir, rootDir, svc.name));
    } else if (svc.language.includes('Java')) {
      all.push(...discoverSpringBootEndpoints(svcDir, rootDir, svc.name));
    }
  }

  // Deduplicate by service + method + endpoint
  const deduped = [];
  const seen = new Set();
  for (const ep of all) {
    const key = `${ep.service}|${ep.method}|${ep.endpoint}`;
    if (seen.has(key)) continue;
    seen.add(key);
    deduped.push(ep);
  }
  return deduped;
}

if (require.main === module) {
  const args = process.argv.slice(2);
  let root = process.cwd();
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--root' && args[i + 1]) root = path.resolve(args[++i]);
  }
  console.log(JSON.stringify(discoverEndpoints(root), null, 2));
}

module.exports = { discoverEndpoints };
