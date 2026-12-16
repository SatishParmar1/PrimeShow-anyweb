/**
 * Dashboard.gs: creates and styles the sheets, the Dashboard and statistics.
 * Everything here is safe to run again: it fixes formatting without touching
 * data rows.
 */

var THEME = Object.freeze({
  HEADER_BG: '#1F2A44',
  HEADER_FG: '#FFFFFF',
  BAND: '#F5F7FB',
  OK_BG: '#E6F4EA', OK_FG: '#137333',
  BAD_BG: '#FCE8E6', BAD_FG: '#C5221F',
  WARN_BG: '#FEF7E0', WARN_FG: '#B06000',
  INFO_BG: '#E8F0FE', INFO_FG: '#1967D2',
  MUTED_FG: '#5F6368',
  CARD_BG: '#FFFFFF', CARD_BORDER: '#DADCE0',
});

/** Creates the sheets that are missing and (re)applies their formatting. */
function setupSheets_() {
  var ss = getSpreadsheet_();
  ss.setSpreadsheetTimeZone(CONFIG.TIMEZONE);
  var users = ensureSheet_(CONFIG.SHEETS.USERS, CONFIG.USERS_HEADERS);
  var notifs = ensureSheet_(CONFIG.SHEETS.NOTIFICATIONS, CONFIG.NOTIFICATIONS_HEADERS);
  var logs = ensureSheet_(CONFIG.SHEETS.LOGS, CONFIG.LOGS_HEADERS);
  var queue = ensureSheet_(CONFIG.SHEETS.QUEUE, CONFIG.QUEUE_HEADERS);
  styleUsers_(users);
  styleNotifications_(notifs);
  styleLogs_(logs);
  queue.hideSheet();
  protectSheet_(logs, 'Written by the script', null);
  protectSheet_(queue, 'Written by the script', null);
  // Users: Select stays editable without a warning; the rest warns first.
  protectSheet_(users, 'Written by the registration endpoint', users.getRange('A2:A'));
}

function ensureSheet_(name, headers) {
  var ss = getSpreadsheet_();
  var sheet = ss.getSheetByName(name) || ss.insertSheet(name);
  var current = sheet.getRange(1, 1, 1, headers.length).getValues()[0];
  var empty = current.every(function (v) { return v === ''; });
  if (empty) {
    sheet.getRange(1, 1, 1, headers.length).setValues([headers]);
  } else if (current.join('|') !== headers.join('|')) {
    throw new Error('Sheet "' + name + '" has different headers. Rename it and run Initialize Dashboard again.');
  }
  var header = sheet.getRange(1, 1, 1, headers.length);
  header.setFontWeight('bold')
    .setFontColor(THEME.HEADER_FG)
    .setBackground(THEME.HEADER_BG)
    .setVerticalAlignment('middle')
    .setWrap(true);
  sheet.setFrozenRows(1);
  sheet.setRowHeight(1, 36);
  if (!sheet.getFilter()) {
    sheet.getRange(1, 1, Math.max(sheet.getMaxRows(), 2), headers.length).createFilter();
  }
  // Empty columns past the table are removed so the sheet stays tidy. A
  // column someone filled in (notes, say) is kept: setup never deletes data.
  var extra = sheet.getMaxColumns() - headers.length;
  if (extra > 0) {
    var used = sheet.getRange(1, headers.length + 1, sheet.getMaxRows(), extra)
      .getValues()
      .some(function (row) { return row.some(function (v) { return v !== ''; }); });
    if (!used) sheet.deleteColumns(headers.length + 1, extra);
  }
  return sheet;
}

function columnRange_(sheet, colNumber) {
  return sheet.getRange(2, colNumber, Math.max(sheet.getMaxRows() - 1, 1), 1);
}

