/**
 * Security.gs: admin checks, input sanitising, throttling and Firebase ID
 * token verification.
 *
 * ID tokens are checked as Firebase documents for third-party libraries
 * (https://firebase.google.com/docs/auth/admin/verify-id-tokens): alg RS256,
 * a known kid, exp in the future, iat and auth_time in the past, aud = project
 * ID, iss = https://securetoken.google.com/<project ID>, sub = the user ID.
 * The signature is checked in one of two ways (Script property ID_TOKEN_VERIFY):
 *
 *   lookup (default): Google's Identity Toolkit accounts:lookup verifies the
 *     token and returns the user. One UrlFetch per new token; the result is
 *     cached until the token expires.
 *   local: RS256 is verified here against Google's published certificates.
 *     Needs BigInt in the V8 runtime (not documented by Apps Script, so it is
 *     detected at run time and "lookup" is used if it is missing).
 */

// ---------------------------------------------------------------------------
// Admins
// ---------------------------------------------------------------------------

/** Emails allowed to send, from Script property ADMIN_EMAILS. */
function adminEmails_() {
  return getProp_('ADMIN_EMAILS')
    .split(',')
    .map(function (s) { return s.trim().toLowerCase(); })
    .filter(function (s) { return s; });
}

function currentUserEmail_() {
  var email = '';
  try {
    email = Session.getActiveUser().getEmail() || '';
  } catch (e) {
    email = '';
  }
  return email.toLowerCase();
}

/** Throws unless the person running this is a listed admin. */
function requireAdmin_() {
  var email = currentUserEmail_();
  if (!email || adminEmails_().indexOf(email) < 0) {
    throw new Error('Not authorised: only the admins in Script property ADMIN_EMAILS can do this.');
  }
  return email;
}

function isAdmin_() {
  try {
    requireAdmin_();
    return true;
  } catch (e) {
    return false;
  }
}

// ---------------------------------------------------------------------------
// Cell values
// ---------------------------------------------------------------------------

/**
 * Makes a value safe to write to a cell: text that Sheets would read as a
 * formula (= + - @, or a leading tab/CR) gets a leading apostrophe, which
 * Sheets shows as plain text and leaves out of getValues().
 */
function safeCell_(value) {
  if (value === null || value === undefined) return '';
  if (typeof value !== 'string') return value;
  var text = value.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, '');
  return /^[=+\-@\t\r]/.test(text) ? "'" + text : text;
}

function safeRow_(row) {
  return row.map(safeCell_);
}

// ---------------------------------------------------------------------------
// Throttling (CacheService counters; approximate, which is enough to stop floods)
// ---------------------------------------------------------------------------

/**
 * Counts one hit for key in the current window; false once over limit.
 * CacheService has no atomic increment, so bursts can pass a few extra.
 */
function allowRate_(key, limit, windowSeconds) {
  var cache = CacheService.getScriptCache();
  var bucket = Math.floor(Date.now() / 1000 / windowSeconds);
  var cacheKey = 'rl:' + key + ':' + bucket;
  var count = parseInt(cache.get(cacheKey) || '0', 10) + 1;
  cache.put(cacheKey, String(count), windowSeconds + 5);
  return count <= limit;
}

// ---------------------------------------------------------------------------
// Firebase ID tokens
// ---------------------------------------------------------------------------

var SECURETOKEN_CERTS_URL =
  'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';
var CLOCK_SKEW_S = 300;

/** Thrown for any token that must not be accepted. */
function AuthError_(message) {
  this.name = 'AuthError';
  this.message = message;
}
AuthError_.prototype = Object.create(Error.prototype);

function b64UrlToBytes_(text) {
  var s = String(text).replace(/-/g, '+').replace(/_/g, '/');
  while (s.length % 4) s += '=';
  return Utilities.base64Decode(s);
}

function bytesToString_(bytes) {
  return Utilities.newBlob(bytes).getDataAsString('UTF-8');
}

function sha256Hex_(text) {
  var digest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, text, Utilities.Charset.UTF_8);
  return digest.map(function (b) { return ((b & 0xff) + 0x100).toString(16).slice(1); }).join('');
}

/**
 * Verifies a Firebase ID token and returns {uid, claims}. Throws AuthError_
 * when it is not valid for this project.
 */
