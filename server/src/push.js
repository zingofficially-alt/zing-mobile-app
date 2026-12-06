const crypto = require('crypto');

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const TOKEN_URL = 'https://oauth2.googleapis.com/token';

/** Reads the Firebase service account from FCM_SERVICE_ACCOUNT (JSON, or base64 of it). */
function readServiceAccount(raw) {
  if (!raw) return null;
  try {
    const text = raw.trim().startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
    const sa = JSON.parse(text);
    return sa.client_email && sa.private_key && sa.project_id ? sa : null;
  } catch (_) {
    return null;
  }
}

const b64url = (v) => Buffer.from(typeof v === 'string' ? v : JSON.stringify(v)).toString('base64url');

/**
 * Sends pushes through Firebase Cloud Messaging (HTTP v1). Gets an OAuth
 * token from the service account and keeps it until shortly before expiry.
 */
function createFcm({serviceAccount, fetchImpl, now = Date.now}) {
  let cached = null; // {token, until}

  async function accessToken() {
    if (cached && cached.until > now()) return cached.token;
    const iat = Math.floor(now() / 1000);
    const head = b64url({alg: 'RS256', typ: 'JWT'});
    const claims = b64url({iss: serviceAccount.client_email, scope: SCOPE, aud: TOKEN_URL, iat, exp: iat + 3600});
    const signature = crypto.createSign('RSA-SHA256').update(`${head}.${claims}`)
        .sign(serviceAccount.private_key).toString('base64url');
    const r = await fetchImpl(TOKEN_URL, {
      method: 'POST',
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: `${head}.${claims}.${signature}`,
      }).toString(),
    });
    if (!r.ok) throw new Error(`FCM auth failed (${r.status})`);
    const json = await r.json();
    cached = {token: json.access_token, until: now() + (Number(json.expires_in) || 3600) * 1000 - 60_000};
    return cached.token;
  }

  /** Sends one message; returns 'sent', 'gone' (token no longer valid) or 'failed'. */
  async function send(token, {title, body, data}) {
    const bearer = await accessToken();
    const r = await fetchImpl(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`, {
          method: 'POST',
          headers: {'Content-Type': 'application/json', 'Authorization': `Bearer ${bearer}`},
          body: JSON.stringify({message: {
            token,
            notification: {title, body},
            // FCM data values must be strings.
            data: Object.fromEntries(Object.entries(data || {})
                .filter(([, v]) => v !== null && v !== undefined)
                .map(([k, v]) => [k, typeof v === 'string' ? v : JSON.stringify(v)])),
            android: {priority: 'high', notification: {sound: 'default'}},
            apns: {payload: {aps: {sound: 'default'}}},
          }}),
        });
    if (r.ok) return 'sent';
    let code = '';
    try {
      const err = (await r.json())?.error;
      code = (err?.details || []).map((d) => d.errorCode).find(Boolean) || err?.status || '';
    } catch (_) { /* ignore */ }
    if (r.status === 404 || code === 'UNREGISTERED' ||
        (r.status === 400 && code === 'INVALID_ARGUMENT')) return 'gone';
    return 'failed';
  }

  return {send};
}

module.exports = {readServiceAccount, createFcm};
