/**
 * TokenManager.gs: the registration web app (doPost) and the Users sheet.
 *
 * The endpoint accepts exactly two actions, register and deactivate, for the
 * caller's own installation. It never returns tokens or other users' rows and
 * it cannot send notifications. The user ID always comes from the verified
 * Firebase ID token, never from the request.
 */

var UUID_V4 = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
var FCM_TOKEN = /^[A-Za-z0-9_\-:.]{32,4096}$/;
var APP_VERSION = /^[0-9]{1,4}(\.[0-9]{1,4}){0,3}([+\-][0-9A-Za-z.\-]{1,20})?$/;
var BUILD_NUMBER = /^[0-9]{1,9}$/;
var PERMISSIONS = ['granted', 'denied', 'not_determined', 'provisional'];
var PLATFORMS = ['android', 'ios'];

function doGet() {
  return jsonOut_({ success: false, code: 'method_not_allowed', message: 'Use POST' });
}

function doPost(e) {
  var result;
  try {
    result = handleRegistration_(e);
  } catch (err) {
    console.error('doPost failed: ' + (err && err.message));
    result = { success: false, code: 'server_error', message: 'Server error', retryable: true };
  }
  return jsonOut_(result);
}

function jsonOut_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}

function fail_(code, message, retryable) {
  return { success: false, code: code, message: message, retryable: retryable === true };
}

/** Checks the request body; returns {request} or {error}. */
function parseRegistration_(e) {
  if (!e || !e.postData || typeof e.postData.contents !== 'string') {
    return { error: fail_('invalid_request', 'Missing body') };
  }
  var raw = e.postData.contents;
  if (raw.length > CONFIG.MAX_BODY_BYTES) return { error: fail_('invalid_request', 'Body too large') };
  var body;
  try {
    body = JSON.parse(raw);
  } catch (err) {
    return { error: fail_('invalid_request', 'Body is not JSON') };
  }
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return { error: fail_('invalid_request', 'Body must be an object') };
  }
  var r = {
    schemaVersion: body.schemaVersion,
    action: body.action,
    idToken: body.idToken,
    installationId: body.installationId,
    platform: body.platform,
    fcmToken: body.fcmToken,
    appVersion: body.appVersion,
    buildNumber: body.buildNumber,
    permission: body.notificationPermission,
  };
  if (r.schemaVersion !== 1) return { error: fail_('invalid_request', 'Unsupported schemaVersion') };
  if (r.action !== 'register' && r.action !== 'deactivate') {
    return { error: fail_('invalid_request', 'Unknown action') };
  }
  if (typeof r.idToken !== 'string' || !r.idToken) return { error: fail_('unauthorized', 'Missing idToken') };
  if (typeof r.installationId !== 'string' || !UUID_V4.test(r.installationId)) {
    return { error: fail_('invalid_request', 'Invalid installationId') };
  }
  if (PLATFORMS.indexOf(r.platform) < 0) return { error: fail_('invalid_request', 'Invalid platform') };
  if (r.fcmToken !== undefined && (typeof r.fcmToken !== 'string' || !FCM_TOKEN.test(r.fcmToken))) {
    return { error: fail_('invalid_request', 'Invalid fcmToken') };
  }
  if (r.action === 'register') {
    if (r.fcmToken === undefined) return { error: fail_('invalid_request', 'Missing fcmToken') };
    if (typeof r.appVersion !== 'string' || r.appVersion.length > 32 || !APP_VERSION.test(r.appVersion)) {
      return { error: fail_('invalid_request', 'Invalid appVersion') };
    }
    if (typeof r.buildNumber !== 'string' || !BUILD_NUMBER.test(r.buildNumber)) {
      return { error: fail_('invalid_request', 'Invalid buildNumber') };
    }
    if (PERMISSIONS.indexOf(r.permission) < 0) {
      return { error: fail_('invalid_request', 'Invalid notificationPermission') };
    }
  }
  return { request: r };
}

