/*
 * Tests for the Apps Script code, run with Node against in-memory mocks:
 *   node google_apps_script/tests/run_tests.js
 * Not deployed (see ../.claspignore). These test the script's own logic;
 * they do not talk to Google, Firebase or a real Sheet.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('assert');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const os = require('os');
const { createServices } = require('./gas_mocks');

const ROOT = path.join(__dirname, '..');
const FILES = ['Config.gs', 'Security.gs', 'TokenManager.gs', 'FirebaseService.gs',
  'NotificationManager.gs', 'Scheduler.gs', 'Dashboard.gs', 'Code.gs'];
const PROJECT = 'demo-project';

/** A fresh script context with the sheets set up and properties filled in. */
function load() {
  const svc = createServices();
  const ctx = vm.createContext(Object.assign({}, svc.globals));
  for (const f of FILES) vm.runInContext(fs.readFileSync(path.join(ROOT, f), 'utf8'), ctx, { filename: f });
  Object.assign(svc.props, {
    FIREBASE_PROJECT_ID: PROJECT,
    FIREBASE_WEB_API_KEY: 'public-web-key',
    ADMIN_EMAILS: 'admin@example.com',
  });
  for (const [name, headers] of [
    ['Users', ctx.CONFIG.USERS_HEADERS], ['Notifications', ctx.CONFIG.NOTIFICATIONS_HEADERS],
    ['Notification Logs', ctx.CONFIG.LOGS_HEADERS], ['_Queue', ctx.CONFIG.QUEUE_HEADERS],
  ]) svc.ss.insertSheet(name).appendRow(headers);
  return { ctx, svc, users: () => svc.ss.getSheetByName('Users').rowsAsObjects() };
}

// ---- ID tokens ----------------------------------------------------------------

const b64url = (v) => Buffer.from(typeof v === 'string' ? v : JSON.stringify(v)).toString('base64')
  .replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');

function claimsFor(uid, over) {
  const now = Math.floor(Date.now() / 1000);
  return Object.assign({
    iss: 'https://securetoken.google.com/' + PROJECT, aud: PROJECT, sub: uid, user_id: uid,
    iat: now - 10, exp: now + 3600, auth_time: now - 100,
    firebase: { sign_in_provider: 'anonymous' },
  }, over || {});
}

/** An unsigned-looking token for "lookup" mode (Google's answer is mocked). */
function fakeIdToken(uid, over, headerOver) {
  const header = Object.assign({ alg: 'RS256', kid: 'k1', typ: 'JWT' }, headerOver || {});
  return b64url(header) + '.' + b64url(claimsFor(uid, over)) + '.' + b64url('x'.repeat(256));
}

/** Identity Toolkit mock: accepts tokens whose payload says sub, unless revoked. */
function identityToolkit(svc, opts) {
  const o = opts || {};
  return (url, params) => {
    if (url.indexOf('identitytoolkit.googleapis.com') >= 0) {
      const token = JSON.parse(params.payload).idToken;
      if (o.reject) return { code: 400, body: { error: { message: 'INVALID_ID_TOKEN' } } };
      const sub = JSON.parse(Buffer.from(token.split('.')[1], 'base64').toString()).sub;
      return { code: 200, body: { users: [{ localId: sub }] } };
    }
    if (o.next) return o.next(url, params);
    throw new Error('unexpected fetch ' + url);
  };
}

// ---- Requests -------------------------------------------------------------------

