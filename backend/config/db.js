const mongoose = require('mongoose');

// Disable buffering so Mongoose operations fail fast instead of hanging when DB is offline
mongoose.set('bufferCommands', false);

let isConnected = false;
let retryTimer = null;
let lastConnectionError = null;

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
  console.log('[DB] Initiating MongoDB connection...');
  const mongoURI = process.env.MONGODB_URI || process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/oralytics';
  const isStrictProduction = process.env.NODE_ENV === 'production' && process.env.REQUIRE_MONGODB === 'true';

  try {
    const conn = await mongoose.connect(mongoURI, {
      serverSelectionTimeoutMS: 8000,
      connectTimeoutMS: 8000,
    });
    isConnected = true;
    lastConnectionError = null;
    console.log(`[DB] Connected successfully to MongoDB. Cluster Host: ${conn.connection.host}, DB: ${conn.connection.name}`);
    return true;
  } catch (err) {
    isConnected = false;
    lastConnectionError = err.message;

    if (isStrictProduction) {
      console.error(`[CRITICAL] MongoDB Atlas connection FAILED in STRICT PRODUCTION mode: ${err.message}`);
      console.error('[CRITICAL] Local-file fallback is disabled under REQUIRE_MONGODB=true to prevent data loss on ephemeral storage.');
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
  return {
    connected,
    readyState: mongoose.connection.readyState,
    host: connected ? mongoose.connection.host : null,
    dbName: connected ? mongoose.connection.name : (process.env.DB_NAME || 'oralytics'),
    storageEngine: connected ? 'MongoDB Atlas' : 'Local File Engine (Offline Degraded)',
    isProductionCluster: connected,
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