function verifyFirebaseIdToken_(idToken) {
  var projectId = requireProp_('FIREBASE_PROJECT_ID');
  if (typeof idToken !== 'string' || idToken.length < 100 || idToken.length > 4096) {
    throw new AuthError_('malformed token');
  }
  var parts = idToken.split('.');
  if (parts.length !== 3 || !/^[A-Za-z0-9_\-]+$/.test(parts.join(''))) {
    throw new AuthError_('malformed token');
  }
  var header, claims;
  try {
    header = JSON.parse(bytesToString_(b64UrlToBytes_(parts[0])));
    claims = JSON.parse(bytesToString_(b64UrlToBytes_(parts[1])));
  } catch (e) {
    throw new AuthError_('malformed token');
  }
  checkClaims_(header, claims, projectId, Math.floor(Date.now() / 1000));

  // A token already verified is not verified again until it expires.
  var cache = CacheService.getScriptCache();
  var cacheKey = 'idt:' + sha256Hex_(idToken);
  if (cache.get(cacheKey) === claims.sub) return { uid: claims.sub, claims: claims };

  var mode = getProp_('ID_TOKEN_VERIFY');
  if (mode === 'local' && typeof BigInt === 'function') {
    verifySignatureLocally_(parts, header.kid);
  } else {
    verifyWithIdentityToolkit_(idToken, claims.sub);
  }
  var ttl = Math.min(claims.exp - Math.floor(Date.now() / 1000), 3600) - 30;
  if (ttl > 0) cache.put(cacheKey, claims.sub, ttl);
  return { uid: claims.sub, claims: claims };
}

function checkClaims_(header, claims, projectId, now) {
  if (!header || header.alg !== 'RS256') throw new AuthError_('bad alg');
  if (typeof header.kid !== 'string' || !header.kid) throw new AuthError_('no kid');
  if (!claims || typeof claims !== 'object') throw new AuthError_('no claims');
  if (claims.aud !== projectId) throw new AuthError_('bad aud');
  if (claims.iss !== 'https://securetoken.google.com/' + projectId) throw new AuthError_('bad iss');
  if (typeof claims.sub !== 'string' || !claims.sub || claims.sub.length > 128) {
    throw new AuthError_('bad sub');
  }
  if (typeof claims.exp !== 'number' || claims.exp <= now) throw new AuthError_('expired');
  if (typeof claims.iat !== 'number' || claims.iat > now + CLOCK_SKEW_S) throw new AuthError_('bad iat');
  if (typeof claims.auth_time !== 'number' || claims.auth_time > now + CLOCK_SKEW_S) {
    throw new AuthError_('bad auth_time');
  }
}

/** Google checks the signature and expiry and returns the account. */
function verifyWithIdentityToolkit_(idToken, expectedUid) {
  var apiKey = requireProp_('FIREBASE_WEB_API_KEY');
  var response = UrlFetchApp.fetch(
    'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + encodeURIComponent(apiKey),
    {
      method: 'post',
      contentType: 'application/json',
      payload: JSON.stringify({ idToken: idToken }),
      muteHttpExceptions: true,
    }
  );
  countFetches_(1);
  var code = response.getResponseCode();
  if (code === 400) throw new AuthError_('rejected by Identity Toolkit');
  if (code !== 200) throw new Error('Identity Toolkit HTTP ' + code);
  var body = JSON.parse(response.getContentText());
  var user = body && body.users && body.users[0];
  if (!user || user.localId !== expectedUid) throw new AuthError_('user mismatch');
  if (user.disabled === true) throw new AuthError_('user disabled');
}

// ---- Local RS256 verification -------------------------------------------------

/** Google's signing certificates as {kid: {n, e}} (BigInt), cached per max-age. */
function securetokenKeys_() {
  var cache = CacheService.getScriptCache();
  var cached = cache.get('securetoken_certs');
  var certs;
  if (cached) {
    certs = JSON.parse(cached);
  } else {
    var response = UrlFetchApp.fetch(SECURETOKEN_CERTS_URL, { muteHttpExceptions: true });
    countFetches_(1);
    if (response.getResponseCode() !== 200) throw new Error('Could not fetch Google certificates');
    certs = JSON.parse(response.getContentText());
    var headers = response.getHeaders();
    var cc = headers['Cache-Control'] || headers['cache-control'] || '';
    var m = /max-age=(\d+)/.exec(cc);
    var maxAge = Math.min(m ? parseInt(m[1], 10) : 3600, 21600);
    if (maxAge > 60) cache.put('securetoken_certs', JSON.stringify(certs), maxAge - 30);
  }
  return certs;
}

function verifySignatureLocally_(parts, kid) {
  var pem = securetokenKeys_()[kid];
  if (!pem) throw new AuthError_('unknown kid');
  var key = rsaPublicKeyFromCertificate_(pem);
  var signature = toUnsigned_(b64UrlToBytes_(parts[2]));
  if (!rsaSha256Verify_(parts[0] + '.' + parts[1], signature, key)) {
    throw new AuthError_('bad signature');
  }
}

