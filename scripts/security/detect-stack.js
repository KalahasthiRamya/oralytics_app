#!/usr/bin/env node
/**
 * Framework-agnostic Backend Technology Stack Detector
 * Auto-detects Node.js (Express/NestJS/Fastify/Koa), Python (FastAPI/Django/Flask),
 * Java (Spring Boot), Go, PHP (Laravel), ASP.NET Core, and Ruby on Rails services.
 */
const fs = require('fs');
const path = require('path');

const SKIP_DIRS = new Set([
  'node_modules', '.git', '.dart_tool', 'build', 'dist', '.next',
  '__pycache__', '.venv', 'venv', 'target', 'bin', 'obj', 'vendor',
  '.idea', '.vscode', 'coverage', 'Vulnerability Test Results',
]);

function safeRead(filePath) {
  try {
    return fs.readFileSync(filePath, 'utf8');
  } catch (_) {
    return '';
  }
}

function collectServiceDirs(rootDir) {
  const candidates = [rootDir];
  try {
    const entries = fs.readdirSync(rootDir, { withFileTypes: true });
    for (const ent of entries) {
      if (!ent.isDirectory() || SKIP_DIRS.has(ent.name) || ent.name.startsWith('.')) continue;
      const full = path.join(rootDir, ent.name);
      candidates.push(full);
      try {
        const sub = fs.readdirSync(full, { withFileTypes: true });
        for (const s of sub) {
          if (s.isDirectory() && !SKIP_DIRS.has(s.name) && !s.name.startsWith('.')) {
            candidates.push(path.join(full, s.name));
          }
        }
      } catch (_) {}
    }
  } catch (_) {}
  return Array.from(new Set(candidates));
}

function findFiles(dir, predicate, maxDepth = 4, depth = 0) {
  const out = [];
  if (depth > maxDepth) return out;
  let entries = [];
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch (_) {
    return out;
  }
  for (const ent of entries) {
    if (SKIP_DIRS.has(ent.name)) continue;
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) {
      out.push(...findFiles(full, predicate, maxDepth, depth + 1));
    } else if (predicate(ent.name, full)) {
      out.push(full);
    }
  }
  return out;
}