function styleUsers_(sheet) {
  var c = usersCols_();
  columnRange_(sheet, c.SELECT).insertCheckboxes();
  // Text columns stay text ("1.0" must not become the number 1).
  [c.ID, c.UID, c.TOKEN, c.PLATFORM, c.VERSION, c.BUILD, c.PERMISSION, c.LAST_STATUS].forEach(function (n) {
    columnRange_(sheet, n).setNumberFormat('@');
  });
  [c.REGISTERED, c.LAST_ACTIVE, c.TOKEN_UPDATED].forEach(function (n) {
    columnRange_(sheet, n).setNumberFormat('yyyy-mm-dd hh:mm');
  });
  columnRange_(sheet, c.ACTIVE).setDataValidation(
    SpreadsheetApp.newDataValidation().requireCheckbox().setAllowInvalid(false).build()
  );
  columnRange_(sheet, c.PLATFORM).setDataValidation(dropdown_(['android', 'ios']));
  columnRange_(sheet, c.PERMISSION).setDataValidation(dropdown_(['granted', 'denied', 'not_determined', 'provisional']));
  setWidths_(sheet, [60, 290, 230, 220, 80, 95, 95, 140, 135, 135, 135, 95, 230]);
  sheet.setFrozenColumns(2);
  var all = sheet.getRange(2, 1, Math.max(sheet.getMaxRows() - 1, 1), CONFIG.USERS_HEADERS.length);
  var activeCol = colLetter_(c.ACTIVE);
  var statusCol = colLetter_(c.LAST_STATUS);
  var token = sheet.getRange(2, c.TOKEN, Math.max(sheet.getMaxRows() - 1, 1), 1);
  token.setWrap(false).setFontColor(THEME.MUTED_FG);
  sheet.setConditionalFormatRules([
    rule_('=AND($B2<>"",$' + activeCol + '2=FALSE)', all, THEME.BAND, THEME.MUTED_FG),
    rule_('=REGEXMATCH($' + statusCol + '2,"^UNREGISTERED")', sheet.getRange(2, c.LAST_STATUS, Math.max(sheet.getMaxRows() - 1, 1), 1), THEME.BAD_BG, THEME.BAD_FG),
    rule_('=REGEXMATCH($' + statusCol + '2,"^failed")', sheet.getRange(2, c.LAST_STATUS, Math.max(sheet.getMaxRows() - 1, 1), 1), THEME.WARN_BG, THEME.WARN_FG),
    rule_('=REGEXMATCH($' + statusCol + '2,"^accepted")', sheet.getRange(2, c.LAST_STATUS, Math.max(sheet.getMaxRows() - 1, 1), 1), THEME.OK_BG, THEME.OK_FG),
  ]);
}

function styleNotifications_(sheet) {
  var c = notifCols_();
  columnRange_(sheet, c.TARGET_TYPE).setDataValidation(dropdown_(CONFIG.TARGETS));
  var statuses = Object.keys(CONFIG.STATUS).map(function (k) { return CONFIG.STATUS[k]; });
  columnRange_(sheet, c.STATUS).setDataValidation(dropdown_(statuses));
  [c.SCHEDULED_DATE, c.CREATED_AT, c.SENT_AT].forEach(function (n) {
    columnRange_(sheet, n).setNumberFormat('yyyy-mm-dd hh:mm');
  });
  [c.TOTAL_RECIPIENTS, c.SUCCESS_COUNT, c.FAILURE_COUNT].forEach(function (n) {
    columnRange_(sheet, n).setNumberFormat('#,##0').setHorizontalAlignment('right');
  });
  setWidths_(sheet, [190, 220, 320, 200, 220, 100, 160, 135, 120, 95, 95, 95, 135, 135]);
  sheet.getRange(2, c.BODY, Math.max(sheet.getMaxRows() - 1, 1), 1).setWrap(true);
  var statusRange = sheet.getRange(2, c.STATUS, Math.max(sheet.getMaxRows() - 1, 1), 1);
  sheet.setConditionalFormatRules([
    textRule_(CONFIG.STATUS.COMPLETED, statusRange, THEME.OK_BG, THEME.OK_FG),
    textRule_(CONFIG.STATUS.PARTIAL, statusRange, THEME.WARN_BG, THEME.WARN_FG),
    textRule_(CONFIG.STATUS.FAILED, statusRange, THEME.BAD_BG, THEME.BAD_FG),
    textRule_(CONFIG.STATUS.PROCESSING, statusRange, THEME.INFO_BG, THEME.INFO_FG),
    textRule_(CONFIG.STATUS.SCHEDULED, statusRange, THEME.BAND, THEME.INFO_FG),
    textRule_(CONFIG.STATUS.CANCELLED, statusRange, THEME.BAND, THEME.MUTED_FG),
    rule_('=$' + colLetter_(c.FAILURE_COUNT) + '2>0', sheet.getRange(2, c.FAILURE_COUNT, Math.max(sheet.getMaxRows() - 1, 1), 1), THEME.BAD_BG, THEME.BAD_FG),
    rule_('=$' + colLetter_(c.SUCCESS_COUNT) + '2>0', sheet.getRange(2, c.SUCCESS_COUNT, Math.max(sheet.getMaxRows() - 1, 1), 1), THEME.OK_BG, THEME.OK_FG),
  ]);
}

