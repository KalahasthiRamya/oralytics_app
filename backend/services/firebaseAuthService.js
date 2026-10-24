const admin = require('firebase-admin');

let firebaseAdminInitialized = false;

function initializeFirebaseAdmin() {
  if (firebaseAdminInitialized) return true;

  const projectId = process.env.FIREBASE_PROJECT_ID || 'oralytics-977ea';
  const serviceAccountJson = process.env.FIREBASE_SERVICE_ACCOUNT_KEY;

  if (serviceAccountJson) {
    try {
      let parsedCreds;
      if (serviceAccountJson.trim().startsWith('{')) {
        parsedCreds = JSON.parse(serviceAccountJson);
      } else {
        parsedCreds = require(serviceAccountJson);
      }
      admin.initializeApp({
        credential: admin.credential.cert(parsedCreds),
        projectId: parsedCreds.project_id || projectId,
      });
      firebaseAdminInitialized = true;
      console.log(`[FIREBASE] Firebase Admin SDK initialized with Service Account for project: ${parsedCreds.project_id || projectId}`);
      return true;
    } catch (e) {
      console.warn(`[FIREBASE] Failed to initialize Firebase Admin with service account: ${e.message}`);
    }
  }

  // If application default credentials or project ID only
  const apps = typeof admin.getApps === 'function' ? admin.getApps() : (admin.apps || []);
  if (!apps.length) {
    try {
      admin.initializeApp({
        projectId,
      });
      firebaseAdminInitialized = true;
      console.log(`[FIREBASE] Firebase Admin initialized with project ID: ${projectId}`);
      return true;
    } catch (e) {
      // Default credentials might not be configured
      return false;
    }
  }

  return true;
}

/**
 * Verify Firebase ID Token with full checks:
 * 1. Project ID (aud)
 * 2. Issuer (iss)
 * 3. Expiry (exp)
 * 4. Revocation check (when Admin SDK is initialized)
 * 5. Phone number match
 */
async function verifyIdToken(idToken, expectedPhone = null) {
  if (!idToken || typeof idToken !== 'string') {
    return { valid: false, reason: 'NO_TOKEN' };
  }

  const expectedProjectId = process.env.FIREBASE_PROJECT_ID || 'oralytics-977ea';

  // Approach A: Try Firebase Admin SDK if initialized
  try {
    const adminReady = initializeFirebaseAdmin();
    const apps = typeof admin.getApps === 'function' ? admin.getApps() : (admin.apps || []);
    if (adminReady && apps.length) {
      const decodedToken = await admin.auth().verifyIdToken(idToken, true);
      
      // Project ID check
      if (decodedToken.aud !== expectedProjectId && decodedToken.firebase?.project_id !== expectedProjectId) {
        return {
          valid: false,
          reason: `PROJECT_MISMATCH: expected ${expectedProjectId}, got ${decodedToken.aud}`,
        };
      }

      // Phone number check
      if (expectedPhone && decodedToken.phone_number) {
        const cleanExpected = expectedPhone.replace(/\D/g, '');
        const cleanActual = decodedToken.phone_number.replace(/\D/g, '');
        if (cleanExpected !== cleanActual && !cleanExpected.endsWith(cleanActual) && !cleanActual.endsWith(cleanExpected)) {
          return { valid: false, reason: 'PHONE_NUMBER_MISMATCH' };
        }
      }

      return {
        valid: true,
        method: 'FIREBASE_ADMIN_SDK',
        uid: decodedToken.uid,
        phoneNumber: decodedToken.phone_number || null,
        payload: decodedToken,
      };
    }
  } catch (adminErr) {
    if (adminErr.code === 'auth/id-token-revoked') {
      return { valid: false, reason: 'TOKEN_REVOKED' };
    }
    if (adminErr.code === 'auth/id-token-expired') {
      return { valid: false, reason: 'TOKEN_EXPIRED' };
    }
    // For invalid signature / mock token, pass to tokeninfo check or return invalid
  }

  // Approach B: Cryptographic verification via Google's OAuth2 Tokeninfo endpoint
  try {
    const res = await fetch(`https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`);
    if (!res.ok) {
      return { valid: false, reason: `INVALID_TOKEN (HTTP ${res.status})` };
    }

    const payload = await res.json();

    // Verify audience matches Firebase Project ID
    if (payload.aud !== expectedProjectId) {
      return {
        valid: false,
        reason: `PROJECT_MISMATCH: expected ${expectedProjectId}, got ${payload.aud}`,
      };
    }

    // Verify expiration
    const now = Math.floor(Date.now() / 1000);
    if (payload.exp && parseInt(payload.exp, 10) < now) {
      return { valid: false, reason: 'TOKEN_EXPIRED' };
    }

    // Verify phone number match if provided
    if (expectedPhone && payload.phone_number) {
      const cleanExpected = expectedPhone.replace(/\D/g, '');
      const cleanActual = payload.phone_number.replace(/\D/g, '');
      if (cleanExpected !== cleanActual && !cleanExpected.endsWith(cleanActual) && !cleanActual.endsWith(cleanExpected)) {
        return { valid: false, reason: 'PHONE_NUMBER_MISMATCH' };
      }
    }

    return {
      valid: true,
      method: 'GOOGLE_OAUTH2_TOKENINFO',
      uid: payload.user_id || payload.sub,
      phoneNumber: payload.phone_number || null,
      payload,
    };
  } catch (err) {
    return { valid: false, reason: `NETWORK_ERROR: ${err.message}` };
  }
}

module.exports = {
  initializeFirebaseAdmin,
  verifyIdToken,
};
