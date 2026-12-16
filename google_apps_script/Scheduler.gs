/**
 * Scheduler.gs: time-driven triggers (Asia/Kolkata), the sender lease and
 * cancelling.
 *
 * - processScheduledNotifications runs every 5 minutes: starts scheduled
 *   campaigns that are due and continues ones in progress.
 * - continueCampaigns is a one-off trigger a minute later, created when a
 *   run stops at its time budget with work left.
 * - The lease (Script property SENDER_LEASE) lets only one run send at a
 *   time; it expires on its own if a run dies.
 *
 * Triggers run as the admin who created them, with that admin's
 * authorisation; their ScriptApp.getOAuthToken() is what FCM sees.
 */

var LEASE_KEY = 'SENDER_LEASE';

function acquireLease_() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(CONFIG.LOCK_WAIT_MS)) return false;
  try {
    var props = PropertiesService.getScriptProperties();
    var current = parseInt(props.getProperty(LEASE_KEY) || '0', 10);
    if (current > Date.now()) return false;
    props.setProperty(LEASE_KEY, String(Date.now() + CONFIG.LEASE_MS));
    return true;
  } finally {
    lock.releaseLock();
  }
}

function releaseLease_() {
  PropertiesService.getScriptProperties().deleteProperty(LEASE_KEY);
}

/** Trigger and menu entry: send what is due. */
function processScheduledNotifications(e) {
  var fromTrigger = !!(e && e.triggerUid);
  if (!fromTrigger) requireAdmin_();
  var run = processCampaigns_(CONFIG.RUN_BUDGET_MS);
  if (run.moreWork) ensureContinuationTrigger_();
  pruneLogsDaily_();
  if (!fromTrigger) {
    var ui = SpreadsheetApp.getUi();
    if (run.busy) {
      ui.alert('Another run is sending right now. It will finish the work; try again in a few minutes.');
    } else if (!run.processed.length) {
      ui.alert('Nothing is due. Scheduled notifications are sent automatically every 5 minutes.');
    } else {
      ui.alert(run.processed.map(function (p) { return p.id + ': ' + p.status; }).join('\n') +
        (run.moreWork ? '\n\nWork remains; it continues in the background.' : ''));
    }
  }
  return run;
}

/** One-off continuation trigger. */
function continueCampaigns(e) {
  deleteTriggers_('continueCampaigns');
  processScheduledNotifications(e || { triggerUid: 'continuation' });
}

function triggersFor_(handler) {
  return ScriptApp.getProjectTriggers().filter(function (t) {
    return t.getHandlerFunction() === handler;
  });
}

function deleteTriggers_(handler) {
  triggersFor_(handler).forEach(function (t) { ScriptApp.deleteTrigger(t); });
}

function ensureSchedulerTrigger_() {
  if (triggersFor_('processScheduledNotifications').length) return false;
  ScriptApp.newTrigger('processScheduledNotifications')
    .timeBased()
    .everyMinutes(5)
    .inTimezone(CONFIG.TIMEZONE)
    .create();
  return true;
}

function ensureContinuationTrigger_() {
  if (triggersFor_('continueCampaigns').length) return;
  ScriptApp.newTrigger('continueCampaigns').timeBased().after(60 * 1000).create();
}

/** Menu: cancel a scheduled or running notification by ID. */
function cancelNotificationPrompt() {
  requireAdmin_();
  var ui = SpreadsheetApp.getUi();
  var answer = ui.prompt('Cancel notification', 'Notification ID (e.g. N20261215-101500-ABCD):', ui.ButtonSet.OK_CANCEL);
  if (answer.getSelectedButton() !== ui.Button.OK) return;
  ui.alert(cancelNotification(answer.getResponseText().trim()));
}

/**
 * Cancels a scheduled or processing campaign. A running campaign stops after
 * its current batch; what was already accepted by FCM can't be recalled.
 */
function cancelNotification(id) {
  requireAdmin_();
  var camp = readCampaigns_().filter(function (x) { return x.id === id; })[0];
  if (!camp) return 'No notification with ID ' + id + '.';
  if (camp.status !== CONFIG.STATUS.SCHEDULED && camp.status !== CONFIG.STATUS.PROCESSING) {
    return 'Notification ' + id + ' is ' + camp.status + ' and can no longer be cancelled.';
  }
  setCampaignCells_(camp.rowNumber, { STATUS: CONFIG.STATUS.CANCELLED });
  if (camp.status === CONFIG.STATUS.SCHEDULED) {
    var block = queueBlock_(id);
    if (block) getSheet_(CONFIG.SHEETS.QUEUE).deleteRows(block.start, block.values.length);
    setCampaignCells_(camp.rowNumber, { SENT_AT: '' });
  }
  return 'Notification ' + id + ' cancelled.';
}

/** Deletes log rows older than LOG_RETENTION_DAYS, at most once a day. */
function pruneLogsDaily_() {
  var props = PropertiesService.getScriptProperties();
  var today = Utilities.formatDate(new Date(), CONFIG.TIMEZONE, 'yyyyMMdd');
  if (props.getProperty('LAST_LOG_PRUNE') === today) return;
  props.setProperty('LAST_LOG_PRUNE', today);
  var sheet = getSheet_(CONFIG.SHEETS.LOGS);
  var last = sheet.getLastRow();
  if (last < 2) return;
  var cutoff = Date.now() - CONFIG.LOG_RETENTION_DAYS * 24 * 3600 * 1000;
  var stamps = sheet.getRange(2, CONFIG.LOGS_HEADERS.length, last - 1, 1).getValues();
  var old = 0;
  // Logs are appended in time order, so old rows are at the top.
  while (old < stamps.length && stamps[old][0] instanceof Date && stamps[old][0].getTime() < cutoff) old++;
  if (old > 0) sheet.deleteRows(2, old);
}