function toUnsigned_(bytes) {
  return bytes.map(function (b) { return b & 0xff; });
}

/** Reads the RSA modulus and exponent out of an X.509 certificate (PEM). */
function rsaPublicKeyFromCertificate_(pem) {
  var b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  var der = toUnsigned_(Utilities.base64Decode(b64));
  // rsaEncryption OID 1.2.840.113549.1.1.1
  var oid = [0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01];
  var at = indexOfBytes_(der, oid);
  if (at < 0) throw new AuthError_('not an RSA certificate');
  var p = at + oid.length;
  if (der[p] === 0x05 && der[p + 1] === 0x00) p += 2; // NULL parameters
  var bitString = readTlv_(der, p);
  if (bitString.tag !== 0x03) throw new AuthError_('bad key');
  var seq = readTlv_(der, bitString.start + 1); // skip "unused bits" byte
  if (seq.tag !== 0x30) throw new AuthError_('bad key');
  var n = readTlv_(der, seq.start);
  var e = readTlv_(der, n.end);
  if (n.tag !== 0x02 || e.tag !== 0x02) throw new AuthError_('bad key');
  return {
    n: bytesToBigInt_(der.slice(n.start, n.end)),
    e: bytesToBigInt_(der.slice(e.start, e.end)),
    size: stripLeadingZeros_(der.slice(n.start, n.end)).length,
  };
}

function indexOfBytes_(haystack, needle) {
  outer: for (var i = 0; i <= haystack.length - needle.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] !== needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}

/** DER tag-length-value at offset p: {tag, start, end} of the value. */
function readTlv_(der, p) {
  var tag = der[p];
  var len = der[p + 1];
  var start = p + 2;
  if (len & 0x80) {
    var count = len & 0x7f;
    if (count < 1 || count > 4) throw new AuthError_('bad length');
    len = 0;
    for (var i = 0; i < count; i++) len = len * 256 + der[start + i];
    start += count;
  }
  if (start + len > der.length) throw new AuthError_('truncated');
  return { tag: tag, start: start, end: start + len };
}

function stripLeadingZeros_(bytes) {
  var i = 0;
  while (i < bytes.length - 1 && bytes[i] === 0) i++;
  return bytes.slice(i);
}

function bytesToBigInt_(bytes) {
  var hex = bytes.map(function (b) { return (b + 0x100).toString(16).slice(1); }).join('');
  return BigInt('0x' + (hex || '0'));
}

function modPow_(base, exp, mod) {
  var result = BigInt(1);
  var b = base % mod;
  var e = exp;
  var zero = BigInt(0), one = BigInt(1), two = BigInt(2);
  while (e > zero) {
    if (e % two === one) result = (result * b) % mod;
    e = e / two;
    b = (b * b) % mod;
  }
  return result;
}

/** RSASSA-PKCS1-v1_5 with SHA-256. */
function rsaSha256Verify_(signedText, signatureBytes, key) {
  if (signatureBytes.length !== key.size) return false;
  var m = modPow_(bytesToBigInt_(signatureBytes), key.e, key.n);
  var hex = m.toString(16);
  while (hex.length < key.size * 2) hex = '0' + hex;
  var digest = toUnsigned_(
    Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, signedText, Utilities.Charset.UTF_8)
  );
  var digestInfo = '3031300d060960864801650304020105000420' +
    digest.map(function (b) { return (b + 0x100).toString(16).slice(1); }).join('');
  var padLength = key.size - 3 - digestInfo.length / 2;
  if (padLength < 8) return false;
  var expected = '0001' + new Array(padLength + 1).join('ff') + '00' + digestInfo;
  return constantTimeEquals_(hex, expected);
}

function constantTimeEquals_(a, b) {
  if (a.length !== b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

// ---------------------------------------------------------------------------
// UrlFetch budget (the daily quota is shared by registration checks and sends)
// ---------------------------------------------------------------------------

function fetchCountKey_() {
  return 'FETCH_COUNT_' + Utilities.formatDate(new Date(), CONFIG.TIMEZONE, 'yyyyMMdd');
}

function countFetches_(n) {
  var cache = CacheService.getScriptCache();
  var key = fetchCountKey_();
  var count = parseInt(cache.get(key) || '0', 10) + n;
  cache.put(key, String(count), 21600); // cache maximum; a soft budget
  return count;
}

function fetchesToday_() {
  return parseInt(CacheService.getScriptCache().get(fetchCountKey_()) || '0', 10);
}
