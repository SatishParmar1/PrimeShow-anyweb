/**
 * NotificationManager.gs: audiences, campaigns and the resumable sender.
 *
 * A campaign is one row in Notifications. When it starts, its recipients are
 * written once to the hidden _Queue sheet (installation IDs only), then sent
 * in batches. Every recipient is tried at most once per attempt; a run that
 * stops mid-batch leaves "sending" rows, which are never sent again (FCM may
 * already have them) and are counted as "unknown". So a campaign can resume
 * after the 6-minute limit or a crash without sending anyone a duplicate.
 */

// ---------------------------------------------------------------------------
// Validation
// ---------------------------------------------------------------------------

function cleanText_(value, max, label) {
  var text = String(value === undefined || value === null ? '' : value)
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
    .trim();
  if (text.length > max) throw new Error(label + ' is longer than ' + max + ' characters.');
  return text;
}

/** Links a notification may open: the app's own site and scheme only. */
function validateLink_(value) {
  var link = cleanText_(value, CONFIG.MAX_URL, 'Deep link');
  if (!link) return '';
  if (/\s/.test(link)) throw new Error('Deep link must not contain spaces.');
  var scheme = getProp_('APP_LINK_SCHEME');
  if (scheme && link.toLowerCase().indexOf(scheme.toLowerCase() + '://') === 0) return link;
  var m = /^https:\/\/([^\/?#:]+)(:\d+)?([\/?#].*)?$/i.exec(link);
  if (!m) throw new Error('Deep link must start with https:// or ' + scheme + '://');
  var host = m[1].toLowerCase();
  if (m[2]) throw new Error('Deep link must not include a port.');
  // '*' allows any https site (the app opens sites it doesn't know in the
  // phone's browser).
  if (getProp_('ALLOWED_LINK_HOSTS').trim() === '*') return link;
  var allowed = getProp_('ALLOWED_LINK_HOSTS').split(',').map(function (h) {
    return h.trim().toLowerCase();
  }).filter(function (h) { return h; });
  var ok = allowed.some(function (d) { return host === d || host.slice(-(d.length + 1)) === '.' + d; });
  if (!ok) throw new Error('Deep link host ' + host + ' is not in ALLOWED_LINK_HOSTS.');
  return link;
}

function validateImage_(value) {
  var url = cleanText_(value, CONFIG.MAX_URL, 'Image URL');
  if (!url) return '';
  if (!/^https:\/\/[^\s]+$/i.test(url)) throw new Error('Image URL must be an https:// address.');
  return url;
}

/** Checks the sidebar form; returns a clean notification. */
function validateNotification_(form) {
  var title = cleanText_(form.title, CONFIG.MAX_TITLE, 'Title');
  var body = cleanText_(form.body, CONFIG.MAX_BODY, 'Description');
  if (!title) throw new Error('Title is required.');
  if (!body) throw new Error('Description is required.');
  var n = { title: title, body: body, image: validateImage_(form.image), link: validateLink_(form.link) };
  var size = JSON.stringify(buildFcmMessage_(new Array(200).join('x'), {
    id: 'N00000000-000000-XXXX', title: n.title, body: n.body, image: n.image, link: n.link,
  })).length;
  if (size > 3800) throw new Error('The notification is too large for FCM (4 KB). Shorten the text.');
  return n;
}

function validateTarget_(form) {
  var type = String(form.targetType || '');
  if (CONFIG.TARGETS.indexOf(type) < 0) throw new Error('Choose an audience.');
  var value = cleanText_(form.targetValue, 200, 'Target value');
  if (type === 'individual' && !value) throw new Error('Enter an Installation ID or User ID.');
  if (type === 'app_version' && !APP_VERSION.test(value)) throw new Error('Enter an app version, e.g. 1.0.0.');
  if (type === 'test') {
    value = value || getProp_('TEST_INSTALLATION_ID');
    if (!UUID_V4.test(value)) throw new Error('Enter the Installation ID of your test device (or set TEST_INSTALLATION_ID).');
  }
  return { type: type, value: value };
}

// ---------------------------------------------------------------------------
// Audiences
// ---------------------------------------------------------------------------

/** Rows (0-based indexes into readUsers_) a target reaches now. */
function audienceIndexes_(target, rows) {
  var c = usersCols_();
  var out = [];
  for (var i = 0; i < rows.length; i++) {
    var row = rows[i];
    if (!isActive_(row[c.ACTIVE - 1]) || !row[c.TOKEN - 1]) continue;
    // A device without permission shows nothing: don't spend quota on it.
    var permission = row[c.PERMISSION - 1];
    if (permission !== 'granted' && permission !== 'provisional') continue;
    var match;
    switch (target.type) {
      case 'all': match = true; break;
      case 'android': match = row[c.PLATFORM - 1] === 'android'; break;
      case 'ios': match = row[c.PLATFORM - 1] === 'ios'; break;
      case 'app_version': match = String(row[c.VERSION - 1]) === target.value; break;
      case 'selected': match = row[c.SELECT - 1] === true; break;
      case 'individual':
        match = row[c.ID - 1] === target.value || row[c.UID - 1] === target.value;
        break;
      case 'test': match = row[c.ID - 1] === target.value; break;
      default: match = false;
    }
    if (match) out.push(i);
  }
  return out;
}

/** Sidebar: how many devices a target reaches (for the confirmation). */
function previewAudience(form) {
  requireAdmin_();
  var target = validateTarget_(form || {});
  var rows = readUsers_(getSheet_(CONFIG.SHEETS.USERS));
  return { count: audienceIndexes_(target, rows).length };
}

// ---------------------------------------------------------------------------
// Campaigns (Notifications sheet)
// ---------------------------------------------------------------------------

var N = {};
function notifCols_() {
  if (N.ID) return N;
  var h = CONFIG.NOTIFICATIONS_HEADERS;
  ['Notification ID', 'Title', 'Body', 'Image URL', 'Deep Link', 'Target Type', 'Target Value',
    'Scheduled Date', 'Status', 'Total Recipients', 'Success Count', 'Failure Count',
    'Created At', 'Sent At'].forEach(function (name) {
    N[name.toUpperCase().replace(/ /g, '_')] = col_(h, name);
  });
  N.ID = N.NOTIFICATION_ID;
  return N;
}

function newNotificationId_() {
  var stamp = Utilities.formatDate(new Date(), CONFIG.TIMEZONE, 'yyyyMMdd-HHmmss');
  var chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  var suffix = '';
  for (var i = 0; i < 4; i++) suffix += chars.charAt(Math.floor(Math.random() * chars.length));
  return 'N' + stamp + '-' + suffix;
}

function createCampaign_(n, target, scheduledAt) {
  var c = notifCols_();
  var sheet = getSheet_(CONFIG.SHEETS.NOTIFICATIONS);
  var id = newNotificationId_();
  var row = [];
  row[c.ID - 1] = id;
  row[c.TITLE - 1] = n.title;
  row[c.BODY - 1] = n.body;
  row[c.IMAGE_URL - 1] = n.image;
  row[c.DEEP_LINK - 1] = n.link;
  row[c.TARGET_TYPE - 1] = target.type;
  row[c.TARGET_VALUE - 1] = target.value;
  row[c.SCHEDULED_DATE - 1] = scheduledAt || '';
  row[c.STATUS - 1] = scheduledAt ? CONFIG.STATUS.SCHEDULED : CONFIG.STATUS.PROCESSING;
  row[c.TOTAL_RECIPIENTS - 1] = '';
  row[c.SUCCESS_COUNT - 1] = '';
  row[c.FAILURE_COUNT - 1] = '';
  row[c.CREATED_AT - 1] = new Date();
  row[c.SENT_AT - 1] = '';
  sheet.appendRow(safeRow_(row));
  // "Selected" and single-device targets are frozen now, so later changes to
  // the checkboxes don't change who a scheduled notification reaches.
  if (target.type === 'selected' || target.type === 'individual' || target.type === 'test') {
    materializeQueue_(id, target);
  }
  return id;
}

function readCampaigns_() {
  var c = notifCols_();
  var sheet = getSheet_(CONFIG.SHEETS.NOTIFICATIONS);
  var last = sheet.getLastRow();
  if (last < 2) return [];
  var values = sheet.getRange(2, 1, last - 1, CONFIG.NOTIFICATIONS_HEADERS.length).getValues();
  return values.map(function (v, i) {
    return {
      rowNumber: i + 2,
      id: String(v[c.ID - 1]),
      title: String(v[c.TITLE - 1]),
      body: String(v[c.BODY - 1]),
      image: String(v[c.IMAGE_URL - 1] || ''),
      link: String(v[c.DEEP_LINK - 1] || ''),
      target: { type: String(v[c.TARGET_TYPE - 1]), value: String(v[c.TARGET_VALUE - 1] || '') },
      scheduled: v[c.SCHEDULED_DATE - 1],
      status: String(v[c.STATUS - 1]),
    };
  }).filter(function (x) { return x.id; });
}

function setCampaignCells_(rowNumber, values) {
  var c = notifCols_();
  var sheet = getSheet_(CONFIG.SHEETS.NOTIFICATIONS);
  Object.keys(values).forEach(function (key) {
    sheet.getRange(rowNumber, c[key]).setValue(values[key]);
  });
}

function campaignStatus_(rowNumber) {
  return String(getSheet_(CONFIG.SHEETS.NOTIFICATIONS).getRange(rowNumber, notifCols_().STATUS).getValue());
}

// ---------------------------------------------------------------------------
// Queue
// ---------------------------------------------------------------------------

/** The campaign's rows in _Queue: {start (row number), values} or null. */
function queueBlock_(id) {
  var sheet = getSheet_(CONFIG.SHEETS.QUEUE);
  var last = sheet.getLastRow();
  if (last < 2) return null;
  var ids = sheet.getRange(2, 1, last - 1, 1).getValues();
  var first = -1, end = -1;
  for (var i = 0; i < ids.length; i++) {
    if (ids[i][0] === id) {
      if (first < 0) first = i;
      end = i;
    } else if (first >= 0) {
      break; // a campaign's rows are written together, so they are contiguous
    }
  }
  if (first < 0) return null;
  var start = first + 2;
  var values = sheet.getRange(start, 1, end - first + 1, CONFIG.QUEUE_HEADERS.length).getValues();
  return { start: start, values: values };
}

/** Writes the campaign's recipients once. Returns how many. */
function materializeQueue_(id, target) {
  if (queueBlock_(id)) return queueBlock_(id).values.length;
  var c = usersCols_();
  var rows = readUsers_(getSheet_(CONFIG.SHEETS.USERS));
  var queue = audienceIndexes_(target, rows).map(function (i) {
    return [id, rows[i][c.ID - 1], CONFIG.QUEUE_STATE.PENDING, 0, ''];
  });
  if (queue.length) appendRows_(getSheet_(CONFIG.SHEETS.QUEUE), queue);
  return queue.length;
}

/** Appends rows in one write, growing the sheet first if needed. */
function appendRows_(sheet, rows) {
  if (!rows.length) return;
  var start = sheet.getLastRow() + 1;
  var needed = start + rows.length - 1 - sheet.getMaxRows();
  if (needed > 0) sheet.insertRowsAfter(sheet.getMaxRows(), needed);
  sheet.getRange(start, 1, rows.length, rows[0].length).setValues(rows.map(safeRow_));
}

// ---------------------------------------------------------------------------
// Sending
// ---------------------------------------------------------------------------

var ABORT_CODES = ['INVALID_ARGUMENT', 'PERMISSION_DENIED', 'SENDER_ID_MISMATCH', 'UNAUTHENTICATED',
  'NOT_FOUND', 'HTTP_404', 'HTTP_403'];

/**
 * Sends due and in-progress campaigns until the deadline. Holds the sender
 * lease so two runs never send the same campaign. Returns {busy} or
 * {moreWork, processed}.
 */
function processCampaigns_(budgetMs) {
  var deadline = Date.now() + budgetMs;
  if (!acquireLease_()) return { busy: true, moreWork: true, processed: [] };
  var userUpdates = {};
  var processed = [];
  var moreWork = false;
  try {
    var now = new Date();
    var campaigns = readCampaigns_();
    campaigns.forEach(function (camp) {
      if (camp.status === CONFIG.STATUS.SCHEDULED && camp.scheduled instanceof Date && camp.scheduled <= now) {
        setCampaignCells_(camp.rowNumber, { STATUS: CONFIG.STATUS.PROCESSING });
        camp.status = CONFIG.STATUS.PROCESSING;
      } else if (camp.status === CONFIG.STATUS.SCHEDULED) {
        moreWork = moreWork || false; // the 5-minute trigger picks it up later
      }
    });
    var active = campaigns.filter(function (x) { return x.status === CONFIG.STATUS.PROCESSING; });
    if (!active.length) return { moreWork: false, processed: [] };

    var c = usersCols_();
    var users = readUsers_(getSheet_(CONFIG.SHEETS.USERS));
    var byId = {};
    users.forEach(function (row, i) { byId[row[c.ID - 1]] = i; });

    for (var k = 0; k < active.length; k++) {
      if (Date.now() > deadline) { moreWork = true; break; }
      var result = processCampaign_(active[k], users, byId, userUpdates, deadline);
      processed.push({ id: active[k].id, status: result.status });
      if (result.moreWork) moreWork = true;
    }
    return { moreWork: moreWork, processed: processed };
  } finally {
    try {
      flushUserUpdates_(userUpdates);
    } finally {
      releaseLease_();
    }
  }
}

function processCampaign_(camp, users, byId, userUpdates, deadline) {
  var S = CONFIG.QUEUE_STATE;
  var c = usersCols_();
  var queueSheet = getSheet_(CONFIG.SHEETS.QUEUE);
  var logSheet = getSheet_(CONFIG.SHEETS.LOGS);
  var notification = { id: camp.id, title: camp.title, body: camp.body, image: camp.image, link: camp.link };

  materializeQueue_(camp.id, camp.target);
  var block = queueBlock_(camp.id);
  if (!block) return finalizeCampaign_(camp, null);
  setCampaignCells_(camp.rowNumber, { TOTAL_RECIPIENTS: block.values.length });

  var logs = [];
  var stamp = function () { return new Date(); };
  var logRow = function (q, row, status, error) {
    return [camp.id, q[1], row ? row[c.UID - 1] : '', row ? row[c.PLATFORM - 1] : '', status, error || '', stamp()];
  };

  // A run that died mid-batch: those rows may have reached FCM. Never resend.
  var interrupted = [];
  block.values.forEach(function (q, i) {
    if (q[2] === S.SENDING) {
      q[2] = S.UNKNOWN;
      interrupted.push(i);
      logs.push(logRow(q, users[byId[q[1]]], 'unknown', 'Run interrupted; not resent to avoid a duplicate'));
    }
  });
  if (interrupted.length) writeQueueSpan_(queueSheet, block, interrupted[0], interrupted[interrupted.length - 1]);

  var firstBatch = !block.values.some(function (q) {
    return q[2] !== S.PENDING && q[2] !== S.UNKNOWN;
  });

  while (true) {
    if (Date.now() > deadline) { flushLogs_(logSheet, logs); return { moreWork: true, status: camp.status }; }
    if (campaignStatus_(camp.rowNumber) === CONFIG.STATUS.CANCELLED) {
      cancelRemaining_(queueSheet, block);
      flushLogs_(logSheet, logs);
      return finalizeCampaign_(camp, block, true);
    }
    var nowMs = Date.now();
    var picked = [];
    var waiting = false;
    for (var i = 0; i < block.values.length && picked.length < CONFIG.FCM_BATCH_SIZE; i++) {
      var st = block.values[i][2];
      if (st === S.PENDING) picked.push(i);
      else if (st === S.RETRY) {
        var nb = block.values[i][4];
        if (!(nb instanceof Date) || nb.getTime() <= nowMs) picked.push(i);
        else waiting = true;
      }
    }
    if (!picked.length) {
      flushLogs_(logSheet, logs);
      if (waiting) return { moreWork: true, status: camp.status };
      return finalizeCampaign_(camp, block);
    }
    if (fetchesToday_() + picked.length > getIntProp_('DAILY_FETCH_BUDGET')) {
      flushLogs_(logSheet, logs);
      console.warn('Daily UrlFetch budget reached; campaign ' + camp.id + ' resumes later.');
      return { moreWork: true, status: camp.status };
    }

    // Recipients that can't be sent to any more are skipped, not sent.
    var items = [];
    picked.forEach(function (i) {
      var q = block.values[i];
      var row = users[byId[q[1]]];
      if (!row || !isActive_(row[c.ACTIVE - 1]) || !row[c.TOKEN - 1]) {
        q[2] = S.SKIPPED;
        logs.push(logRow(q, row, 'skipped', 'Installation inactive or removed'));
      } else {
        q[2] = S.SENDING;
        items.push({ index: i, token: row[c.TOKEN - 1], row: row });
      }
    });
    var lo = picked[0], hi = picked[picked.length - 1];
    writeQueueSpan_(queueSheet, block, lo, hi); // "sending" is on record before FCM sees anything

    var results = items.length ? sendFcmBatch_(items, notification) : [];
    var now = new Date();
    results.forEach(function (res, j) {
      var item = items[j];
      var q = block.values[item.index];
      var attempts = (parseInt(q[3], 10) || 0) + 1;
      q[3] = attempts;
      if (res.outcome === 'accepted') {
        q[2] = S.ACCEPTED;
        logs.push(logRow(q, item.row, 'accepted', ''));
        userUpdates[q[1]] = { token: item.token, status: 'accepted ' + formatStamp_(now) };
      } else if (res.outcome === 'unregistered') {
        q[2] = S.UNREGISTERED;
        logs.push(logRow(q, item.row, 'unregistered', res.code + (res.message ? ': ' + res.message : '')));
        userUpdates[q[1]] = { token: item.token, status: 'UNREGISTERED ' + formatStamp_(now), deactivate: true };
      } else if (res.outcome === 'retry' && attempts < CONFIG.MAX_SEND_ATTEMPTS) {
        q[2] = S.RETRY;
        var delay = Math.max(res.retryAfter || 0, CONFIG.RETRY_DELAYS_S[attempts - 1] || 900);
        q[4] = new Date(now.getTime() + delay * 1000);
      } else {
        q[2] = S.FAILED;
        logs.push(logRow(q, item.row, 'failed', res.code + (res.message ? ': ' + res.message : '')));
        userUpdates[q[1]] = { token: item.token, status: 'failed ' + res.code };
      }
    });
    writeQueueSpan_(queueSheet, block, lo, hi);
    flushLogs_(logSheet, logs);
    logs = [];
    updateCounts_(camp, block);

    // A first batch that failed entirely for one non-device reason (bad
    // payload, no permission to send, wrong project): stop the campaign
    // instead of failing every device the same way.
    if (firstBatch && results.length) {
      firstBatch = false;
      var codes = results.map(function (r) { return r.outcome === 'failed' ? r.code : null; });
      if (codes.every(function (x) { return x && x === codes[0]; }) && ABORT_CODES.indexOf(codes[0]) >= 0) {
        cancelRemaining_(queueSheet, block);
        console.error('Campaign ' + camp.id + ' stopped: every request failed with ' + codes[0]);
        return finalizeCampaign_(camp, block, false, 'Stopped: ' + codes[0]);
      }
    }
  }
}

function writeQueueSpan_(sheet, block, lo, hi) {
  var span = block.values.slice(lo, hi + 1).map(function (q) { return [q[2], q[3], q[4]]; });
  sheet.getRange(block.start + lo, 3, span.length, 3).setValues(span);
}

function cancelRemaining_(sheet, block) {
  var S = CONFIG.QUEUE_STATE;
  var lo = -1, hi = -1;
  block.values.forEach(function (q, i) {
    if (q[2] === S.PENDING || q[2] === S.RETRY) {
      q[2] = S.CANCELLED;
      if (lo < 0) lo = i;
      hi = i;
    }
  });
  if (lo >= 0) writeQueueSpan_(sheet, block, lo, hi);
}

function flushLogs_(sheet, logs) {
  if (logs.length) appendRows_(sheet, logs);
  logs.length = 0;
}

function tally_(block) {
  var S = CONFIG.QUEUE_STATE;
  var t = { total: 0, accepted: 0, failed: 0, cancelled: 0, open: 0 };
  (block ? block.values : []).forEach(function (q) {
    t.total++;
    if (q[2] === S.ACCEPTED) t.accepted++;
    else if (q[2] === S.CANCELLED) t.cancelled++;
    else if (q[2] === S.PENDING || q[2] === S.RETRY || q[2] === S.SENDING) t.open++;
    else t.failed++; // failed, unregistered, skipped, unknown
  });
  return t;
}

function updateCounts_(camp, block) {
  var t = tally_(block);
  setCampaignCells_(camp.rowNumber, { SUCCESS_COUNT: t.accepted, FAILURE_COUNT: t.failed });
}

/** Final status and counts; the campaign's queue rows are removed. */
function finalizeCampaign_(camp, block, cancelled, note) {
  var t = tally_(block);
  var status;
  if (cancelled) status = CONFIG.STATUS.CANCELLED;
  else if (t.accepted === 0) status = CONFIG.STATUS.FAILED;
  else if (t.failed === 0 && t.cancelled === 0) status = CONFIG.STATUS.COMPLETED;
  else status = CONFIG.STATUS.PARTIAL;
  setCampaignCells_(camp.rowNumber, {
    STATUS: status,
    TOTAL_RECIPIENTS: t.total,
    SUCCESS_COUNT: t.accepted,
    FAILURE_COUNT: t.failed,
    SENT_AT: new Date(),
  });
  if (note) {
    var sheet = getSheet_(CONFIG.SHEETS.NOTIFICATIONS);
    sheet.getRange(camp.rowNumber, notifCols_().STATUS).setNote(note);
  }
  if (block) getSheet_(CONFIG.SHEETS.QUEUE).deleteRows(block.start, block.values.length);
  camp.status = status;
  return { moreWork: false, status: status };
}

function formatStamp_(date) {
  return Utilities.formatDate(date, CONFIG.TIMEZONE, 'yyyy-MM-dd HH:mm');
}

/**
 * Writes Last Notification Status, and marks UNREGISTERED tokens inactive,
 * under the script lock. A row is changed only if it still has the token
 * that was sent to, so a device that re-registered meanwhile is left alone.
 */
function flushUserUpdates_(updates) {
  var ids = Object.keys(updates);
  if (!ids.length) return;
  var c = usersCols_();
  var sheet = getSheet_(CONFIG.SHEETS.USERS);
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(30 * 1000)) {
    console.warn('Users status update skipped: lock busy');
    return;
  }
  try {
    var rows = readUsers_(sheet);
    if (!rows.length) return;
    var out = rows.map(function (row) { return [row[c.ACTIVE - 1], row[c.LAST_STATUS - 1]]; });
    var changed = false;
    rows.forEach(function (row, i) {
      var u = updates[row[c.ID - 1]];
      if (!u || row[c.TOKEN - 1] !== u.token) return;
      out[i][1] = u.status;
      if (u.deactivate) out[i][0] = false;
      changed = true;
    });
    if (changed) sheet.getRange(2, c.ACTIVE, rows.length, 2).setValues(out.map(safeRow_));
  } finally {
    lock.releaseLock();
  }
}

// ---------------------------------------------------------------------------
// Sidebar actions
// ---------------------------------------------------------------------------

/**
 * Sidebar "Send Test", "Send" and "Schedule". form: {title, body, image,
 * link, targetType, targetValue, mode: 'test'|'send'|'schedule',
 * scheduleAt: 'YYYY-MM-DDTHH:mm' (Asia/Kolkata), expectedCount}.
 */
function submitNotification(form) {
  requireAdmin_();
  form = form || {};
  var n = validateNotification_(form);
  var mode = form.mode;
  var target = mode === 'test'
    ? validateTarget_({ targetType: 'test', targetValue: form.testInstallationId })
    : validateTarget_(form);

  var rows = readUsers_(getSheet_(CONFIG.SHEETS.USERS));
  var count = audienceIndexes_(target, rows).length;
  if (!count) throw new Error('No active device with notifications allowed matches this audience.');
  // The sidebar confirmed a number: refuse if the audience changed since.
  if (mode !== 'test' && form.expectedCount !== undefined && Number(form.expectedCount) !== count) {
    throw new Error('The audience changed to ' + count + ' devices. Check the count and confirm again.');
  }

  if (mode === 'schedule') {
    var at = parseScheduleTime_(form.scheduleAt);
    var id = createCampaign_(n, target, at);
    ensureSchedulerTrigger_();
    return { id: id, status: CONFIG.STATUS.SCHEDULED, count: count, message: 'Scheduled for ' + formatStamp_(at) + ' IST' };
  }
  if (mode !== 'send' && mode !== 'test') throw new Error('Unknown action.');

  var campaignId = createCampaign_(n, target, null);
  var run = processCampaigns_(60 * 1000);
  if (run.moreWork) ensureContinuationTrigger_();
  var done = (run.processed || []).filter(function (p) { return p.id === campaignId; })[0];
  return {
    id: campaignId,
    status: done ? done.status : CONFIG.STATUS.PROCESSING,
    count: count,
    message: run.moreWork
      ? 'Sending in the background; see the Notifications sheet for progress.'
      : 'Done. FCM accepted the requests it reports in the Notifications sheet (accepted is not the same as delivered).',
  };
}

function parseScheduleTime_(text) {
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(String(text || ''))) {
    throw new Error('Choose a date and time for the schedule.');
  }
  var at = Utilities.parseDate(String(text), CONFIG.TIMEZONE, "yyyy-MM-dd'T'HH:mm");
  if (at.getTime() < Date.now() + 60 * 1000) throw new Error('The schedule time must be in the future.');
  if (at.getTime() > Date.now() + 365 * 24 * 3600 * 1000) throw new Error('Schedule within a year.');
  return at;
}

/** Sidebar: data it needs on open. */
function getSidebarContext() {
  requireAdmin_();
  return {
    testInstallationId: getProp_('TEST_INSTALLATION_ID'),
    timezone: CONFIG.TIMEZONE,
    maxTitle: CONFIG.MAX_TITLE,
    maxBody: CONFIG.MAX_BODY,
    linkHosts: getProp_('ALLOWED_LINK_HOSTS'),
    linkScheme: getProp_('APP_LINK_SCHEME'),
  };
}
