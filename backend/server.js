require('dotenv').config();
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const mongoose = require('mongoose');
const connectDB = require('./config/db');
const { isDbConnected } = require('./config/db');
const setupSwagger = require('./config/swagger');
const dbStore = require('./data/dbStore');
const { validateJwtConfiguration } = require('./utils/generateToken');

// Validate critical security configuration on startup before accepting requests
validateJwtConfiguration();

// Import Mongoose Models
const User = require('./models/User');
const HealthAssessment = require('./models/HealthAssessment');
const SmokingHabit = require('./models/SmokingHabit');
const AlcoholHabit = require('./models/AlcoholHabit');
const WaterTracking = require('./models/WaterTracking');
const BrushingTracking = require('./models/BrushingTracking');
const AIChatHistory = require('./models/AIChatHistory');

// Import Routes
const authRoutes = require('./routes/authRoutes');
const userRoutes = require('./routes/userRoutes');
const assessmentRoutes = require('./routes/assessmentRoutes');
const trackingRoutes = require('./routes/trackingRoutes');
const recoveryRoutes = require('./routes/recoveryRoutes');
const aiRoutes = require('./routes/aiRoutes');
const reportRoutes = require('./routes/reportRoutes');
const notificationRoutes = require('./routes/notificationRoutes');
const adminRoutes = require('./routes/adminRoutes');
const { protect, admin } = require('./middlewares/authMiddleware');

const app = express();
const PORT = process.env.PORT || 3000;

// Trust proxy for production container deployments behind reverse proxies (Render, AWS, Cloudflare)
app.set('trust proxy', 1);

// Configurable CORS for Web & Mobile clients
const configuredOrigins = (process.env.ALLOWED_ORIGINS || process.env.CORS_ORIGIN || '')
  .split(',')
  .map(o => o.trim())
  .filter(Boolean);

const defaultDevOrigins = ['http://localhost:3000', 'http://localhost:8080', 'http://127.0.0.1:3000', 'http://127.0.0.1:8080'];
const allowedOrigins = configuredOrigins.length > 0 ? configuredOrigins : defaultDevOrigins;

app.use(helmet({ contentSecurityPolicy: false }));
app.use(cors({
  origin: (origin, callback) => {
    if (!origin || allowedOrigins.includes('*')) {
      return callback(null, true);
    }
    if (process.env.NODE_ENV !== 'production' || allowedOrigins.includes(origin)) {
      return callback(null, true);
    }
    return callback(new Error(`CORS origin not allowed: ${origin}`));
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'Accept', 'X-Requested-With'],
}));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Global storage transparency and strict production guard middleware
app.use((req, res, next) => {
  const connected = isDbConnected();
  res.setHeader('X-Storage-Engine', connected ? 'MongoDB-Atlas' : 'LocalFile-Fallback-Degraded');
  res.setHeader('X-Database-Connected', connected ? 'true' : 'false');
  res.setHeader('X-Oralytics-Environment', process.env.NODE_ENV || 'development');

  // Guard against silent data loss in strict production mode
  if (
    process.env.NODE_ENV === 'production' &&
    process.env.REQUIRE_MONGODB === 'true' &&
    !connected &&
    ['POST', 'PUT', 'DELETE', 'PATCH'].includes(req.method) &&
    !req.path.includes('/health')
  ) {
    return res.status(503).json({
      success: false,
      error: 'Production Database Unavailable',
      message: 'MongoDB Atlas is currently unreachable. Writes are halted under REQUIRE_MONGODB=true to prevent data loss on ephemeral storage.',
      storageEngine: 'DISCONNECTED',
      timestamp: new Date().toISOString(),
    });
  }
  next();
});

// Connect Database
connectDB();

// Rate Limiters for Sensitive Endpoints
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 50,
  message: { success: false, message: 'Too many authentication attempts. Please try again after 15 minutes.' }
});

const aiLimiter = rateLimit({
  windowMs: 1 * 60 * 1000,
  max: 30,
  message: { success: false, message: 'Rate limit exceeded for AI Assistant. Please slow down.' }
});

// API Health Check Endpoints (Both /health and /api/health)
const { getDbStatus } = require('./config/db');
const getHealthStatus = (req, res) => {
  const dbInfo = getDbStatus ? getDbStatus() : { connected: isDbConnected() };
  const dbConnected = dbInfo.connected;
  res.status(dbConnected ? 200 : 503).json({
    status: dbConnected ? 'UP' : 'DEGRADED',
    server: 'OK',
    database: {
      status: dbConnected ? 'CONNECTED' : 'DISCONNECTED',
      clusterHost: dbInfo.host || null,
      name: mongoose.connection.name || dbInfo.dbName || 'oralytics',
      isStaging: Boolean(dbInfo.isStaging),
      storageEngine: dbConnected ? 'MongoDB Atlas / Mongoose ODM' : 'Local File Engine (Offline Degraded Mode)',
      isProductionCluster: Boolean(dbInfo.isProductionCluster),
      degradedMode: !dbConnected,
    },
    smtp: {
      configured: Boolean(process.env.SMTP_USER && process.env.SMTP_PASS),
      host: process.env.SMTP_HOST || 'smtp.gmail.com',
      port: parseInt(process.env.SMTP_PORT || '587', 10),
    },
    ai: {
      provider: 'Google Gemini',
      model: 'gemini-1.5-flash',
      configured: Boolean(process.env.GEMINI_API_KEY && !process.env.GEMINI_API_KEY.includes('Placeholder') && !process.env.GEMINI_API_KEY.includes('Key2026')),
      fallbackEngine: 'Clinical 16-Topic Preventative Knowledge Engine',
    },
    auth: {
      firebaseProjectId: process.env.FIREBASE_PROJECT_ID || 'oralytics-977ea',
      mockOtpAllowed: false,
    },
    environment: process.env.NODE_ENV || 'development',
    timestamp: new Date().toISOString(),
  });
};

