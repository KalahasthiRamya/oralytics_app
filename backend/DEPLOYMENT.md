# Oralytics — Production Deployment & Operations Guide

This guide outlines the production deployment procedure, external service configurations, security constraints, and maintenance workflows for the **Oralytics** full-stack system.

---

## 1. Architecture Overview

* **Frontend**: Flutter Multiplatform (Android APK + Responsive Web SPA).
* **Backend**: Node.js 20 LTS / Express REST API (`backend/server.js`).
* **Database**: MongoDB Atlas (Primary) with strict persistence mode (`REQUIRE_MONGODB=true`) and development fallback (`LocalFileDB`).
* **Authentication**: JWT Bearer tokens (7-day access, 30-day refresh) + Cryptographic Firebase Phone Auth ID token verification.
* **AI Engine**: Google Gemini 1.5 Flash via Generative Language API with evidence-based 16-topic clinical fallback engine.
* **Email Service**: Nodemailer SMTP (TLS port 587) with bounded 5-second socket timeouts.
* **Business Model**: 100% Permanently Free Unlocked (enforced in `UserProvider`).

---

## 2. Production Environment Variables Checklist

Set these environment variables in your cloud hosting provider dashboard (e.g., Render, Railway, AWS, DigitalOcean). **Never commit production credentials to git.**

| Environment Variable | Recommended Value / Format | Purpose |
| :--- | :--- | :--- |
| `NODE_ENV` | `production` | Enables production optimizations, disables verbose stack traces. |
| `PORT` | `3000` (or host assigned `$PORT`) | Port for Express server listener. |
| `HOST` | `0.0.0.0` | Bind address for container environments. |
| `REQUIRE_MONGODB` | `true` | **Critical:** Halts writes (HTTP 503) if MongoDB is offline, preventing data loss on ephemeral storage. |
| `MONGODB_URI` | `mongodb+srv://<user>:<password>@cluster0.mongodb.net/oralytics?retryWrites=true&w=majority` | Primary MongoDB Atlas connection string. |
| `DB_NAME` | `oralytics` | Target MongoDB database name. |
| `ALLOWED_ORIGINS` | `https://oralytics.web.app,https://yourdomain.com` | Restricts CORS to authorized web client domains. |
| `JWT_SECRET` | 64-char hex string (`openssl rand -hex 32`) | Signs access tokens. |
| `JWT_EXPIRE` | `7d` | Access token lifespan. |
| `JWT_REFRESH_SECRET` | 64-char hex string (`openssl rand -hex 32`) | Signs refresh tokens. (Canonical variable; legacy `REFRESH_SECRET` is supported during migration). |
| `JWT_REFRESH_EXPIRE`| `30d` | Refresh token lifespan. |
| `FIREBASE_PROJECT_ID`| `oralytics-977ea` | Validates audience claim on Firebase ID tokens. |
| `ALLOW_MOCK_OTP` | `false` | **Critical:** Disables raw 4-digit mock OTP codes in production. |
| `GEMINI_API_KEY` | Real key from Google AI Studio | Powers live Generative AI dental chat responses. |
| `SMTP_HOST` | `smtp.gmail.com` | Outgoing email server host. |
| `SMTP_PORT` | `587` | Outgoing email server port (STARTTLS). |
| `SMTP_USER` | `your_email@gmail.com` | Email account username. |
| `SMTP_PASS` | 16-character Google App Password | Authenticates email dispatch. |
| `SMTP_FROM` | `Oralytics Support <no-reply@oralytics.app>` | Header sender address. |

---

## 3. External Service Configuration Guides