function analyzeNodeService(dir, rootDir) {
  const pkgPath = path.join(dir, 'package.json');
  if (!fs.existsSync(pkgPath)) return null;
  let pkg;
  try {
    pkg = JSON.parse(safeRead(pkgPath));
  } catch (_) {
    return null;
  }
  const deps = { ...(pkg.dependencies || {}), ...(pkg.devDependencies || {}) };
  const frameworks = [];
  if (deps.express) frameworks.push(`Express (${deps.express})`);
  if (deps['@nestjs/core']) frameworks.push(`NestJS (${deps['@nestjs/core']})`);
  if (deps.fastify) frameworks.push(`Fastify (${deps.fastify})`);
  if (deps.koa) frameworks.push(`Koa (${deps.koa})`);
  if (deps['@hapi/hapi']) frameworks.push(`Hapi (${deps['@hapi/hapi']})`);
  if (frameworks.length === 0 && !deps.mongoose && !deps.sequelize && !deps.prisma) {
    // Skip pure frontend/E2E packages (e.g., selenium-tests, appium-tests)
    return null;
  }

  const relDir = path.relative(rootDir, dir) || '.';
  const auth = [];
  if (deps.jsonwebtoken) auth.push(`JWT (jsonwebtoken ${deps.jsonwebtoken})`);
  if (deps['firebase-admin']) auth.push(`Firebase Admin SDK (${deps['firebase-admin']})`);
  if (deps.passport) auth.push(`Passport (${deps.passport})`);
  if (deps['express-session']) auth.push(`Express Session (${deps['express-session']})`);
  if (deps.bcryptjs || deps.bcrypt) auth.push('bcrypt password hashing');

  const dbs = [];
  const orms = [];
  if (deps.mongoose) {
    dbs.push('MongoDB');
    orms.push(`Mongoose (${deps.mongoose})`);
  }
  if (deps.prisma || deps['@prisma/client']) orms.push('Prisma');
  if (deps.typeorm) orms.push('TypeORM');
  if (deps.sequelize) orms.push('Sequelize');
  if (deps.pg) dbs.push('PostgreSQL');
  if (deps.mysql2 || deps.mysql) dbs.push('MySQL');
  if (deps.redis || deps.ioredis) dbs.push('Redis');
  if (fs.existsSync(path.join(dir, 'data', 'dbStore.js'))) {
    dbs.push('Local JSON File Store (dbStore.json fallback)');
  }

  const middlewares = [];
  if (deps.helmet) middlewares.push(`helmet (${deps.helmet})`);
  if (deps.cors) middlewares.push(`cors (${deps.cors})`);
  if (deps['express-rate-limit']) middlewares.push(`express-rate-limit (${deps['express-rate-limit']})`);
  if (deps['express-validator']) middlewares.push(`express-validator (${deps['express-validator']})`);
  if (deps.joi || deps.zod) middlewares.push(deps.joi ? 'joi' : 'zod');

  const docs = [];
  if (deps['swagger-ui-express'] || deps['@nestjs/swagger']) docs.push('Swagger/OpenAPI UI');

  const uploads = [];
  if (deps.multer) uploads.push(`multer (${deps.multer} - imported, verify route usage)`);
  if (deps.formidable) uploads.push('formidable');

  const integrations = [];
  if (deps.nodemailer) integrations.push(`SMTP/Nodemailer (${deps.nodemailer})`);
  if (deps['firebase-admin']) integrations.push('Firebase Authentication / Firestore');
  const sourceText = findFiles(dir, (n) => /\.(js|ts)$/.test(n))
    .slice(0, 60)
    .map((f) => safeRead(f))
    .join('\n');
  if (/generativelanguage\.googleapis\.com|GEMINI_API_KEY/.test(sourceText)) {
    integrations.push('Google Gemini Generative AI API');
  }
  if (/AI_SERVICE_URL/.test(sourceText)) {
    integrations.push('Python FastAPI AI Microservice');
  }
  if (deps.pdfkit) integrations.push(`PDFKit (${deps.pdfkit})`);

  return {
    name: pkg.name || relDir,
    directory: relDir,
    language: fs.existsSync(path.join(dir, 'tsconfig.json')) ? 'TypeScript / Node.js' : 'JavaScript (Node.js)',
    frameworks,
    architecture: 'REST API',
    authMechanisms: auth,
    authorizationModel: /admin/.test(sourceText) ? 'RBAC (role: user/admin) + Email Verification Guard' : 'Role/Claim-based',
    databases: dbs,
    orms,
    apiDocumentation: docs,
    middlewares,
    fileUploads: uploads,
    sessionHandling: deps['express-session'] ? 'Server-side Session' : 'Stateless Bearer JWT + Refresh Token',
    thirdPartyIntegrations: integrations,
    lockfilePresent: fs.existsSync(path.join(dir, 'package-lock.json')) || fs.existsSync(path.join(dir, 'yarn.lock')) || fs.existsSync(path.join(dir, 'pnpm-lock.yaml')),
    dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
    dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
  };
}