let n = 0;
function uuid() {
  n++;
  const h = crypto.createHash('md5').update('i' + n).digest('hex');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-4${h.slice(13, 16)}-a${h.slice(17, 20)}-${h.slice(20, 32)}`;
}
const TOKEN = (s) => 'fcm_' + s + '_' + 'A'.repeat(140);

function post(ctx, body) {
  const out = ctx.doPost({ postData: { contents: typeof body === 'string' ? body : JSON.stringify(body), length: 1 } });
  return JSON.parse(out.getContent());
}

function reg(uid, installationId, token, extra) {
  return Object.assign({
    schemaVersion: 1, action: 'register', idToken: fakeIdToken(uid), installationId,
    platform: 'android', fcmToken: token, appVersion: '1.0.0', buildNumber: '7',
    notificationPermission: 'granted',
  }, extra || {});
}

// ---- Runner -----------------------------------------------------------------------

const tests = [];
const test = (name, fn) => tests.push({ name, fn });

// =============================================================================
// Registration endpoint
// =============================================================================

test('register creates one row and answers with the documented JSON', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  const res = post(ctx, reg('userA', id, TOKEN('a')));
  assert.deepStrictEqual(res, { success: true, code: 'ok', message: 'Token synchronized' });
  const rows = users();
  assert.strictEqual(rows.length, 1);
  assert.strictEqual(rows[0]['Installation ID'], id);
  assert.strictEqual(rows[0]['User ID'], 'userA');
  assert.strictEqual(rows[0]['FCM Token'], TOKEN('a'));
  assert.strictEqual(rows[0]['Active Status'], true);
  assert.strictEqual(rows[0]['Select'], false);
  assert.strictEqual(Object.prototype.toString.call(rows[0]['Registered At']), '[object Date]');
});

test('the user ID comes from the verified token, never from the body', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  post(ctx, reg('realUser', uuid(), TOKEN('a'), { userId: 'spoofed', uid: 'spoofed' }));
  assert.strictEqual(users()[0]['User ID'], 'realUser');
});

test('re-registering the same installation updates it: no duplicate rows', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  post(ctx, reg('userA', id, TOKEN('a')));
  const first = users()[0]['Token Updated At'];
  post(ctx, reg('userA', id, TOKEN('a'), { appVersion: '1.1.0', buildNumber: '8' }));
  assert.strictEqual(users().length, 1);
  assert.strictEqual(users()[0]['App Version'], '1.1.0');
  assert.strictEqual(users()[0]['Token Updated At'], first, 'token unchanged keeps Token Updated At');
  post(ctx, reg('userA', id, TOKEN('rotated')));
  assert.strictEqual(users().length, 1);
  assert.strictEqual(users()[0]['FCM Token'], TOKEN('rotated'));
});

test('several devices per user are separate rows', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  post(ctx, reg('userA', uuid(), TOKEN('phone')));
  post(ctx, reg('userA', uuid(), TOKEN('tablet'), { platform: 'ios' }));
  assert.strictEqual(users().length, 2);
});

test('an FCM token moving to a new installation retires the old row', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const oldId = uuid(), newId = uuid();
  post(ctx, reg('userA', oldId, TOKEN('same')));
  post(ctx, reg('userA', newId, TOKEN('same')));
  const rows = users();
  const old = rows.find((r) => r['Installation ID'] === oldId);
  const neu = rows.find((r) => r['Installation ID'] === newId);
  assert.strictEqual(old['Active Status'], false);
  assert.strictEqual(old['FCM Token'], '');
  assert.strictEqual(neu['Active Status'], true);
});

test('another user cannot take over an active installation without its token', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  post(ctx, reg('userA', id, TOKEN('a')));
  const res = post(ctx, reg('attacker', id, TOKEN('evil')));
  assert.strictEqual(res.success, false);
  assert.strictEqual(res.code, 'installation_conflict');
  assert.strictEqual(users()[0]['User ID'], 'userA');
  assert.strictEqual(users()[0]['FCM Token'], TOKEN('a'));
});

test('account switch on the same device (same token) moves the installation', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  post(ctx, reg('anonUser', id, TOKEN('a')));
  const res = post(ctx, reg('signedInUser', id, TOKEN('a')));
  assert.strictEqual(res.success, true);
  assert.strictEqual(users().length, 1);
  assert.strictEqual(users()[0]['User ID'], 'signedInUser');
});

test('after the owner deactivates (logout), the next user can register the installation', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  post(ctx, reg('userA', id, TOKEN('a')));
  post(ctx, { schemaVersion: 1, action: 'deactivate', idToken: fakeIdToken('userA'), installationId: id, platform: 'android' });
  const res = post(ctx, reg('userB', id, TOKEN('fresh')));
  assert.strictEqual(res.success, true);
  assert.strictEqual(users()[0]['User ID'], 'userB');
  assert.strictEqual(users()[0]['Active Status'], true);
});

test('deactivate clears the token; only the owner may deactivate', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  post(ctx, reg('userA', id, TOKEN('a')));
  const deny = post(ctx, { schemaVersion: 1, action: 'deactivate', idToken: fakeIdToken('userB'), installationId: id, platform: 'android' });
  assert.strictEqual(deny.code, 'forbidden');
  assert.strictEqual(users()[0]['Active Status'], true);
  const ok = post(ctx, { schemaVersion: 1, action: 'deactivate', idToken: fakeIdToken('userA'), installationId: id, platform: 'android' });
  assert.deepStrictEqual(ok, { success: true, code: 'ok', message: 'Token deactivated' });
  assert.strictEqual(users()[0]['Active Status'], false);
  assert.strictEqual(users()[0]['FCM Token'], '');
  const missing = post(ctx, { schemaVersion: 1, action: 'deactivate', idToken: fakeIdToken('userA'), installationId: uuid(), platform: 'android' });
  assert.strictEqual(missing.code, 'not_found');
});

test('every field is validated', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  const bad = [
    'not json',
    '[]',
    reg('u', id, TOKEN('a'), { schemaVersion: 2 }),
    reg('u', id, TOKEN('a'), { action: 'send' }),
    reg('u', 'not-a-uuid', TOKEN('a')),
    reg('u', id, TOKEN('a'), { platform: 'web' }),
    reg('u', id, 'short'),
    reg('u', id, TOKEN('a') + ' =HYPERLINK("x")'),
    reg('u', id, TOKEN('a'), { appVersion: '=1+1' }),
    reg('u', id, TOKEN('a'), { buildNumber: '7a' }),
    reg('u', id, TOKEN('a'), { notificationPermission: 'yes' }),
    reg('u', id, undefined),
  ];
  for (const body of bad) {
    const res = post(ctx, body);
    assert.strictEqual(res.success, false, JSON.stringify(body).slice(0, 80));
    assert.strictEqual(res.code, 'invalid_request', JSON.stringify(body).slice(0, 80));
  }
  assert.strictEqual(post(ctx, 'x'.repeat(9000)).code, 'invalid_request');
  const noToken = reg('u', id, TOKEN('a'));
  delete noToken.idToken;
  assert.strictEqual(post(ctx, noToken).code, 'unauthorized');
});

test('invalid ID tokens are refused (claims and Google check)', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const id = uuid();
  const cases = [
    fakeIdToken('u', { aud: 'other-project' }),
    fakeIdToken('u', { iss: 'https://securetoken.google.com/other-project' }),
    fakeIdToken('u', { exp: Math.floor(Date.now() / 1000) - 5 }),
    fakeIdToken('u', { iat: Math.floor(Date.now() / 1000) + 3600 }),
    fakeIdToken('u', { sub: '' }),
    fakeIdToken('u', {}, { alg: 'HS256' }),
    fakeIdToken('u', {}, { alg: 'none' }),
    'a.b',
  ];
  for (const t of cases) {
    const res = post(ctx, Object.assign(reg('u', id, TOKEN('a')), { idToken: t }));
    assert.strictEqual(res.code, 'unauthorized', t.slice(0, 40));
  }
  svc.state.fetchHandler = identityToolkit(svc, { reject: true });
  assert.strictEqual(post(ctx, reg('u', id, TOKEN('a'))).code, 'unauthorized');
  assert.strictEqual(users().length, 0);
});

test('a verified token is cached: one Google check per token', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const body = reg('userA', uuid(), TOKEN('a'));
  post(ctx, body);
  post(ctx, body);
  const lookups = svc.state.fetchLog.filter((f) => f.url.indexOf('identitytoolkit') >= 0);
  assert.strictEqual(lookups.length, 1);
});

test('responses never contain tokens or other rows', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  post(ctx, reg('userA', uuid(), TOKEN('secret-a')));
  const res = post(ctx, reg('userB', uuid(), TOKEN('b')));
  assert.deepStrictEqual(Object.keys(res).sort(), ['code', 'message', 'success']);
  assert.ok(JSON.stringify(res).indexOf('fcm_') < 0);
  const get = JSON.parse(ctx.doGet({}).getContent());
  assert.strictEqual(get.code, 'method_not_allowed');
});

test('requests are throttled per installation', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const body = reg('userA', uuid(), TOKEN('a'));
  let last;
  for (let i = 0; i < 21; i++) last = post(ctx, body);
  assert.strictEqual(last.code, 'rate_limited');
  assert.strictEqual(last.retryable, true);
});

test('a busy lock answers busy (retryable) instead of waiting forever', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  svc.state.lockFree = false;
  const res = post(ctx, reg('userA', uuid(), TOKEN('a')));
  assert.strictEqual(res.code, 'busy');
  assert.strictEqual(res.retryable, true);
});

test('unexpected errors become a retryable server_error, not a stack trace', () => {
  const { ctx, svc } = load();
  svc.state.fetchHandler = () => { throw new Error('boom: secret detail'); };
  const res = post(ctx, reg('userA', uuid(), TOKEN('a')));
  assert.deepStrictEqual(res, { success: false, code: 'server_error', message: 'Server error', retryable: true });
});

test('formula-like text is written as plain text', () => {
  const { ctx } = load();
  assert.strictEqual(ctx.safeCell_('=IMPORTXML("http://x")'), '\'=IMPORTXML("http://x")');
  assert.strictEqual(ctx.safeCell_('+1'), "'+1");
  assert.strictEqual(ctx.safeCell_('-cmd'), "'-cmd");
  assert.strictEqual(ctx.safeCell_('@sum'), "'@sum");
  assert.strictEqual(ctx.safeCell_('plain'), 'plain');
  assert.strictEqual(ctx.safeCell_(5), 5);
});

test('an FCM token that starts with "-" survives the apostrophe guard', () => {
  const { ctx, svc, users } = load();
  svc.state.fetchHandler = identityToolkit(svc);
  const token = '-' + TOKEN('dash');
  post(ctx, reg('userA', uuid(), token));
  assert.strictEqual(users()[0]['FCM Token'], token);
});

// =============================================================================
// Local RS256 verification
// =============================================================================

test('local RS256 verification accepts real signatures and rejects forgeries', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'gas-rsa-'));
  try {
    const keyFile = path.join(dir, 'k.pem'), certFile = path.join(dir, 'c.pem');
    execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', keyFile,
      '-out', certFile, '-days', '1', '-subj', '/CN=test'], { stdio: 'ignore' });
    const privateKey = fs.readFileSync(keyFile, 'utf8');
    const certPem = fs.readFileSync(certFile, 'utf8');
    const sign = (claims, kid) => {
      const input = b64url({ alg: 'RS256', kid: kid || 'kid1', typ: 'JWT' }) + '.' + b64url(claims);
      const sig = crypto.sign('sha256', Buffer.from(input), privateKey).toString('base64')
        .replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
      return input + '.' + sig;
    };
    const { ctx, svc } = load();
    svc.props.ID_TOKEN_VERIFY = 'local';
    svc.state.fetchHandler = (url) => {
      if (url.indexOf('securetoken@system.gserviceaccount.com') >= 0) {
        return { code: 200, body: { kid1: certPem }, headers: { 'Cache-Control': 'public, max-age=20000' } };
      }
      throw new Error('local mode must not call ' + url);
    };
    const good = sign(claimsFor('userL'));
    assert.strictEqual(ctx.verifyFirebaseIdToken_(good).uid, 'userL');

    const parts = good.split('.');
    const tampered = parts[0] + '.' + b64url(claimsFor('admin')) + '.' + parts[2];
    assert.throws(() => ctx.verifyFirebaseIdToken_(tampered), /bad signature/);
    assert.throws(() => ctx.verifyFirebaseIdToken_(sign(claimsFor('userL'), 'unknown-kid')), /unknown kid/);

    const other = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey;
    const input = parts[0] + '.' + parts[1];
    const forged = input + '.' + crypto.sign('sha256', Buffer.from(input), other).toString('base64')
      .replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
    svc.cache['idt:x'] = null;
    assert.throws(() => ctx.verifyFirebaseIdToken_(forged), /bad signature/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

// =============================================================================
// Sending
// =============================================================================

/** A Date from the script's own realm (instanceof Date works there). */
const D = (ctx, ms) => vm.runInContext('new Date(' + (ms === undefined ? Date.now() : ms) + ')', ctx);

/** Users rows straight into the sheet. */
function seedUsers(svc, ctx, list) {
  const sheet = svc.ss.getSheetByName('Users');
  list.forEach((u, i) => {
    sheet.appendRow([u.select === true, u.id || uuid(), u.uid || 'user' + i, u.token === undefined ? TOKEN('t' + i) : u.token,
      u.platform || 'android', u.version || '1.0.0', '7', u.permission || 'granted', D(ctx), D(ctx), D(ctx),
      u.active === undefined ? true : u.active, '']);
  });
}

/** FCM mock: per-token behaviour from a map {token: code}, default 200. */
function fcm(map, seen) {
  return (url, params) => {
    assert.ok(url.indexOf('https://fcm.googleapis.com/v1/projects/demo-project/messages:send') === 0, url);
    assert.strictEqual(params.headers.Authorization, 'Bearer oauth-token-1');
    const msg = JSON.parse(params.payload).message;
    if (seen) seen.push(msg);
    const what = map[msg.token];
    if (!what) return { code: 200, body: { name: 'projects/demo-project/messages/' + seen.length } };
    if (what === 'UNREGISTERED') {
      return { code: 404, body: { error: { code: 404, status: 'NOT_FOUND', message: 'Requested entity was not found.',
        details: [{ '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError', errorCode: 'UNREGISTERED' }] } } };
    }
    if (what === 'UNAVAILABLE') return { code: 503, body: { error: { status: 'UNAVAILABLE', message: 'try later' } } };
    if (what === 'INVALID_ARGUMENT') {
      return { code: 400, body: { error: { status: 'INVALID_ARGUMENT', message: 'bad',
        details: [{ '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError', errorCode: 'INVALID_ARGUMENT' }] } } };
    }
    throw new Error('unknown behaviour ' + what);
  };
}

const message = { title: 'New episode', body: 'Watch now', link: 'https://primeshows.org/tv/1', image: '' };

test('a campaign sends once per eligible device and logs "accepted" (not "delivered")', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}, {}, { active: false }, { permission: 'denied' }, { token: '' }]);
  const seen = [];
  svc.state.fetchHandler = fcm({}, seen);
  const res = ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all', expectedCount: 2 }, message));
  assert.strictEqual(res.status, 'completed');
  assert.strictEqual(seen.length, 2, 'inactive, no-permission and no-token devices are not sent to');
  const camp = svc.ss.getSheetByName('Notifications').rowsAsObjects()[0];
  assert.strictEqual(camp['Total Recipients'], 2);
  assert.strictEqual(camp['Success Count'], 2);
  assert.strictEqual(camp['Failure Count'], 0);
  const logs = svc.ss.getSheetByName('Notification Logs').rowsAsObjects();
  assert.deepStrictEqual(logs.map((l) => l.Status), ['accepted', 'accepted']);
  assert.strictEqual(svc.ss.getSheetByName('_Queue').getLastRow(), 1, 'queue rows removed when done');
  assert.ok(String(svc.ss.getSheetByName('Users').rowsAsObjects()[0]['Last Notification Status']).startsWith('accepted'));
});

test('the FCM message carries notification, data link, Android channel and APNs parts', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}]);
  const seen = [];
  svc.state.fetchHandler = fcm({}, seen);
  ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all' }, message, { image: 'https://img.example/x.jpg' }));
  const m = seen[0];
  assert.strictEqual(m.notification.title, 'New episode');
  assert.strictEqual(m.notification.image, 'https://img.example/x.jpg');
  assert.strictEqual(m.data.link, 'https://primeshows.org/tv/1');
  Object.values(m.data).forEach((v) => assert.strictEqual(typeof v, 'string', 'FCM data values must be strings'));
  assert.strictEqual(m.android.notification.channel_id, 'primeshows_general');
  assert.strictEqual(m.apns.payload.aps['mutable-content'], 1);
  assert.strictEqual(m.apns.fcm_options.image, 'https://img.example/x.jpg');
});

test('only UNREGISTERED marks a token inactive; INVALID_ARGUMENT is just a failure', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{ token: TOKEN('dead') }, { token: TOKEN('bad') }, {}]);
  svc.state.fetchHandler = fcm({ [TOKEN('dead')]: 'UNREGISTERED', [TOKEN('bad')]: 'INVALID_ARGUMENT' }, []);
  const res = ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all' }, message));
  assert.strictEqual(res.status, 'partially failed');
  const rows = svc.ss.getSheetByName('Users').rowsAsObjects();
  assert.strictEqual(rows[0]['Active Status'], false);
  assert.ok(rows[0]['Last Notification Status'].startsWith('UNREGISTERED'));
  assert.strictEqual(rows[1]['Active Status'], true, 'INVALID_ARGUMENT keeps the token');
  assert.ok(rows[1]['Last Notification Status'].startsWith('failed'));
  assert.strictEqual(ctx.removeInvalidTokenRows_(true), 1);
  assert.strictEqual(ctx.removeInvalidTokenRows_(false), 1);
  assert.strictEqual(svc.ss.getSheetByName('Users').rowsAsObjects().length, 2);
});

test('temporary errors are retried later, then the campaign completes', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{ token: TOKEN('flaky') }, {}]);
  const behaviour = { [TOKEN('flaky')]: 'UNAVAILABLE' };
  const seen = [];
  svc.state.fetchHandler = fcm(behaviour, seen);
  const res = ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all' }, message));
  assert.strictEqual(res.status, 'processing');
  assert.ok(svc.triggers.some((t) => t.handler === 'continueCampaigns'), 'a continuation trigger is set');
  // Retry is not due yet: nothing is sent again.
  ctx.processCampaigns_(60000);
  assert.strictEqual(seen.length, 2);
  // Make it due and let FCM recover.
  const q = svc.ss.getSheetByName('_Queue');
  q.getRange(2, 5, q.getLastRow() - 1, 1).setValues(Array(q.getLastRow() - 1).fill([D(ctx, Date.now() - 1000)]));
  delete behaviour[TOKEN('flaky')];
  ctx.processCampaigns_(60000);
  assert.strictEqual(seen.length, 3, 'only the failed device is sent again');
  const camp = svc.ss.getSheetByName('Notifications').rowsAsObjects()[0];
  assert.strictEqual(camp.Status, 'completed');
  assert.strictEqual(camp['Success Count'], 2);
});

test('a run that died mid-batch never resends those devices (no duplicates)', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}, {}, {}]);
  const seen = [];
  svc.state.fetchHandler = fcm({}, seen);
  const id = ctx.createCampaign_(Object.assign({}, message), { type: 'selected', value: '' }, null);
  // Nothing selected: empty queue → failed with zero recipients.
  ctx.processCampaigns_(60000);
  assert.strictEqual(svc.ss.getSheetByName('Notifications').rowsAsObjects()[0].Status, 'failed');

  const camp2 = ctx.createCampaign_(Object.assign({}, message), { type: 'all', value: '' }, null);
  ctx.materializeQueue_(camp2, { type: 'all', value: '' });
  const q = svc.ss.getSheetByName('_Queue');
  q.getRange(2, 3, 2, 1).setValues([['sending'], ['sending']]); // two were in flight when the run died
  ctx.processCampaigns_(60000);
  assert.strictEqual(seen.length, 1, 'only the untouched device is sent');
  const row = svc.ss.getSheetByName('Notifications').rowsAsObjects()[1];
  assert.strictEqual(row.Status, 'partially failed');
  const logs = svc.ss.getSheetByName('Notification Logs').rowsAsObjects().map((l) => l.Status).sort();
  assert.deepStrictEqual(logs, ['accepted', 'unknown', 'unknown']);
  assert.ok(id);
});

test('a first batch failing for one config reason stops the campaign', () => {
  const { ctx, svc } = load();
  const many = [];
  for (let i = 0; i < 150; i++) many.push({ token: TOKEN('x' + i) });
  seedUsers(svc, ctx, many);
  const all = {};
  many.forEach((u) => { all[u.token] = 'INVALID_ARGUMENT'; });
  const seen = [];
  svc.state.fetchHandler = fcm(all, seen);
  const res = ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all' }, message));
  assert.strictEqual(seen.length, 100, 'stopped after the first batch of 100');
  assert.strictEqual(res.status, 'failed');
});

test('cancelling stops a running campaign after its current batch', () => {
  const { ctx, svc } = load();
  const many = [];
  for (let i = 0; i < 250; i++) many.push({});
  seedUsers(svc, ctx, many);
  let batches = 0;
  const seen = [];
  const inner = fcm({}, seen);
  svc.state.fetchHandler = (url, params) => {
    const r = inner(url, params);
    if (seen.length === 100 && batches++ === 0) {
      svc.ss.getSheetByName('Notifications').getRange(2, 9).setValue('cancelled');
    }
    return r;
  };
  ctx.createCampaign_(Object.assign({}, message), { type: 'all', value: '' }, null);
  ctx.processCampaigns_(60000);
  assert.strictEqual(seen.length, 100);
  const camp = svc.ss.getSheetByName('Notifications').rowsAsObjects()[0];
  assert.strictEqual(camp.Status, 'cancelled');
  assert.strictEqual(camp['Success Count'], 100);
});

test('the lease stops two runs from sending at once', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}]);
  svc.state.fetchHandler = fcm({}, []);
  svc.props.SENDER_LEASE = String(Date.now() + 60000);
  ctx.createCampaign_(Object.assign({}, message), { type: 'all', value: '' }, null);
  assert.strictEqual(ctx.processCampaigns_(60000).busy, true);
  assert.strictEqual(svc.state.fetchLog.length, 0);
});

test('scheduled campaigns wait for their time, then send (Asia/Kolkata input)', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}]);
  const seen = [];
  svc.state.fetchHandler = fcm({}, seen);
  const later = new Date(Date.now() + 2 * 3600 * 1000 + 5.5 * 3600 * 1000);
  const local = later.toISOString().slice(0, 16);
  const res = ctx.submitNotification(Object.assign({ mode: 'schedule', targetType: 'all', scheduleAt: local }, message));
  assert.strictEqual(res.status, 'scheduled');
  assert.ok(svc.triggers.some((t) => t.handler === 'processScheduledNotifications' && t.kind === 'every5'));
  const sheet = svc.ss.getSheetByName('Notifications');
  const at = sheet.rowsAsObjects()[0]['Scheduled Date'];
  assert.ok(Math.abs(at.getTime() - (Date.now() + 2 * 3600 * 1000)) < 61000, 'IST input became the right instant');
  ctx.processScheduledNotifications({ triggerUid: 't' });
  assert.strictEqual(seen.length, 0, 'not due yet');
  sheet.getRange(2, 8).setValue(D(ctx, Date.now() - 1000));
  ctx.processScheduledNotifications({ triggerUid: 't' });
  assert.strictEqual(seen.length, 1);
  assert.strictEqual(sheet.rowsAsObjects()[0].Status, 'completed');
});

test('"selected" is frozen when scheduled; later checkbox changes do not matter', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{ select: true }, {}, {}]);
  const seen = [];
  svc.state.fetchHandler = fcm({}, seen);
  ctx.createCampaign_(Object.assign({}, message), { type: 'selected', value: '' }, D(ctx, Date.now() - 1000));
  svc.ss.getSheetByName('Users').getRange(3, 1, 2, 1).setValues([[true], [true]]);
  ctx.processCampaigns_(60000);
  assert.strictEqual(seen.length, 1);
});

test('only admins can preview, send or schedule', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}]);
  svc.state.email = 'editor@example.com';
  assert.throws(() => ctx.previewAudience({ targetType: 'all' }), /Not authorised/);
  assert.throws(() => ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all' }, message)), /Not authorised/);
  assert.throws(() => ctx.processScheduledNotifications(), /Not authorised/);
  svc.state.email = '';
  assert.throws(() => ctx.previewAudience({ targetType: 'all' }), /Not authorised/);
});

test('the confirmed count must still match when sending', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{}, {}]);
  svc.state.fetchHandler = fcm({}, []);
  assert.throws(() => ctx.submitNotification(Object.assign({ mode: 'send', targetType: 'all', expectedCount: 5 }, message)), /audience changed/);
});

test('deep links are limited to the app site and scheme', () => {
  const { ctx } = load();
  assert.strictEqual(ctx.validateLink_('https://primeshows.org/movie/1'), 'https://primeshows.org/movie/1');
  assert.strictEqual(ctx.validateLink_('https://www.primeshows.org/tv'), 'https://www.primeshows.org/tv');
  assert.strictEqual(ctx.validateLink_('primeshows://movie/1'), 'primeshows://movie/1');
  assert.strictEqual(ctx.validateLink_(''), '');
  for (const bad of ['https://primeshows.org.evil.com/x', 'https://evilprimeshows.org/', 'http://primeshows.org/',
    'javascript:alert(1)', 'https://primeshows.org/a b', 'intent://x#Intent;end']) {
    assert.throws(() => ctx.validateLink_(bad), /./, bad);
  }
  assert.throws(() => ctx.validateImage_('http://img/x.png'));
  assert.throws(() => ctx.validateNotification_({ title: '', body: 'x' }), /Title/);
  assert.throws(() => ctx.validateNotification_({ title: 'x'.repeat(121), body: 'x' }), /longer/);
});

test('app version and platform audiences', () => {
  const { ctx, svc } = load();
  seedUsers(svc, ctx, [{ version: '1.0.0' }, { version: '1.1.0' }, { platform: 'ios', version: '1.1.0' }]);
  const rows = ctx.readUsers_(svc.ss.getSheetByName('Users'));
  assert.strictEqual(ctx.audienceIndexes_({ type: 'app_version', value: '1.1.0' }, rows).length, 2);
  assert.strictEqual(ctx.audienceIndexes_({ type: 'ios', value: '' }, rows).length, 1);
  assert.strictEqual(ctx.audienceIndexes_({ type: 'android', value: '' }, rows).length, 2);
});

// ---------------------------------------------------------------------------

let failed = 0;
for (const t of tests) {
  try {
    t.fn();
    console.log('  ok   ' + t.name);
  } catch (e) {
    failed++;
    console.log('  FAIL ' + t.name + '\n       ' + (e && e.stack ? e.stack.split('\n').slice(0, 3).join('\n       ') : e));
  }
}
console.log(`\n${tests.length - failed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