app.get('/health', getHealthStatus);
app.get('/api/health', getHealthStatus);
app.get('/live', (req, res) => res.status(200).json({ status: 'UP', timestamp: new Date().toISOString() }));

// Development Database Debug & Record Count Inspection Endpoint (Protected Admin Only)
app.get('/api/debug/database', protect, admin, async (req, res) => {
  let mongoCounts = {
    users: 0,
    healthAssessments: 0,
    smokingHabits: 0,
    alcoholHabits: 0,
    waterTrackings: 0,
    brushingTrackings: 0,
    aiChatHistories: 0,
  };

  if (isDbConnected()) {
    try {
      mongoCounts.users = await User.countDocuments();
      mongoCounts.healthAssessments = await HealthAssessment.countDocuments();
      mongoCounts.smokingHabits = await SmokingHabit.countDocuments();
      mongoCounts.alcoholHabits = await AlcoholHabit.countDocuments();
      mongoCounts.waterTrackings = await WaterTracking.countDocuments();
      mongoCounts.brushingTrackings = await BrushingTracking.countDocuments();
      mongoCounts.aiChatHistories = await AIChatHistory.countDocuments();
    } catch (e) {
      console.warn("Error fetching mongo counts:", e.message);
    }
  }

  const users = dbStore.getUsers();
  const habitLogs = dbStore.data.habitLogs || [];

  res.json({
    connected: isDbConnected(),
    databaseHost: mongoose.connection.host || '127.0.0.1',
    databaseName: mongoose.connection.name || 'oralytics',
    sourceOfTruth: 'MongoDB Atlas / Mongoose ODM',
    mongoRecordCounts: mongoCounts,
    localStoreRecordCounts: {
      users: users.length,
      healthAssessments: (dbStore.data.assessments || []).length,
      smokingRecords: habitLogs.filter(h => h.type === 'smoke').length,
      alcoholRecords: habitLogs.filter(h => h.type === 'alcohol').length,
      waterRecords: habitLogs.filter(h => h.type === 'water').length,
      brushingRecords: habitLogs.filter(h => h.type === 'brushing').length,
      aiChatRecords: (dbStore.data.aiChats || []).length,
    },
  });
});

// Setup Swagger Documentation at /api-docs
setupSwagger(app);

// Mount Modular API Endpoints
app.use('/api/auth', authLimiter, authRoutes);
app.use('/api/user', userRoutes);
app.use('/api/assessment', assessmentRoutes);
app.use('/api/tracking', trackingRoutes);
app.use('/api/recovery', recoveryRoutes);
app.use('/api/ai', aiLimiter, aiRoutes);
app.use('/api/reports', reportRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api/admin', adminRoutes);

// Global 404 Route Handler
app.use((req, res) => {
  res.status(404).json({ success: false, message: 'API Route Not Found' });
});

// Global Production Error Middleware
app.use((err, req, res, next) => {
  console.error('Unhandled Server Error:', err);
  const response = { success: false, message: 'Internal Server Error' };
  if (process.env.NODE_ENV !== 'production') {
    response.error = err.message;
  }
  res.status(500).json(response);
});

const server = app.listen(PORT, '0.0.0.0', () => {
  console.log(`Oralytics Production REST API running on http://0.0.0.0:${PORT}`);
});

// Graceful Shutdown for Cloud Container Orchestration (Render, Railway, Docker, K8s)
const gracefulShutdown = async (signal) => {
  console.log(`[SHUTDOWN] Received ${signal}. Initiating graceful shutdown...`);
  server.close(async () => {
    console.log('[SHUTDOWN] HTTP server closed to new connections.');
    try {
      if (mongoose.connection.readyState !== 0) {
        await mongoose.connection.close(false);
        console.log('[SHUTDOWN] MongoDB connection pool closed cleanly.');
      }
    } catch (err) {
      console.error('[SHUTDOWN] Error closing database connection:', err.message);
    }
    console.log('[SHUTDOWN] Process exiting cleanly.');
    process.exit(0);
  });

  // Force shutdown after 10s timeout if connections remain open
  setTimeout(() => {
    console.error('[SHUTDOWN] Forced exit due to 10s timeout.');
    process.exit(1);
  }, 10000).unref();
};

process.on('SIGTERM', () => gracefulShutdown('SIGTERM'));
process.on('SIGINT', () => gracefulShutdown('SIGINT'));