### A. MongoDB Atlas Configuration
1. Log in to [MongoDB Cloud](https://cloud.mongodb.com/).
2. Under **Security -> Database Access**, create a user with `readWriteAnyDatabase` or scoped `readWrite` privileges on `oralytics`.
3. Under **Security -> Network Access**:
   * If deploying to Render/Railway/Heroku (dynamic IPs): Add `0.0.0.0/0` (Allow access from anywhere).
   * If deploying to a VPS (AWS EC2 / DigitalOcean Droplet): Add your server's static Elastic IP.
4. Go to **Deployments -> Database -> Connect -> Drivers (Node.js)**:
   * Copy the SRV URI: `mongodb+srv://<username>:<password>@<cluster>.mongodb.net/?retryWrites=true&w=majority`.
   * Assign it to `MONGODB_URI`.

### B. Google Gemini AI API Configuration
1. Visit [Google AI Studio](https://aistudio.google.com/app/apikey).
2. Click **Create API Key** and select your Google Cloud project (`oralytics-977ea`).
3. Copy the key and assign it to `GEMINI_API_KEY`.
4. *Verification*: The backend tests verify that when a valid key is provided, `source: 'gemini-1.5-flash'` and `isLiveAi: true` are returned.

### C. Gmail SMTP (App Password) Configuration
1. Open [Google Account Security](https://myaccount.google.com/security).
2. Ensure **2-Step Verification** is turned ON.
3. Search for or navigate to **App passwords** (`https://myaccount.google.com/apppasswords`).
4. Generate an App Password with the app name `Oralytics Backend`.
5. Copy the generated 16-character string (without spaces) into `SMTP_PASS`.

### D. Firebase Phone Authentication
1. Go to the [Firebase Console](https://console.firebase.google.com/) -> Project `oralytics-977ea`.
2. Under **Build -> Authentication -> Sign-in method**:
   * Click **Phone** and toggle **Enable**.
3. Under **Project Settings -> General**:
   * Ensure Android app `com.oralytics.oralytics_app` has the SHA-256 certificate fingerprint added.
   * Obtain SHA-256 via:
     ```powershell
     keytool -list -v -keystore android/app/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
   * For production release builds, generate the SHA-256 from your production upload keystore.

---

## 4. Backend Cloud Deployment Commands

### Option 1: Render / Railway Deployment (Recommended)
1. Push the repository to GitHub.
2. In Render / Railway, create a new **Web Service** connected to your repo.
3. Configure settings:
   * **Root Directory**: `backend`
   * **Build Command**: `npm install --omit=dev`
   * **Start Command**: `node server.js`
4. In **Environment Variables**, paste the production configuration from Section 2.
5. Deploy. The health check endpoint `https://<your-service>.onrender.com/api/health` will return `HTTP 200` once MongoDB Atlas connects.

### Option 2: Docker Container Deployment

#### A. Multi-Container Stack Deployment (`docker-compose.yml`)
Run the complete 3-service production stack (MongoDB 7.0, Python FastAPI AI engine, and Node.js Express backend):

1. **Pre-flight Environment Configuration**:
   Create a `.env` file in the project root (or supply variables via your container management dashboard).
   - **Required Variables**:
     - `MONGO_ROOT_PASSWORD`: Strong password for the MongoDB admin account (required).
     - `JWT_SECRET`: 64-character hex string (`openssl rand -hex 32`) for access tokens.
     - `JWT_REFRESH_SECRET`: 64-character hex string (`openssl rand -hex 32`) for refresh tokens.
   - **Optional Overrides**:
     - `MONGO_ROOT_USER`: Defaults to `oralytics_admin`.
     - `MONGO_DATABASE`: Defaults to `oralytics_db`.
     - `MONGODB_URI`: If using external MongoDB Atlas, supply your `mongodb+srv://...` SRV URI. If omitted, Compose automatically connects to the internal `mongodb` container.
     - `AI_SERVICE_URL`: Defaults to `http://ai_service:8000` (Compose service DNS).
     - `GEMINI_API_KEY`, `SMTP_*`, `ALLOWED_ORIGINS`, `FIREBASE_PROJECT_ID`: Forwarded to container when set.

2. **Networking & Security Considerations**:
   - **Compose Service DNS vs. Host Loopback**:
     Containers on the `oralytics_network` bridge communicate using service names:
     - Backend to AI Engine: `http://ai_service:8000` (do NOT use `127.0.0.1:8000`, as `127.0.0.1` refers to the container itself).
     - Backend to MongoDB: `mongodb:27017`.
   - **URI Character Encoding**:
     If `MONGO_ROOT_PASSWORD` contains URI-reserved characters (`@`, `:`, `/`, `?`, `#`, `&`, `%`), they must be percent-encoded in any explicit `MONGODB_URI` connection strings.
   - **Local Port Shielding**:
     MongoDB port 27017 is bound to `127.0.0.1:27017:27017` on the host to shield the database from external internet exposure while allowing local host inspection.
   - **Lightweight Health Checks**:
     - `ai_service` health check uses Python's standard-library `urllib.request` (no external `curl` package needed in `python:3.11-slim`).
     - `backend` health check uses Alpine's built-in `wget` hitting the unauthenticated `/api/health` endpoint.

3. **Launch the Stack**:
   ```bash
   # From repository root:
   docker compose up -d
   ```
   *Note: Docker runtime validation was not executed on this development host as Docker is not installed locally.*

#### B. Standalone Backend Container Deployment (`docker run`)
If deploying only the backend container connected to an external MongoDB Atlas cluster:
```bash
cd backend
docker build -t oralytics-backend:latest .
docker run -d \
  --name oralytics-api \
  -p 3000:3000 \
  --env-file .env \
  --restart unless-stopped \
  oralytics-backend:latest
```

---

## 5. Client Build & Launch Commands

### A. Flutter Web Production Build
Compile with the production API URL injected at build time:
```powershell
cd c:\Users\ramya\AndroidStudioProjects\oralytics_app
& "C:\src\flutter_setup\flutter\bin\flutter.bat" build web --release --dart-define=API_BASE_URL=https://<your-backend-api-domain>/api
```
*Output artifact*: `build/web/`
*Deploy*: Host on Firebase Hosting, Cloudflare Pages, Netlify, or AWS S3/CloudFront.

### B. Flutter Android Production Release APK
Compile the optimized Android release package:
```powershell
cd c:\Users\ramya\AndroidStudioProjects\oralytics_app
& "C:\src\flutter_setup\flutter\bin\flutter.bat" build apk --release
```
*Output artifact*: `build/app/outputs/flutter-apk/app-release.apk` (54.7 MB)

---

## 6. Pre-Flight Production Verification Checklist

- [ ] `GET /api/health` returns `HTTP 200` with `storageEngine: "MongoDB Atlas / Mongoose ODM"`.
- [ ] `REQUIRE_MONGODB=true` is enabled in production environment.
- [ ] `ALLOW_MOCK_OTP=false` is enforced; mock OTPs are rejected with `HTTP 403`.
- [ ] Real `GEMINI_API_KEY` is configured; AI chat returns `isLiveAi: true`.
- [ ] 16-character Google App Password is configured in `SMTP_PASS`.
- [ ] `ALLOWED_ORIGINS` matches the production web domain.
- [ ] Mobile/Web builds target HTTPS endpoint (`https://.../api`).
- [ ] Permanent free model is intact (no subscription paywalls).
