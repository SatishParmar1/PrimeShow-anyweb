/**
 * Config.gs: sheet layout, limits and Script Properties.
 *
 * Secrets and project settings live in Script Properties (Project Settings >
 * Script properties), never in cells or in git. See README.md for the list.
 */

var CONFIG = Object.freeze({
  TIMEZONE: 'Asia/Kolkata',

  SHEETS: Object.freeze({
    USERS: 'Users',
    NOTIFICATIONS: 'Notifications',
    LOGS: 'Notification Logs',
    DASHBOARD: 'Dashboard',
    QUEUE: '_Queue',
  }),

  USERS_HEADERS: [
    'Select', 'Installation ID', 'User ID', 'FCM Token', 'Platform',
    'App Version', 'Build Number', 'Notification Permission', 'Registered At',
    'Last Active', 'Token Updated At', 'Active Status', 'Last Notification Status',
  ],
  NOTIFICATIONS_HEADERS: [
    'Notification ID', 'Title', 'Body', 'Image URL', 'Deep Link', 'Target Type',
    'Target Value', 'Scheduled Date', 'Status', 'Total Recipients',
    'Success Count', 'Failure Count', 'Created At', 'Sent At',
  ],
  LOGS_HEADERS: [
    'Notification ID', 'Installation ID', 'User ID', 'Platform', 'Status',
    'Error Message', 'Timestamp',
  ],
  // One row per recipient of a campaign while it is being sent. Holds no
  // tokens: they are read from Users at send time.
  QUEUE_HEADERS: ['Notification ID', 'Installation ID', 'State', 'Attempts', 'Not Before'],

  // Notification statuses (Notifications > Status).
  STATUS: Object.freeze({
    SCHEDULED: 'scheduled',
    PROCESSING: 'processing',
    COMPLETED: 'completed',
    PARTIAL: 'partially failed',
    FAILED: 'failed',
    CANCELLED: 'cancelled',
  }),

  // Target types (Notifications > Target Type).
  TARGETS: ['all', 'selected', 'individual', 'android', 'ios', 'app_version', 'test'],

  // Queue states. "sending" left behind by a crash is never sent again
  // (it may already have reached FCM): it becomes "unknown".
  QUEUE_STATE: Object.freeze({
    PENDING: 'pending',
    SENDING: 'sending',
    RETRY: 'retry',
    ACCEPTED: 'accepted',
    FAILED: 'failed',
    UNREGISTERED: 'unregistered',
    SKIPPED: 'skipped',
    UNKNOWN: 'unknown',
    CANCELLED: 'cancelled',
  }),

  // Sending.
  FCM_BATCH_SIZE: 100,          // requests per UrlFetchApp.fetchAll
  RUN_BUDGET_MS: 4.5 * 60 * 1000, // stop well before the 6-minute limit
  MAX_SEND_ATTEMPTS: 4,
  RETRY_DELAYS_S: [15, 60, 300, 900],
  LEASE_MS: 6 * 60 * 1000,       // one sender at a time; expires if a run dies

  // Registration endpoint.
  MAX_BODY_BYTES: 8 * 1024,
  LOCK_WAIT_MS: 10 * 1000,
  RATE: Object.freeze({
    GLOBAL_PER_MINUTE: 600,
    PER_INSTALLATION_PER_HOUR: 20,
    PER_USER_PER_HOUR: 60,
  }),

  // Payload limits (FCM caps a message at 4096 bytes).
  MAX_TITLE: 120,
  MAX_BODY: 1000,
  MAX_URL: 1024,

  LOG_RETENTION_DAYS: 90,
});

/** Script Properties and their defaults. */
var PROP_DEFAULTS = Object.freeze({
  FIREBASE_PROJECT_ID: '',        // required, e.g. "primeshows-12345"
  FIREBASE_WEB_API_KEY: '',       // required for ID_TOKEN_VERIFY=lookup
  ID_TOKEN_VERIFY: 'lookup',      // "lookup" (Identity Toolkit) or "local" (RS256 in script)
  ADMIN_EMAILS: '',               // comma-separated; set to the first user who runs setup
  FCM_AUTH_MODE: 'script',        // "script" (ScriptApp.getOAuthToken) or "service_account"
  SERVICE_ACCOUNT_EMAIL: '',      // only for FCM_AUTH_MODE=service_account
  SERVICE_ACCOUNT_PRIVATE_KEY: '',// only for FCM_AUTH_MODE=service_account
  ANDROID_CHANNEL_ID: 'primeshows_general',
  ALLOWED_LINK_HOSTS: 'primeshows.org',
  APP_LINK_SCHEME: 'primeshows',
  TEST_INSTALLATION_ID: '',       // default target of "Send Test"
  MAX_INSTALLATIONS_PER_USER: '10',
  DAILY_FETCH_BUDGET: '18000',    // stay under the UrlFetch daily quota (20k consumer)
  REGISTRATION_ENABLED: 'true',   // "false" closes the endpoint
});

function getProp_(key) {
  var value = PropertiesService.getScriptProperties().getProperty(key);
  if (value === null || value === undefined || value === '') {
    return Object.prototype.hasOwnProperty.call(PROP_DEFAULTS, key) ? PROP_DEFAULTS[key] : '';
  }
  return value;
}

function requireProp_(key) {
  var value = getProp_(key);
  if (!value) throw new Error('Script property ' + key + ' is not set. See README.md.');
  return value;
}

function getIntProp_(key) {
  var n = parseInt(getProp_(key), 10);
  return isNaN(n) ? parseInt(PROP_DEFAULTS[key], 10) : n;
}

function getSpreadsheet_() {
  return SpreadsheetApp.getActiveSpreadsheet();
}

function getSheet_(name) {
  var sheet = getSpreadsheet_().getSheetByName(name);
  if (!sheet) throw new Error('Sheet "' + name + '" is missing. Run 🔔 Notification Manager > Initialize Dashboard.');
  return sheet;
}

/** 1-based column number of a header. */
function col_(headers, name) {
  var i = headers.indexOf(name);
  if (i < 0) throw new Error('Unknown column ' + name);
  return i + 1;
}