function analyzePythonService(dir, rootDir) {
  const reqPath = path.join(dir, 'requirements.txt');
  const pyprojPath = path.join(dir, 'pyproject.toml');
  const pipfilePath = path.join(dir, 'Pipfile');
  if (!fs.existsSync(reqPath) && !fs.existsSync(pyprojPath) && !fs.existsSync(pipfilePath)) return null;

  const manifest = `${safeRead(reqPath)}\n${safeRead(pyprojPath)}\n${safeRead(pipfilePath)}`.toLowerCase();
  const frameworks = [];
  if (manifest.includes('fastapi')) frameworks.push('FastAPI');
  if (manifest.includes('django')) frameworks.push('Django');
  if (manifest.includes('flask')) frameworks.push('Flask');
  if (manifest.includes('starlette') && !manifest.includes('fastapi')) frameworks.push('Starlette');
  if (frameworks.length === 0) return null;

  const relDir = path.relative(rootDir, dir) || '.';
  const pySources = findFiles(dir, (n) => /\.py$/.test(n))
    .slice(0, 60)
    .map((f) => safeRead(f))
    .join('\n');

  const orms = [];
  if (manifest.includes('sqlalchemy')) orms.push('SQLAlchemy');
  if (manifest.includes('django')) orms.push('Django ORM');
  if (manifest.includes('pymongo') || manifest.includes('motor')) orms.push('PyMongo/Motor');

  const docs = [];
  if (manifest.includes('fastapi')) docs.push('Auto-generated OpenAPI (/docs, /redoc, /openapi.json)');

  const integrations = [];
  if (manifest.includes('scikit-learn') || manifest.includes('xgboost') || manifest.includes('lightgbm')) {
    integrations.push('Scikit-learn / XGBoost / LightGBM ML Models (.joblib)');
  }

  return {
    name: path.basename(dir),
    directory: relDir,
    language: 'Python',
    frameworks,
    architecture: 'REST Microservice (ASGI/WSGI)',
    authMechanisms: /depends\(.*auth|oauth2|jwt/i.test(pySources) ? ['Token/Dependency Auth'] : ['None detected (Public/Internal Trust)'],
    authorizationModel: /depends\(.*role|permission/i.test(pySources) ? 'Dependency RBAC' : 'None detected',
    databases: manifest.includes('sqlite') ? ['SQLite'] : [],
    orms,
    apiDocumentation: docs,
    middlewares: /CORSMiddleware|TrustedHostMiddleware/.test(pySources) ? ['Starlette/FastAPI Middleware'] : ['Default FastAPI/Pydantic Middleware'],
    fileUploads: /UploadFile/.test(pySources) ? ['FastAPI UploadFile'] : [],
    sessionHandling: 'Stateless',
    thirdPartyIntegrations: integrations,
    lockfilePresent: fs.existsSync(path.join(dir, 'poetry.lock')) || fs.existsSync(path.join(dir, 'Pipfile.lock')) || fs.existsSync(path.join(dir, 'requirements.lock')),
    dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
    dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
  };
}

function analyzeOtherStacks(dir, rootDir) {
  const relDir = path.relative(rootDir, dir) || '.';
  const services = [];

  // Java Spring Boot
  const pom = path.join(dir, 'pom.xml');
  const gradle = path.join(dir, 'build.gradle');
  const gradleKts = path.join(dir, 'build.gradle.kts');
  const javaManifest = safeRead(pom) || safeRead(gradle) || safeRead(gradleKts);
  if (javaManifest && /spring-boot-starter-web|org\.springframework\.boot/i.test(javaManifest)) {
    services.push({
      name: path.basename(dir),
      directory: relDir,
      language: 'Java / Kotlin',
      frameworks: ['Spring Boot'],
      architecture: 'REST API',
      authMechanisms: /spring-boot-starter-security/i.test(javaManifest) ? ['Spring Security'] : ['Unverified'],
      authorizationModel: 'Spring Security / Method Annotations',
      databases: [],
      orms: /spring-boot-starter-data-jpa|hibernate/i.test(javaManifest) ? ['Spring Data JPA / Hibernate'] : [],
      apiDocumentation: /springdoc|springfox/i.test(javaManifest) ? ['OpenAPI/Swagger'] : [],
      middlewares: ['Spring Filter Chain'],
      fileUploads: [],
      sessionHandling: 'Spring Session / JWT',
      thirdPartyIntegrations: [],
      lockfilePresent: true,
      dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
      dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
    });
  }

  // Go
  const goMod = path.join(dir, 'go.mod');
  if (fs.existsSync(goMod)) {
    const content = safeRead(goMod);
    const fw = [];
    if (content.includes('gin-gonic/gin')) fw.push('Gin');
    if (content.includes('labstack/echo')) fw.push('Echo');
    if (content.includes('gofiber/fiber')) fw.push('Fiber');
    if (fw.length === 0) fw.push('Go net/http');
    services.push({
      name: path.basename(dir),
      directory: relDir,
      language: 'Go',
      frameworks: fw,
      architecture: 'REST API',
      authMechanisms: [content.includes('golang-jwt') ? 'JWT' : 'Custom'],
      authorizationModel: 'Middleware-based',
      databases: [],
      orms: content.includes('gorm.io') ? ['GORM'] : [],
      apiDocumentation: content.includes('swaggo') ? ['Swaggo OpenAPI'] : [],
      middlewares: [],
      fileUploads: [],
      sessionHandling: 'Stateless / Custom',
      thirdPartyIntegrations: [],
      lockfilePresent: fs.existsSync(path.join(dir, 'go.sum')),
      dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
      dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
    });
  }

  // PHP Laravel
  const composer = path.join(dir, 'composer.json');
  if (fs.existsSync(composer) && safeRead(composer).includes('laravel/framework')) {
    services.push({
      name: path.basename(dir),
      directory: relDir,
      language: 'PHP',
      frameworks: ['Laravel'],
      architecture: 'REST API / MVC',
      authMechanisms: ['Laravel Sanctum/Passport'],
      authorizationModel: 'Gates / Policies',
      databases: [],
      orms: ['Eloquent ORM'],
      apiDocumentation: [],
      middlewares: ['Laravel HTTP Middleware'],
      fileUploads: [],
      sessionHandling: 'Cookie / Token',
      thirdPartyIntegrations: [],
      lockfilePresent: fs.existsSync(path.join(dir, 'composer.lock')),
      dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
      dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
    });
  }

  // Ruby on Rails
  const gemfile = path.join(dir, 'Gemfile');
  if (fs.existsSync(gemfile) && /\brails\b/.test(safeRead(gemfile))) {
    services.push({
      name: path.basename(dir),
      directory: relDir,
      language: 'Ruby',
      frameworks: ['Ruby on Rails'],
      architecture: 'REST API / MVC',
      authMechanisms: [safeRead(gemfile).includes('devise') ? 'Devise' : 'Custom'],
      authorizationModel: 'Controller Before-Action / Policies',
      databases: [],
      orms: ['ActiveRecord'],
      apiDocumentation: [],
      middlewares: ['Rack Middleware'],
      fileUploads: ['ActiveStorage'],
      sessionHandling: 'Cookie / Token',
      thirdPartyIntegrations: [],
      lockfilePresent: fs.existsSync(path.join(dir, 'Gemfile.lock')),
      dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
      dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
    });
  }

  // ASP.NET Core
  const csprojs = findFiles(dir, (n) => /\.csproj$/.test(n), 1);
  if (csprojs.length > 0 && /Microsoft\.AspNetCore|WebApplication/i.test(safeRead(csprojs[0]))) {
    services.push({
      name: path.basename(dir),
      directory: relDir,
      language: 'C# (.NET)',
      frameworks: ['ASP.NET Core'],
      architecture: 'REST API',
      authMechanisms: ['ASP.NET Identity / JWT Bearer'],
      authorizationModel: '[Authorize] / Policy RBAC',
      databases: [],
      orms: ['Entity Framework Core'],
      apiDocumentation: ['Swashbuckle / OpenAPI'],
      middlewares: ['ASP.NET Middleware Pipeline'],
      fileUploads: ['IFormFile'],
      sessionHandling: 'Stateless / Cookie',
      thirdPartyIntegrations: [],
      lockfilePresent: true,
      dockerfilePresent: fs.existsSync(path.join(dir, 'Dockerfile')),
      dockerignorePresent: fs.existsSync(path.join(dir, '.dockerignore')),
    });
  }

  return services;
}

function detectStack(rootDir = process.cwd()) {
  const dirs = collectServiceDirs(rootDir);
  const services = [];
  const seenDirs = new Set();

  for (const dir of dirs) {
    const rel = path.relative(rootDir, dir) || '.';
    if (seenDirs.has(rel)) continue;

    const nodeSvc = analyzeNodeService(dir, rootDir);
    if (nodeSvc) {
      services.push(nodeSvc);
      seenDirs.add(rel);
      continue;
    }
    const pySvc = analyzePythonService(dir, rootDir);
    if (pySvc) {
      services.push(pySvc);
      seenDirs.add(rel);
      continue;
    }
    const otherSvcs = analyzeOtherStacks(dir, rootDir);
    for (const o of otherSvcs) {
      services.push(o);
      seenDirs.add(rel);
    }
  }

  return {
    rootDir: path.resolve(rootDir),
    detectedAt: new Date().toISOString(),
    serviceCount: services.length,
    ecosystems: Array.from(new Set(services.map((s) => s.language))),
    services,
  };
}

if (require.main === module) {
  const args = process.argv.slice(2);
  let root = process.cwd();
  let outFile = null;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--root' && args[i + 1]) root = path.resolve(args[++i]);
    if (args[i] === '--out' && args[i + 1]) outFile = path.resolve(args[++i]);
  }
  const result = detectStack(root);
  const json = JSON.stringify(result, null, 2);
  if (outFile) {
    fs.mkdirSync(path.dirname(outFile), { recursive: true });
    fs.writeFileSync(outFile, json, 'utf8');
  }
  console.log(json);
}

module.exports = { detectStack, findFiles, safeRead, SKIP_DIRS };