function styleLogs_(sheet) {
  columnRange_(sheet, 7).setNumberFormat('yyyy-mm-dd hh:mm:ss');
  [2, 3, 4, 5, 6].forEach(function (n) { columnRange_(sheet, n).setNumberFormat('@'); });
  setWidths_(sheet, [190, 290, 230, 80, 110, 380, 150]);
  var statusRange = sheet.getRange(2, 5, Math.max(sheet.getMaxRows() - 1, 1), 1);
  sheet.setConditionalFormatRules([
    textRule_('accepted', statusRange, THEME.OK_BG, THEME.OK_FG),
    textRule_('failed', statusRange, THEME.BAD_BG, THEME.BAD_FG),
    textRule_('unregistered', statusRange, THEME.BAD_BG, THEME.BAD_FG),
    textRule_('skipped', statusRange, THEME.BAND, THEME.MUTED_FG),
    textRule_('unknown', statusRange, THEME.WARN_BG, THEME.WARN_FG),
  ]);
}

function dropdown_(values) {
  return SpreadsheetApp.newDataValidation().requireValueInList(values, true).setAllowInvalid(false).build();
}

function rule_(formula, range, bg, fg) {
  return SpreadsheetApp.newConditionalFormatRule().whenFormulaSatisfied(formula)
    .setBackground(bg).setFontColor(fg).setRanges([range]).build();
}

function textRule_(text, range, bg, fg) {
  return SpreadsheetApp.newConditionalFormatRule().whenTextEqualTo(text)
    .setBackground(bg).setFontColor(fg).setRanges([range]).build();
}

function setWidths_(sheet, widths) {
  widths.forEach(function (w, i) { sheet.setColumnWidth(i + 1, w); });
}

function colLetter_(n) {
  var s = '';
  while (n > 0) {
    var m = (n - 1) % 26;
    s = String.fromCharCode(65 + m) + s;
    n = Math.floor((n - 1) / 26);
  }
  return s;
}

