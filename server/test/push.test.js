const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('crypto');
const {createApp} = require('../src/app');

const U1 = '11111111-1111-4111-8111-111111111111';
const SECRET = 'a-long-shared-secret-1234';
const {privateKey, publicKey} = crypto.generateKeyPairSync('rsa', {modulusLength: 2048});
const SA = JSON.stringify({
  project_id: 'zing-test', client_email: 'push@zing-test.iam.gserviceaccount.com',
  private_key: privateKey.export({type: 'pkcs8', format: 'pem'}),
});

function fakeAdmin(tokens) {
  const deleted = [];
  return {
    deleted,
    from: (table) => ({
      select: () => ({eq: async (_c, id) => ({data: table === 'device_tokens' ? (tokens[id] || []).map((token) => ({token})) : [], error: null})}),
      delete: () => ({in: async (_c, list) => { deleted.push(...list); return {error: null}; }}),
    }),
  };
}

// Google's token endpoint + FCM. Token "dead" is unregistered, "flaky" fails.
function fakeGoogle() {
  const calls = {auth: 0, sends: []};
  const fetchImpl = async (url, init) => {
    if (url === 'https://oauth2.googleapis.com/token') {
      calls.auth++;
      const jwt = new URLSearchParams(init.body).get('assertion');
      const [h, c, sig] = jwt.split('.');
      const ok = crypto.createVerify('RSA-SHA256').update(`${h}.${c}`).verify(publicKey, Buffer.from(sig, 'base64url'));
      return ok ? {ok: true, json: async () => ({access_token: 'at-1', expires_in: 3600})} : {ok: false, status: 400};
    }
    const msg = JSON.parse(init.body).message;
    calls.sends.push({url, auth: init.headers.Authorization, msg});
    if (msg.token === 'dead') return {ok: false, status: 404, json: async () => ({error: {status: 'NOT_FOUND', details: [{errorCode: 'UNREGISTERED'}]}})};
    if (msg.token === 'flaky') return {ok: false, status: 503, json: async () => ({error: {status: 'UNAVAILABLE'}})};
    return {ok: true, json: async () => ({name: 'projects/zing-test/messages/1'})};
  };
  return {calls, fetchImpl};
}

async function start({env, tokens = {}, google = fakeGoogle()} = {}) {
  const admin = fakeAdmin(tokens);
  const app = createApp({admin, env: env ?? {PUSH_WEBHOOK_SECRET: SECRET, FCM_SERVICE_ACCOUNT: SA}, fetchImpl: google.fetchImpl});
  const server = await new Promise((r) => { const s = app.listen(0, () => r(s)); });
  const base = `http://127.0.0.1:${server.address().port}`;
  const push = async (body, secret = SECRET) => {
    const r = await fetch(`${base}/internal/push`, {
      method: 'POST', headers: {'Content-Type': 'application/json', 'x-push-secret': secret}, body: JSON.stringify(body)});
    return {status: r.status, json: await r.json()};
  };
  return {push, admin, google, close: () => new Promise((r) => server.close(r))};
}

test('push needs the shared secret', async (t) => {
  const s = await start(); t.after(s.close);
  assert.equal((await s.push({user_id: U1}, 'wrong-secret-wrong-secret')).status, 401);
  assert.equal((await s.push({user_id: U1}, '')).status, 401);
  assert.equal(s.google.calls.sends.length, 0);
});

test('push answers 503 until FCM is configured, and rejects a short secret', async (t) => {
  const noFcm = await start({env: {PUSH_WEBHOOK_SECRET: SECRET}}); t.after(noFcm.close);
  assert.equal((await noFcm.push({user_id: U1})).status, 503);
  const weak = await start({env: {PUSH_WEBHOOK_SECRET: 'short', FCM_SERVICE_ACCOUNT: SA}}); t.after(weak.close);
  assert.equal((await weak.push({user_id: U1}, 'short')).status, 401);
});

test('push sends to every phone, drops dead tokens and reports failures', async (t) => {
  const s = await start({tokens: {[U1]: ['good-1', 'dead', 'flaky', 'good-2']}}); t.after(s.close);
  const r = await s.push({user_id: U1, title: 'New order', body: 'Cara placed an order', data: {type: 'order', orderId: 'o1', n: 2}});
  assert.equal(r.status, 200);
  assert.deepEqual(r.json, {sent: 2, removed: 1, failed: 1});
  assert.deepEqual(s.admin.deleted, ['dead']);
  const first = s.google.calls.sends[0];
  assert.equal(first.url, 'https://fcm.googleapis.com/v1/projects/zing-test/messages:send');
  assert.equal(first.auth, 'Bearer at-1');
  assert.deepEqual(first.msg.notification, {title: 'New order', body: 'Cara placed an order'});
  assert.deepEqual(first.msg.data, {type: 'order', orderId: 'o1', n: '2'}, 'data values are strings');
  assert.equal(s.google.calls.auth, 1, 'the access token is signed once and reused');
});

test('push validates input and is a no-op for a user with no phones', async (t) => {
  const s = await start(); t.after(s.close);
  assert.equal((await s.push({user_id: 'nope'})).status, 400);
  assert.deepEqual((await s.push({user_id: U1, title: 'x'})).json, {sent: 0, removed: 0, failed: 0});
});

test('the service account may be given as base64', async (t) => {
  const s = await start({env: {PUSH_WEBHOOK_SECRET: SECRET, FCM_SERVICE_ACCOUNT: Buffer.from(SA).toString('base64')},
    tokens: {[U1]: ['good-1']}}); t.after(s.close);
  assert.deepEqual((await s.push({user_id: U1, title: 't'})).json, {sent: 1, removed: 0, failed: 0});
});
