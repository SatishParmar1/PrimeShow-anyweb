/**
 * Code.gs: the "🔔 Notification Manager" menu and its entry points.
 *
 * Every action that reads tokens or sends checks requireAdmin_() first:
 * the menu shows for every editor, but only ADMIN_EMAILS can use it.
 */

function onOpen() {
  SpreadsheetApp.getUi()
    .createMenu('🔔 Notification Manager')
    .addItem('Send to All Users', 'menuSendToAll')
    .addItem('Send to Selected Users', 'menuSendToSelected')
    .addItem('Send to Individual User', 'menuSendToIndividual')
    .addItem('Send to Android Users', 'menuSendToAndroid')
    .addItem('Send to iOS Users', 'menuSendToIos')
    .addItem('Send to App Version', 'menuSendToVersion')
    .addSeparator()
    .addItem('Schedule Notification', 'menuSchedule')
    .addItem('Process Scheduled Notifications', 'processScheduledNotifications')
    .addItem('Cancel Notification…', 'cancelNotificationPrompt')
    .addSeparator()
    .addItem('Remove Invalid Tokens', 'menuRemoveInvalidTokens')
    .addItem('View Statistics', 'menuViewStatistics')
    .addItem('Initialize Dashboard', 'menuInitializeDashboard')
    .addToUi();
}

function menuSendToAll() { openSidebar_({ targetType: 'all' }); }
function menuSendToSelected() { openSidebar_({ targetType: 'selected' }); }
function menuSendToIndividual() { openSidebar_({ targetType: 'individual' }); }
function menuSendToAndroid() { openSidebar_({ targetType: 'android' }); }
function menuSendToIos() { openSidebar_({ targetType: 'ios' }); }
function menuSendToVersion() { openSidebar_({ targetType: 'app_version' }); }
function menuSchedule() { openSidebar_({ targetType: 'all', schedule: true }); }

function openSidebar_(preset) {
  requireAdmin_();
  var template = HtmlService.createTemplateFromFile('Sidebar');
  template.preset = JSON.stringify(preset);
  var html = template.evaluate().setTitle('Send notification');
  SpreadsheetApp.getUi().showSidebar(html);
}

/**
 * Initialize Dashboard: creates and styles the sheets, builds the Dashboard
 * and installs the 5-minute scheduler. The first person to run it becomes
 * the admin if ADMIN_EMAILS is empty.
 */
function menuInitializeDashboard() {
  SpreadsheetApp.getUi().alert(initializeDashboard_());
}

/** Same as the menu item, for running from the script editor (Run ▶ setup). */
function setup() {
  console.log(initializeDashboard_());
}

function initializeDashboard_() {
  var props = PropertiesService.getScriptProperties();
  if (!getProp_('ADMIN_EMAILS')) {
    var email = currentUserEmail_();
    if (!email) throw new Error('Could not read your email address; set ADMIN_EMAILS in Script Properties.');
    props.setProperty('ADMIN_EMAILS', email);
  }
  requireAdmin_();
  setupSheets_();
  buildDashboard_();
  var created = ensureSchedulerTrigger_();
  var missing = ['FIREBASE_PROJECT_ID', 'FIREBASE_WEB_API_KEY'].filter(function (k) { return !getProp_(k); });
  return 'Notification Manager is ready.\n\n' +
    '• Sheets: Users, Notifications, Notification Logs, Dashboard\n' +
    '• Scheduler: ' + (created ? 'installed (every 5 minutes, Asia/Kolkata)' : 'already installed') + '\n' +
    '• Admins: ' + getProp_('ADMIN_EMAILS') +
    (missing.length ? '\n\nStill to set in Script Properties: ' + missing.join(', ') : '');
}

function menuRemoveInvalidTokens() {
  requireAdmin_();
  var ui = SpreadsheetApp.getUi();
  var count = removeInvalidTokenRows_(true);
  if (!count) {
    ui.alert('No invalid tokens. Rows are removed when they are inactive with no token, or FCM said UNREGISTERED.');
    return;
  }
  var answer = ui.alert(
    'Remove invalid tokens',
    'Delete ' + count + ' row(s) from Users that can no longer receive notifications ' +
    '(inactive with no token, or UNREGISTERED by FCM)? This cannot be undone.',
    ui.ButtonSet.YES_NO
  );
  if (answer !== ui.Button.YES) return;
  ui.alert('Removed ' + removeInvalidTokenRows_(false) + ' row(s).');
}

function menuViewStatistics() {
  requireAdmin_();
  var s = collectStatistics_();
  var versions = Object.keys(s.versions)
    .sort(function (a, b) { return s.versions[b] - s.versions[a]; })
    .slice(0, 8)
    .map(function (v) { return '   ' + v + ': ' + s.versions[v]; })
    .join('\n');
  SpreadsheetApp.getUi().alert(
    'Statistics',
    'Installations: ' + s.total + ' (active ' + s.active + ')\n' +
    'Android: ' + s.android + '   iOS: ' + s.ios + '\n' +
    'Notifications enabled: ' + s.enabled + '   disabled: ' + s.disabled + '\n' +
    'Active in last 7 days: ' + s.active7 + '   30 days: ' + s.active30 + '\n' +
    'Invalid tokens: ' + s.invalid + '\n\n' +
    'Notifications requested: ' + s.requested + '\n' +
    'FCM accepted: ' + s.accepted + '   failed: ' + s.failed + '\n' +
    '(Accepted means FCM took the request, not that the device showed it.)\n\n' +
    'App versions (active):\n' + (versions || '   none') + '\n\n' +
    'UrlFetch calls today (approx.): ' + fetchesToday_() + ' of ' + getProp_('DAILY_FETCH_BUDGET'),
    SpreadsheetApp.getUi().ButtonSet.OK
  );
}
