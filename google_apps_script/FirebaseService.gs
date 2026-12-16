/**
 * FirebaseService.gs: FCM HTTP v1 (never the legacy API).
 *
 * POST https://fcm.googleapis.com/v1/projects/PROJECT_ID/messages:send
 * Scope: https://www.googleapis.com/auth/firebase.messaging
 *
 * Access tokens (Script property FCM_AUTH_MODE):
 *   script (default): ScriptApp.getOAuthToken() of the admin who runs the
 *     script (or installed the trigger). Needs the script linked to the
 *     Firebase project's Google Cloud project, the FCM API enabled there and
 *     the admin granted "Firebase Cloud Messaging API Admin"
 *     (roles/firebasecloudmessaging.admin). No key is stored anywhere.
 *   service_account: a JWT signed with a service account key kept in Script
 *     Properties. Use only if the first option is not possible.
 *
 * "accepted" below means FCM accepted the request and returned a message ID.
 * It does not mean the device received or showed it: FCM delivers later, and
 * delivery is reported in the Firebase console (Messaging > Reports), not here.
 */

var FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

function fcmEndpoint_() {
  return 'https://fcm.googleapis.com/v1/projects/' +
    encodeURIComponent(requireProp_('FIREBASE_PROJECT_ID')) + '/messages:send';
}

function getFcmAccessToken_(forceRefresh) {
  if (getProp_('FCM_AUTH_MODE') !== 'service_account') return ScriptApp.getOAuthToken();
  var cache = CacheService.getScriptCache();
  if (!forceRefresh) {
    var cached = cache.get('fcm_sa_token');
    if (cached) return cached;
  }
  var email = requireProp_('SERVICE_ACCOUNT_EMAIL');
  var key = pemPrivateKey_(requireProp_('SERVICE_ACCOUNT_PRIVATE_KEY'));
  var now = Math.floor(Date.now() / 1000);
  var enc = function (obj) {
    return Utilities.base64EncodeWebSafe(JSON.stringify(obj)).replace(/=+$/, '');
  };
  var input = enc({ alg: 'RS256', typ: 'JWT' }) + '.' + enc({
    iss: email,
    scope: FCM_SCOPE,
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  });
  var signature = Utilities.base64EncodeWebSafe(Utilities.computeRsaSha256Signature(input, key)).replace(/=+$/, '');
  var response = UrlFetchApp.fetch('https://oauth2.googleapis.com/token', {
    method: 'post',
    payload: {
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: input + '.' + signature,
    },
    muteHttpExceptions: true,
  });
  countFetches_(1);
  if (response.getResponseCode() !== 200) {
    throw new Error('Service account token request failed (HTTP ' + response.getResponseCode() + ')');
  }
  var token = JSON.parse(response.getContentText()).access_token;
  cache.put('fcm_sa_token', token, 50 * 60);
  return token;
}

/**
 * The FCM message for one device. Notification + data payload, so the
 * system shows it in the background and the app gets `link` when tapped.
 */
function buildFcmMessage_(token, notification) {
  var data = {
    notification_id: String(notification.id),
    title: notification.title,
    body: notification.body,
  };
  if (notification.link) data.link = notification.link;
  var message = {
    token: token,
    notification: { title: notification.title, body: notification.body },
    data: data,
    android: {
      priority: 'NORMAL',
      ttl: '86400s',
      notification: { channel_id: getProp_('ANDROID_CHANNEL_ID') },
    },
    apns: {
      headers: { 'apns-priority': '10', 'apns-expiration': String(Math.floor(Date.now() / 1000) + 86400) },
      payload: { aps: { sound: 'default' } },
    },
  };
  if (notification.image) {
    message.notification.image = notification.image;
    message.android.notification.image = notification.image;
    // iOS shows images only with a Notification Service Extension (SETUP.md).
    message.apns.payload.aps['mutable-content'] = 1;
    message.apns.fcm_options = { image: notification.image };
  }
  return { message: message };
}

/**
 * Sends one FCM request per item with UrlFetchApp.fetchAll. Each item is
 * {token, ...}. Returns one result per item:
 *   {outcome: 'accepted'|'retry'|'unregistered'|'failed', code, message, retryAfter}
 */
function sendFcmBatch_(items, notification) {
  if (!items.length) return [];
  var url = fcmEndpoint_();
  var accessToken = getFcmAccessToken_(false);
  var build = function (token) {
    return items.map(function (item) {
      return {
        url: url,
        method: 'post',
        contentType: 'application/json',
        headers: { Authorization: 'Bearer ' + token },
        payload: JSON.stringify(buildFcmMessage_(item.token, notification)),
        muteHttpExceptions: true,
      };
    });
  };
  var responses = UrlFetchApp.fetchAll(build(accessToken));
  countFetches_(items.length);
  var results = responses.map(classifyFcmResponse_);

  // An expired access token fails the whole batch with 401: refresh once.
  if (results.every(function (r) { return r.code === 'UNAUTHENTICATED'; })) {
    responses = UrlFetchApp.fetchAll(build(getFcmAccessToken_(true)));
    countFetches_(items.length);
    results = responses.map(classifyFcmResponse_);
  }
  return results;
}

/** Reads one FCM HTTP v1 response. */
function classifyFcmResponse_(response) {
  var status = response.getResponseCode();
  var body = {};
  try {
    body = JSON.parse(response.getContentText() || '{}');
  } catch (e) {
    body = {};
  }
  if (status === 200 && body.name) return { outcome: 'accepted', code: 'OK', message: body.name };

  var err = body.error || {};
  var code = err.status || ('HTTP_' + status);
  (err.details || []).forEach(function (d) {
    if (d && d['@type'] === 'type.googleapis.com/google.firebase.fcm.v1.FcmError' && d.errorCode) {
      code = d.errorCode;
    }
  });
  var message = String(err.message || '').slice(0, 300);
  var retryAfter = 0;
  var headers = response.getHeaders ? response.getHeaders() : {};
  var ra = headers['Retry-After'] || headers['retry-after'];
  if (ra && /^\d+$/.test(String(ra))) retryAfter = parseInt(ra, 10);

  // Only a confirmed UNREGISTERED marks a token dead (FCM's ErrorCode docs);
  // INVALID_ARGUMENT can be the payload's fault, so it is just a failure.
  if (code === 'UNREGISTERED') return { outcome: 'unregistered', code: code, message: message };
  if (status === 429 || code === 'QUOTA_EXCEEDED') {
    return { outcome: 'retry', code: code, message: message, retryAfter: retryAfter || 60 };
  }
  if (status >= 500 || code === 'UNAVAILABLE' || code === 'INTERNAL') {
    return { outcome: 'retry', code: code, message: message, retryAfter: retryAfter };
  }
  if (status === 401) return { outcome: 'failed', code: 'UNAUTHENTICATED', message: message };
  return { outcome: 'failed', code: code, message: message };
}

/**
 * The service account key as PEM. Accepts the "private_key" value from the
 * JSON key file (with literal \n), a full PEM, or only its base64 body.
 */
function pemPrivateKey_(raw) {
  var key = String(raw).trim().replace(/^"|"$/g, '').replace(/\\n/g, '\n');
  if (key.indexOf('-----BEGIN') >= 0) return key;
  var body = key.replace(/\s+/g, '');
  var lines = body.match(/.{1,64}/g) || [];
  return '-----BEGIN PRIVATE KEY-----\n' + lines.join('\n') + '\n-----END PRIVATE KEY-----\n';
}
