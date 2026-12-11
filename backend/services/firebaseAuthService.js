const { initializeApp, cert, getApps, getApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');

const REQUIRED_SERVICE_ACCOUNT_FIELDS = ['project_id', 'client_email', 'private_key'];

let initializedWithCredential = false;
let authClientResolver = (app) => getAuth(app);

function parseServiceAccount(rawValue) {
  if (!rawValue || typeof rawValue !== 'string' || !rawValue.trim()) {
    return null;
  }

  const trimmed = rawValue.trim();
  let parsed;

  if (trimmed.startsWith('{')) {
    try {
      parsed = JSON.parse(trimmed);
    } catch (_) {
      throw new Error(
        '[FIREBASE] Invalid FIREBASE_SERVICE_ACCOUNT_KEY: malformed JSON.'
      );
    }
  } else {
    try {
      parsed = require(trimmed);
    } catch (_) {
      throw new Error(
        '[FIREBASE] Invalid FIREBASE_SERVICE_ACCOUNT_KEY: unable to load service account configuration.'
      );
    }
  }

  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new Error(
      '[FIREBASE] Invalid FIREBASE_SERVICE_ACCOUNT_KEY: expected a service account JSON object.'
    );
  }

  const missingFields = REQUIRED_SERVICE_ACCOUNT_FIELDS.filter(
    (field) => typeof parsed[field] !== 'string' || !parsed[field].trim()
  );
  if (missingFields.length > 0) {
    throw new Error(
      `[FIREBASE] Invalid FIREBASE_SERVICE_ACCOUNT_KEY: missing required field(s): ${missingFields.join(', ')}.`
    );
  }

  return parsed;
}

function getOrInitializeFirebaseApp() {
  const projectId = (process.env.FIREBASE_PROJECT_ID || 'oralytics-977ea').trim();
  const serviceAccountRaw = process.env.FIREBASE_SERVICE_ACCOUNT_KEY;
  const hasServiceAccountEnv = Boolean(
    typeof serviceAccountRaw === 'string' && serviceAccountRaw.trim()
  );

  const existingApps = getApps();
  if (existingApps.length > 0) {
    return {
      app: getApp(),
      hasServiceAccount: initializedWithCredential === true,
      projectId,
    };
  }

  initializedWithCredential = false;

  if (hasServiceAccountEnv) {
    const parsedCreds = parseServiceAccount(serviceAccountRaw);
    const effectiveProjectId = parsedCreds.project_id.trim() || projectId;

    let credential;
    try {
      credential = cert(parsedCreds);
    } catch (certErr) {
      throw new Error(
        `[FIREBASE] Invalid FIREBASE_SERVICE_ACCOUNT_KEY credential fields: ${certErr.message}`
      );
    }

    const app = initializeApp({
      credential,
      projectId: effectiveProjectId,
    });
    initializedWithCredential = true;
    return {
      app,
      hasServiceAccount: true,
      projectId: effectiveProjectId,
    };
  }

  const app = initializeApp({ projectId });
  initializedWithCredential = Boolean(
    process.env.GOOGLE_APPLICATION_CREDENTIALS &&
      String(process.env.GOOGLE_APPLICATION_CREDENTIALS).trim()
  );
  return {
    app,
    hasServiceAccount: initializedWithCredential,
    projectId,
  };
}

/**
 * Cryptographically verifies a Firebase ID token using Firebase Admin SDK.
 * Rejects missing, malformed, invalid-signature, expired, revoked, and disabled-account tokens.
 * Never enables checkRevoked unless valid service-account credentials were actually loaded.
 * Never logs raw tokens, private keys, or credentials.
 */
async function verifyIdToken(idToken, expectedPhone = null) {
  if (!idToken || typeof idToken !== 'string' || !idToken.trim()) {
    return { valid: false, statusCode: 401, reason: 'NO_TOKEN' };
  }

  const expectedProjectId = (process.env.FIREBASE_PROJECT_ID || 'oralytics-977ea').trim();

  let appState;
  try {
    appState = getOrInitializeFirebaseApp();
  } catch (configErr) {
    console.error(configErr.message);
    return {
      valid: false,
      statusCode: 500,
      reason: 'FIREBASE_CONFIG_ERROR',
    };
  }

  try {
    const { app, hasServiceAccount } = appState;
    const checkRevoked = hasServiceAccount === true;
    const auth = authClientResolver(app);
    const decodedToken = await auth.verifyIdToken(idToken.trim(), checkRevoked);

    if (
      decodedToken.aud !== expectedProjectId &&
      decodedToken.firebase?.project_id !== expectedProjectId
    ) {
      return {
        valid: false,
        statusCode: 401,
        reason: 'PROJECT_MISMATCH',
      };
    }

    if (expectedPhone && decodedToken.phone_number) {
      const cleanExpected = expectedPhone.replace(/\D/g, '');
      const cleanActual = decodedToken.phone_number.replace(/\D/g, '');
      if (
        cleanExpected !== cleanActual &&
        !cleanExpected.endsWith(cleanActual) &&
        !cleanActual.endsWith(cleanExpected)
      ) {
        return { valid: false, statusCode: 401, reason: 'PHONE_NUMBER_MISMATCH' };
      }
    }

    return {
      valid: true,
      method: 'FIREBASE_ADMIN_SDK',
      uid: decodedToken.uid,
      email: decodedToken.email ? String(decodedToken.email).trim().toLowerCase() : null,
      emailVerified: Boolean(decodedToken.email_verified),
      phoneNumber: decodedToken.phone_number || null,
      signInProvider: decodedToken.firebase?.sign_in_provider || null,
      payload: decodedToken,
    };
  } catch (err) {
    const code = err && err.code ? String(err.code) : '';
    if (code === 'auth/id-token-revoked') {
      return { valid: false, statusCode: 401, reason: 'TOKEN_REVOKED' };
    }
    if (code === 'auth/id-token-expired') {
      return { valid: false, statusCode: 401, reason: 'TOKEN_EXPIRED' };
    }
    if (code === 'auth/user-disabled') {
      return { valid: false, statusCode: 403, reason: 'USER_DISABLED' };
    }
    return {
      valid: false,
      statusCode: 401,
      reason: code || 'INVALID_TOKEN',
    };
  }
}

