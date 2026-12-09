const mongoose = require('mongoose');

// Disable buffering so Mongoose operations fail fast instead of hanging when DB is offline
mongoose.set('bufferCommands', false);

let isConnected = false;
let retryTimer = null;
let lastConnectionError = null;

// Permitted runtime application environments
const VALID_ENVIRONMENTS = ['production', 'staging', 'development', 'test'];

/**
 * Resolve and validate the active application environment
 */
const getActiveEnvironment = () => {
  const env = (process.env.APP_ENV || process.env.NODE_ENV || 'development').trim().toLowerCase();
  if (!VALID_ENVIRONMENTS.includes(env)) {
    throw new Error(`[FATAL CONFIGURATION ERROR] Unknown environment "${env}". Permitted environments: ${VALID_ENVIRONMENTS.join(', ')}`);
  }
  return env;
};

// Attach persistent connection lifecycle listeners
mongoose.connection.on('connected', () => {
  isConnected = true;
  lastConnectionError = null;
  console.log(`[DB] MongoDB Atlas connection established. Host: ${mongoose.connection.host}, DB: ${mongoose.connection.name}`);
});

mongoose.connection.on('disconnected', () => {
  isConnected = false;
  console.warn('[DB] MongoDB disconnected. State changed to OFFLINE.');
  scheduleReconnect();
});

mongoose.connection.on('error', (err) => {
  isConnected = false;
  lastConnectionError = err.message;
  console.error(`[DB] MongoDB connection error: ${err.message}`);
});

function scheduleReconnect() {
  if (retryTimer) return;
  const intervalMs = process.env.DB_RECONNECT_INTERVAL_MS 
    ? parseInt(process.env.DB_RECONNECT_INTERVAL_MS, 10) 
    : 30000;

  retryTimer = setTimeout(async () => {
    retryTimer = null;
    if (!isConnected) {
      console.log('[DB] Attempting scheduled reconnection to MongoDB Atlas...');
      await connectDB();
    }
  }, intervalMs);
  if (retryTimer.unref) retryTimer.unref(); // Do not block process exit
}

const connectDB = async () => {
  const currentEnv = getActiveEnvironment();
  const isStaging = currentEnv === 'staging';
  const isProduction = currentEnv === 'production';
  const isStrictPersistence = (isProduction || isStaging) && process.env.REQUIRE_MONGODB === 'true';

  console.log(`[DB] Initiating MongoDB connection for environment: [${currentEnv.toUpperCase()}]...`);

  // Target Database Resolution & Guarding
  let targetDb = process.env.DB_NAME;

  if (isStaging) {
    if (!targetDb || targetDb !== 'oralytics_staging') {
      const err = new Error(`[CRITICAL SECURITY GUARD] Staging environment requires DB_NAME="oralytics_staging". Found: "${targetDb}". Startup halted.`);
      console.error(err.message);
      throw err;
    }
  } else if (!targetDb) {
    targetDb = 'oralytics';
  }

  // Resolve Connection URI
  let mongoURI = process.env.MONGODB_URI || process.env.MONGO_URI;

  if (isStaging) {
    if (!mongoURI) {
      const err = new Error('[CRITICAL CONFIGURATION ERROR] Staging MONGODB_URI is required in backend/.env.staging. Startup halted.');
      console.error(err.message);
      throw err;
    }
    if (mongoURI.includes('<') || mongoURI.includes('ENTER_STAGING_PASSWORD')) {
      const err = new Error('[CRITICAL CONFIGURATION ERROR] Staging MONGODB_URI contains unconfigured placeholder values. Please configure your Atlas staging password in backend/.env.staging.');
      console.error(err.message);
      throw err;
    }
  } else if (!mongoURI) {
    mongoURI = 'mongodb://127.0.0.1:27017/oralytics';
  }

  try {
    const conn = await mongoose.connect(mongoURI, {
      dbName: targetDb,
      serverSelectionTimeoutMS: 8000,
      connectTimeoutMS: 8000,
    });

    const connectedDbName = conn.connection.name;

    // Strict Anti-Contamination Verification
    if (isStaging) {
      if (connectedDbName === 'oralytics') {
        await mongoose.connection.close(false);
        const err = new Error('[CRITICAL SECURITY VIOLATION] Staging environment connected to PRODUCTION database "oralytics"! Connection terminated to prevent data contamination.');
        console.error(err.message);
        throw err;
      }
      if (connectedDbName !== 'oralytics_staging') {
        await mongoose.connection.close(false);
        const err = new Error(`[CRITICAL SECURITY VIOLATION] Staging expected database "oralytics_staging" but connected to "${connectedDbName}". Connection terminated.`);
        console.error(err.message);
        throw err;
      }
    }

    if (isProduction && connectedDbName === 'oralytics_staging') {
      await mongoose.connection.close(false);
      const err = new Error('[CRITICAL CONFIGURATION ERROR] Production environment connected to STAGING database "oralytics_staging"! Connection terminated.');
      console.error(err.message);
      throw err;
    }

    isConnected = true;
    lastConnectionError = null;
    console.log(`[DB] Connected successfully to MongoDB. Cluster Host: ${conn.connection.host}, DB: ${connectedDbName} [Verified ${currentEnv.toUpperCase()}]`);
    return true;
  } catch (err) {
    isConnected = false;
    lastConnectionError = err.message;

    if (err.message && err.message.includes('[CRITICAL')) {
      // Re-throw critical security / isolation configuration violations so process exits immediately
      throw err;
    }

    if (isStrictPersistence) {
      console.error(`[CRITICAL] MongoDB Atlas connection FAILED in [${currentEnv.toUpperCase()}] mode: ${err.message}`);
      console.error('[CRITICAL] Local-file fallback is disabled under REQUIRE_MONGODB=true to prevent data loss or environment bleeding.');
    } else {
      console.warn(`[WARNING] MongoDB Atlas connection failed: ${err.message}`);
      console.warn('[WARNING] Running with Local File Database Engine (Offline Degraded Mode). Writes will NOT persist to MongoDB Atlas.');
    }

    scheduleReconnect();
    return false;
  }
};

const isDbConnected = () => {
  return isConnected && mongoose.connection.readyState === 1;
};

const getDbStatus = () => {
  const connected = isDbConnected();
  const currentEnv = (process.env.APP_ENV || process.env.NODE_ENV || 'development').trim().toLowerCase();
  return {
    connected,
    readyState: mongoose.connection.readyState,
    host: connected ? mongoose.connection.host : null,
    dbName: connected ? mongoose.connection.name : (process.env.DB_NAME || (currentEnv === 'staging' ? 'oralytics_staging' : 'oralytics')),
    environment: currentEnv,
    isStaging: currentEnv === 'staging' || (connected && mongoose.connection.name === 'oralytics_staging'),
    storageEngine: connected ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
    isProductionCluster: connected && currentEnv !== 'staging' && mongoose.connection.name !== 'oralytics_staging',
    degradedMode: !connected,
    lastError: lastConnectionError,
  };
};

const pingDatabase = async () => {
  if (!isDbConnected()) return false;
  try {
    await mongoose.connection.db.admin().ping();
    return true;
  } catch (e) {
    return false;
  }
};

module.exports = connectDB;
module.exports.isDbConnected = isDbConnected;
module.exports.getDbStatus = getDbStatus;
module.exports.pingDatabase = pingDatabase;
module.exports.getActiveEnvironment = getActiveEnvironment;