function handleRegistration_(e) {
  if (getProp_('REGISTRATION_ENABLED') === 'false') {
    return fail_('closed', 'Registration is closed', true);
  }
  if (!allowRate_('global', CONFIG.RATE.GLOBAL_PER_MINUTE, 60)) {
    return fail_('rate_limited', 'Too many requests', true);
  }
  var parsed = parseRegistration_(e);
  if (parsed.error) return parsed.error;
  var r = parsed.request;

  if (!allowRate_('inst:' + r.installationId, CONFIG.RATE.PER_INSTALLATION_PER_HOUR, 3600)) {
    return fail_('rate_limited', 'Too many requests', true);
  }

  var uid;
  try {
    uid = verifyFirebaseIdToken_(r.idToken).uid;
  } catch (err) {
    if (err instanceof AuthError_) return fail_('unauthorized', 'Invalid ID token');
    throw err;
  }
  if (!allowRate_('uid:' + uid, CONFIG.RATE.PER_USER_PER_HOUR, 3600)) {
    return fail_('rate_limited', 'Too many requests', true);
  }

  var lock = LockService.getScriptLock();
  if (!lock.tryLock(CONFIG.LOCK_WAIT_MS)) return fail_('busy', 'Busy, try again', true);
  try {
    return r.action === 'register' ? registerInstallation_(r, uid) : deactivateInstallation_(r, uid);
  } finally {
    lock.releaseLock();
  }
}

// ---------------------------------------------------------------------------
// Users sheet
// ---------------------------------------------------------------------------

var U = {}; // column numbers, filled by usersCols_()
function usersCols_() {
  if (U.ID) return U;
  var h = CONFIG.USERS_HEADERS;
  U.SELECT = col_(h, 'Select');
  U.ID = col_(h, 'Installation ID');
  U.UID = col_(h, 'User ID');
  U.TOKEN = col_(h, 'FCM Token');
  U.PLATFORM = col_(h, 'Platform');
  U.VERSION = col_(h, 'App Version');
  U.BUILD = col_(h, 'Build Number');
  U.PERMISSION = col_(h, 'Notification Permission');
  U.REGISTERED = col_(h, 'Registered At');
  U.LAST_ACTIVE = col_(h, 'Last Active');
  U.TOKEN_UPDATED = col_(h, 'Token Updated At');
  U.ACTIVE = col_(h, 'Active Status');
  U.LAST_STATUS = col_(h, 'Last Notification Status');
  return U;
}

/** All Users rows as arrays (header excluded), read in one call. */
function readUsers_(sheet) {
  var last = sheet.getLastRow();
  if (last < 2) return [];
  return sheet.getRange(2, 1, last - 1, CONFIG.USERS_HEADERS.length).getValues();
}

function isActive_(value) {
  return value === true || value === 'TRUE' || value === 'true';
}