/** Warning-only protection: editors are asked before changing script data. */
function protectSheet_(sheet, description, unprotected) {
  var existing = sheet.getProtections(SpreadsheetApp.ProtectionType.SHEET);
  var p = existing.length ? existing[0] : sheet.protect();
  p.setDescription(description).setWarningOnly(true);
  if (unprotected) p.setUnprotectedRanges([unprotected]);
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

/** Builds the Dashboard sheet: live formula cards and charts. */
function buildDashboard_() {
  var ss = getSpreadsheet_();
  var sheet = ss.getSheetByName(CONFIG.SHEETS.DASHBOARD) || ss.insertSheet(CONFIG.SHEETS.DASHBOARD, 0);
  sheet.getCharts().forEach(function (ch) { sheet.removeChart(ch); });
  sheet.clear();
  sheet.setHiddenGridlines(true);
  sheet.setColumnWidths(1, 12, 120);

  var u = "'" + CONFIG.SHEETS.USERS + "'!";
  var n = "'" + CONFIG.SHEETS.NOTIFICATIONS + "'!";
  var l = "'" + CONFIG.SHEETS.LOGS + "'!";
  var c = usersCols_();
  var col = function (num) { return u + colLetter_(num) + '2:' + colLetter_(num); };
  var active = col(c.ACTIVE) + ',TRUE';
  var perm = col(c.PERMISSION);

  sheet.getRange('A1').setValue('🔔 Notification dashboard')
    .setFontSize(20).setFontWeight('bold').setFontColor(THEME.HEADER_BG);
  sheet.getRange('A2').setFormula('="Updated live from the sheets · times in ' + CONFIG.TIMEZONE +
    ' · now "&TEXT(NOW(),"yyyy-mm-dd hh:mm")').setFontColor(THEME.MUTED_FG);

  var cards = [
    ['Total installations', '=COUNTA(' + col(c.ID) + ')'],
    ['Active installations', '=COUNTIF(' + active + ')'],
    ['Android (active)', '=COUNTIFS(' + col(c.PLATFORM) + ',"android",' + active + ')'],
    ['iOS (active)', '=COUNTIFS(' + col(c.PLATFORM) + ',"ios",' + active + ')'],
    ['Notifications enabled', '=COUNTIFS(' + perm + ',"granted",' + active + ')+COUNTIFS(' + perm + ',"provisional",' + active + ')'],
    ['Notifications disabled', '=COUNTIF(' + active + ')-COUNTIFS(' + perm + ',"granted",' + active + ')-COUNTIFS(' + perm + ',"provisional",' + active + ')'],
    ['Active in last 7 days', '=COUNTIFS(' + col(c.LAST_ACTIVE) + ',">="&(NOW()-7),' + active + ')'],
    ['Active in last 30 days', '=COUNTIFS(' + col(c.LAST_ACTIVE) + ',">="&(NOW()-30),' + active + ')'],
    ['Notifications requested', '=COUNTIFS(' + n + 'F2:F,"<>test",' + n + 'A2:A,"<>")'],
    ['FCM requests accepted', '=SUM(' + n + 'K2:K)'],
    ['FCM requests failed', '=SUM(' + n + 'L2:L)'],
    ['Invalid tokens (UNREGISTERED)', '=COUNTIF(' + col(c.LAST_STATUS) + ',"UNREGISTERED*")'],
  ];
  // Four cards per row, each two columns wide and three rows tall.
  cards.forEach(function (card, i) {
    var row = 4 + Math.floor(i / 4) * 4;
    var colStart = 1 + (i % 4) * 3;
    var label = sheet.getRange(row, colStart, 1, 2).merge();
    var value = sheet.getRange(row + 1, colStart, 2, 2).merge();
    label.setValue(card[0]).setFontColor(THEME.MUTED_FG).setFontSize(10);
    value.setFormula(card[1]).setFontSize(26).setFontWeight('bold').setFontColor(THEME.HEADER_BG)
      .setNumberFormat('#,##0').setHorizontalAlignment('left').setVerticalAlignment('middle');
    sheet.getRange(row, colStart, 3, 2).setBackground(THEME.CARD_BG)
      .setBorder(true, true, true, true, false, false, THEME.CARD_BORDER, SpreadsheetApp.BorderStyle.SOLID);
  });
  var foot = 4 + Math.ceil(cards.length / 4) * 4;
  sheet.getRange(foot - 1, 1).setValue(
    '"Accepted" = FCM accepted the request. Delivery to the device is reported in the Firebase console, not here.'
  ).setFontColor(THEME.MUTED_FG).setFontStyle('italic');

  // Chart data (hidden helper area, columns N..S).
  sheet.getRange('N1').setValue('Platform');
  sheet.getRange('N2:O3').setFormulas([
    ['="Android"', '=COUNTIFS(' + col(c.PLATFORM) + ',"android",' + active + ')'],
    ['="iOS"', '=COUNTIFS(' + col(c.PLATFORM) + ',"ios",' + active + ')'],
  ]);
  sheet.getRange('N5').setValue('Permission');
  sheet.getRange('N6:O7').setFormulas([
    ['="Enabled"', '=' + 'COUNTIFS(' + perm + ',"granted",' + active + ')+COUNTIFS(' + perm + ',"provisional",' + active + ')'],
    ['="Disabled"', '=COUNTIF(' + active + ')-O6'],
  ]);
  sheet.getRange('N9').setValue('FCM results');
  sheet.getRange('N10:O11').setFormulas([
    ['="Accepted"', '=SUM(' + n + 'K2:K)'],
    ['="Failed"', '=SUM(' + n + 'L2:L)'],
  ]);
  // QUERY over a sheet range names columns by letter.
  var v = colLetter_(c.VERSION), a = colLetter_(c.ACTIVE);
  sheet.getRange('Q1').setFormula(
    '=IFERROR(QUERY(' + u + v + '2:' + a + ',"select ' + v + ', count(' + v + ') where ' + a +
    ' = true and ' + v + ' is not null group by ' + v + ' order by count(' + v + ') desc label ' + v +
    ' \'App version\', count(' + v + ') \'Installations\'",0),"No data")'
  );
  sheet.getRange('N13').setValue('Logs by status');
  sheet.getRange('N14').setFormula('=IFERROR(QUERY(' + l + 'E2:E,"select E, count(E) where E is not null group by E label E \'Status\', count(E) \'Count\'",0),"No data")');
  sheet.hideColumns(14, 6);

  var chartRow = foot + 1;
  addChart_(sheet, Charts.ChartType.PIE, 'N2:O3', 'Active installations by platform', chartRow, 1);
  addChart_(sheet, Charts.ChartType.PIE, 'N6:O7', 'Notification permission', chartRow, 7);
  addChart_(sheet, Charts.ChartType.COLUMN, 'Q1:R20', 'App versions (active)', chartRow + 20, 1);
  addChart_(sheet, Charts.ChartType.PIE, 'N10:O11', 'FCM requests', chartRow + 20, 7);
  ss.setActiveSheet(sheet);
}

function addChart_(sheet, type, a1, title, row, column) {
  var chart = sheet.newChart()
    .setChartType(type)
    .addRange(sheet.getRange(a1))
    .setPosition(row, column, 0, 0)
    .setOption('title', title)
    .setOption('width', 620)
    .setOption('height', 360)
    .setOption('legend', { position: 'right' })
    .setOption('colors', ['#1967D2', '#34A853', '#FBBC04', '#EA4335', '#9334E6', '#12B5CB'])
    .build();
  sheet.insertChart(chart);
}

/** Numbers for the "View Statistics" dialog, read in one pass. */
function collectStatistics_() {
  var c = usersCols_();
  var rows = readUsers_(getSheet_(CONFIG.SHEETS.USERS));
  var now = Date.now();
  var day = 24 * 3600 * 1000;
  var s = {
    total: rows.length, active: 0, android: 0, ios: 0, enabled: 0, disabled: 0,
    active7: 0, active30: 0, invalid: 0, versions: {},
  };
  rows.forEach(function (row) {
    if (/^UNREGISTERED/.test(String(row[c.LAST_STATUS - 1]))) s.invalid++;
    if (!isActive_(row[c.ACTIVE - 1])) return;
    s.active++;
    if (row[c.PLATFORM - 1] === 'android') s.android++;
    if (row[c.PLATFORM - 1] === 'ios') s.ios++;
    var p = row[c.PERMISSION - 1];
    if (p === 'granted' || p === 'provisional') s.enabled++; else s.disabled++;
    var last = row[c.LAST_ACTIVE - 1];
    if (last instanceof Date) {
      if (now - last.getTime() <= 7 * day) s.active7++;
      if (now - last.getTime() <= 30 * day) s.active30++;
    }
    var v = String(row[c.VERSION - 1] || '?');
    s.versions[v] = (s.versions[v] || 0) + 1;
  });
  var campaigns = readCampaigns_();
  var sheet = getSheet_(CONFIG.SHEETS.NOTIFICATIONS);
  var nc = notifCols_();
  s.requested = campaigns.filter(function (x) { return x.target.type !== 'test'; }).length;
  s.accepted = 0;
  s.failed = 0;
  if (sheet.getLastRow() >= 2) {
    sheet.getRange(2, nc.SUCCESS_COUNT, sheet.getLastRow() - 1, 2).getValues().forEach(function (v) {
      s.accepted += Number(v[0]) || 0;
      s.failed += Number(v[1]) || 0;
    });
  }
  return s;
}