async function deleteUserByUid(firebaseUid) {
  const uid = typeof firebaseUid === 'string' ? firebaseUid.trim() : '';
  if (!uid) {
    return {
      deleted: false,
      statusCode: 400,
      reason: 'MISSING_UID',
      message: 'Valid Firebase UID is required.',
    };
  }

  let appState;
  try {
    appState = getOrInitializeFirebaseApp();
  } catch (configErr) {
    console.error(configErr.message);
    return {
      deleted: false,
      statusCode: 503,
      reason: 'FIREBASE_CONFIG_ERROR',
      message: 'Firebase service account configuration is invalid.',
    };
  }

  if (appState.hasServiceAccount !== true) {
    return {
      deleted: false,
      statusCode: 503,
      reason: 'SERVICE_ACCOUNT_REQUIRED',
      message:
        'Firebase Admin service-account credentials are required to delete authentication accounts.',
    };
  }

  try {
    const auth = authClientResolver(appState.app);
    await auth.deleteUser(uid);
    return {
      deleted: true,
      uid,
      alreadyMissing: false,
    };
  } catch (err) {
    const code = err && err.code ? String(err.code) : '';
    if (code === 'auth/user-not-found') {
      return {
        deleted: true,
        uid,
        alreadyMissing: true,
      };
    }
    return {
      deleted: false,
      statusCode: 502,
      reason: code || 'FIREBASE_DELETE_FAILED',
      message: 'Failed to delete Firebase authentication account. Local data was preserved.',
    };
  }
}

async function deleteUserFirestoreData(firebaseUid, options = {}) {
  const uid = typeof firebaseUid === 'string' ? firebaseUid.trim() : '';
  if (!uid) {
    return {
      deleted: false,
      reason: 'MISSING_UID',
      error: 'Valid Firebase UID is required.',
    };
  }

  let appState;
  try {
    appState = getOrInitializeFirebaseApp();
  } catch (configErr) {
    console.error(configErr.message);
    return {
      deleted: false,
      reason: 'FIREBASE_CONFIG_ERROR',
      error: 'Firebase service account configuration is invalid.',
    };
  }

  if (appState.hasServiceAccount !== true) {
    return {
      deleted: false,
      reason: 'SERVICE_ACCOUNT_REQUIRED',
      error: 'Firebase Admin service-account credentials are required.',
    };
  }

  try {
    const resolveFirestore =
      typeof options.firestoreResolver === 'function'
        ? options.firestoreResolver
        : (app) => (app && typeof app.firestore === 'function' ? app.firestore() : getFirestore(app));

    const db = resolveFirestore(appState.app);
    await Promise.all([
      db.collection('users').doc(uid).delete(),
      db.collection('health_data').doc(uid).delete(),
    ]);

    return {
      deleted: true,
      uid,
    };
  } catch (err) {
    return {
      deleted: false,
      reason: (err && err.code) || 'FIRESTORE_DELETE_FAILED',
      error: (err && err.message) || 'Failed to delete Firestore user documents.',
    };
  }
}

async function _resetFirebaseStateForTesting() {
  initializedWithCredential = false;
  authClientResolver = (app) => getAuth(app);
  const apps = getApps();
  await Promise.all(apps.map((app) => deleteApp(app)));
}

function _setAuthClientResolverForTesting(resolver) {
  authClientResolver = resolver || ((app) => getAuth(app));
}

module.exports = {
  verifyIdToken,
  deleteUserByUid,
  deleteUserFirestoreData,
  getOrInitializeFirebaseApp,
  parseServiceAccount,
  _resetFirebaseStateForTesting,
  _setAuthClientResolverForTesting,
};