function registerInstallation_(r, uid) {
  var c = usersCols_();
  var sheet = getSheet_(CONFIG.SHEETS.USERS);
  var rows = readUsers_(sheet);
  var now = new Date();
  var index = -1;
  var activeForUser = 0;
  var duplicates = [];
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i];
    if (row[c.ID - 1] === r.installationId) {
      index = i;
      continue;
    }
    if (row[c.TOKEN - 1] === r.fcmToken) duplicates.push(i);
    if (row[c.UID - 1] === uid && isActive_(row[c.ACTIVE - 1])) activeForUser++;
  }

  if (index >= 0) {
    var existing = rows[index];
    var owner = existing[c.UID - 1];
    var ownsToken = existing[c.TOKEN - 1] === r.fcmToken;
    // Another user's installation: allowed only when this device proves it
    // holds the row's token (account switch on the same phone) or the owner
    // gave it up (inactive).
    if (owner && owner !== uid && !ownsToken && isActive_(existing[c.ACTIVE - 1])) {
      return fail_('installation_conflict', 'Installation belongs to another user');
    }
  } else if (activeForUser >= getIntProp_('MAX_INSTALLATIONS_PER_USER')) {
    return fail_('too_many_installations', 'Too many devices for this user');
  }

  // The same FCM token on another row is this device's stale row: retire it.
  duplicates.forEach(function (i) {
    var rowNumber = i + 2;
    sheet.getRange(rowNumber, c.TOKEN, 1, 1).setValue('');
    sheet.getRange(rowNumber, c.ACTIVE, 1, 1).setValue(false);
    sheet.getRange(rowNumber, c.LAST_STATUS, 1, 1).setValue('replaced by ' + r.installationId);
  });

  if (index >= 0) {
    var current = rows[index];
    var tokenChanged = current[c.TOKEN - 1] !== r.fcmToken;
    var updated = current.slice();
    updated[c.UID - 1] = uid;
    updated[c.TOKEN - 1] = r.fcmToken;
    updated[c.PLATFORM - 1] = r.platform;
    updated[c.VERSION - 1] = r.appVersion;
    updated[c.BUILD - 1] = r.buildNumber;
    updated[c.PERMISSION - 1] = r.permission;
    updated[c.LAST_ACTIVE - 1] = now;
    if (tokenChanged || !current[c.TOKEN_UPDATED - 1]) updated[c.TOKEN_UPDATED - 1] = now;
    if (!current[c.REGISTERED - 1]) updated[c.REGISTERED - 1] = now;
    updated[c.ACTIVE - 1] = true;
    // Columns B..L (Installation ID .. Active Status); Select and Last
    // Notification Status stay as they are.
    var from = c.ID, to = c.ACTIVE;
    sheet.getRange(index + 2, from, 1, to - from + 1).setValues([safeRow_(updated.slice(from - 1, to))]);
    return { success: true, code: 'ok', message: 'Token synchronized' };
  }

  var fresh = [];
  fresh[c.SELECT - 1] = false;
  fresh[c.ID - 1] = r.installationId;
  fresh[c.UID - 1] = uid;
  fresh[c.TOKEN - 1] = r.fcmToken;
  fresh[c.PLATFORM - 1] = r.platform;
  fresh[c.VERSION - 1] = r.appVersion;
  fresh[c.BUILD - 1] = r.buildNumber;
  fresh[c.PERMISSION - 1] = r.permission;
  fresh[c.REGISTERED - 1] = now;
  fresh[c.LAST_ACTIVE - 1] = now;
  fresh[c.TOKEN_UPDATED - 1] = now;
  fresh[c.ACTIVE - 1] = true;
  fresh[c.LAST_STATUS - 1] = '';
  sheet.appendRow(safeRow_(fresh));
  sheet.getRange(sheet.getLastRow(), c.SELECT).insertCheckboxes();
  return { success: true, code: 'ok', message: 'Token synchronized' };
}

function deactivateInstallation_(r, uid) {
  var c = usersCols_();
  var sheet = getSheet_(CONFIG.SHEETS.USERS);
  var rows = readUsers_(sheet);
  for (var i = 0; i < rows.length; i++) {
    if (rows[i][c.ID - 1] !== r.installationId) continue;
    if (rows[i][c.UID - 1] !== uid) {
      // Already moved to another user (or never this user's): leave it.
      return fail_('forbidden', 'Installation belongs to another user');
    }
    var rowNumber = i + 2;
    // The token is cleared: an opted-out device keeps no token in the sheet.
    sheet.getRange(rowNumber, c.TOKEN, 1, 1).setValue('');
    sheet.getRange(rowNumber, c.LAST_ACTIVE, 1, 1).setValue(new Date());
    sheet.getRange(rowNumber, c.ACTIVE, 1, 1).setValue(false);
    return { success: true, code: 'ok', message: 'Token deactivated' };
  }
  return fail_('not_found', 'Unknown installation');
}

// ---------------------------------------------------------------------------
// Maintenance
// ---------------------------------------------------------------------------

/**
 * Deletes rows that can never receive a notification again: inactive with no
 * token, or marked UNREGISTERED by FCM. Returns how many were removed.
 * Rewrites the sheet in one pass, under the script lock.
 */
function removeInvalidTokenRows_(dryRun) {
  var c = usersCols_();
  var sheet = getSheet_(CONFIG.SHEETS.USERS);
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(30 * 1000)) throw new Error('Busy, try again in a minute.');
  try {
    var rows = readUsers_(sheet);
    var keep = rows.filter(function (row) { return !isInvalidRow_(row, c); });
    var removed = rows.length - keep.length;
    if (dryRun || removed === 0) return removed;
    var width = CONFIG.USERS_HEADERS.length;
    sheet.getRange(2, 1, rows.length, width).clearContent();
    if (keep.length) sheet.getRange(2, 1, keep.length, width).setValues(keep);
    return removed;
  } finally {
    lock.releaseLock();
  }
}

function isInvalidRow_(row, c) {
  if (isActive_(row[c.ACTIVE - 1])) return false;
  return !row[c.TOKEN - 1] || /^UNREGISTERED/.test(String(row[c.LAST_STATUS - 1]));
}
