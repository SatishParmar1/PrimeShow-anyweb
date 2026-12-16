/*
 * In-memory stand-ins for the Apps Script services the .gs files use, so the
 * registration endpoint and the sender can be tested with Node:
 *   node google_apps_script/tests/run_tests.js
 * They model behaviour the code relies on (apostrophe-prefixed text,
 * getValues shapes, fetchAll), not every detail of the real services.
 */
'use strict';
const crypto = require('crypto');

const IST_OFFSET_MS = 5.5 * 3600 * 1000;

function toSigned(buf) {
  return Array.from(buf, (b) => (b > 127 ? b - 256 : b));
}
function toBuffer(bytes) {
  return Buffer.from(bytes.map((b) => b & 0xff));
}

function pad(n, w) {
  return String(n).padStart(w, '0');
}

/** Utilities.formatDate for the few patterns the scripts use (IST only). */
function formatDate(date, tz, pattern) {
  const d = new Date(date.getTime() + IST_OFFSET_MS);
  const map = {
    yyyy: pad(d.getUTCFullYear(), 4), MM: pad(d.getUTCMonth() + 1, 2), dd: pad(d.getUTCDate(), 2),
    HH: pad(d.getUTCHours(), 2), mm: pad(d.getUTCMinutes(), 2), ss: pad(d.getUTCSeconds(), 2),
  };
  return pattern.replace(/yyyy|MM|dd|HH|mm|ss/g, (k) => map[k]);
}

function parseDate(text, tz, pattern) {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(text);
  if (!m) throw new Error('mock parseDate: unsupported ' + pattern);
  return new Date(Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]) - IST_OFFSET_MS);
}

// ---------------------------------------------------------------------------
// Spreadsheet
// ---------------------------------------------------------------------------

function storeValue(v) {
  // Sheets keeps a leading apostrophe as a "text" marker, not as content.
  if (typeof v === 'string' && v.startsWith("'")) return v.slice(1);
  return v === undefined || v === null ? '' : v;
}

class MockRange {
  constructor(sheet, row, col, rows, cols) {
    Object.assign(this, { sheet, row, col, rows, cols });
  }
  getValues() {
    const out = [];
    for (let r = 0; r < this.rows; r++) {
      const line = [];
      for (let c = 0; c < this.cols; c++) line.push(this.sheet._get(this.row + r, this.col + c));
      out.push(line);
    }
    return out;
  }
  getValue() { return this.sheet._get(this.row, this.col); }
  setValues(values) {
    if (values.length !== this.rows || values.some((l) => l.length !== this.cols)) {
      throw new Error(`setValues shape ${values.length}x${values[0] && values[0].length} != ${this.rows}x${this.cols}`);
    }
    values.forEach((line, r) => line.forEach((v, c) => this.sheet._set(this.row + r, this.col + c, storeValue(v))));
    return this;
  }
  setValue(v) {
    for (let r = 0; r < this.rows; r++) for (let c = 0; c < this.cols; c++) this.sheet._set(this.row + r, this.col + c, storeValue(v));
    return this;
  }
  insertCheckboxes() {
    for (let r = 0; r < this.rows; r++) {
      if (this.sheet._get(this.row + r, this.col) === '') this.sheet._set(this.row + r, this.col, false);
    }
    return this;
  }
  setNote(n) { this.sheet.notes[`${this.row},${this.col}`] = n; return this; }
  clearContent() {
    for (let r = 0; r < this.rows; r++) for (let c = 0; c < this.cols; c++) this.sheet._set(this.row + r, this.col + c, '');
    return this;
  }
}

class MockSheet {
  constructor(name) {
    this.name = name;
    this.data = []; // rows of arrays, 1-based access via _get/_set
    this.maxRows = 1000;
    this.notes = {};
    this.writes = 0;
  }
  getName() { return this.name; }
  _get(r, c) {
    const row = this.data[r - 1];
    return row && row[c - 1] !== undefined ? row[c - 1] : '';
  }
  _set(r, c, v) {
    if (r > this.maxRows) throw new Error(`row ${r} beyond max rows ${this.maxRows}`);
    while (this.data.length < r) this.data.push([]);
    this.data[r - 1][c - 1] = v;
    this.writes++;
  }
  getLastRow() {
    for (let i = this.data.length; i > 0; i--) {
      if (this.data[i - 1].some((v) => v !== '' && v !== undefined)) return i;
    }
    return 0;
  }
  getMaxRows() { return this.maxRows; }
  getRange(row, col, rows, cols) {
    if (typeof row === 'string') throw new Error('mock: A1 ranges not supported');
    return new MockRange(this, row, col, rows || 1, cols || 1);
  }
  appendRow(values) {
    const r = this.getLastRow() + 1;
    if (r > this.maxRows) this.maxRows = r;
    values.forEach((v, c) => this._set(r, c + 1, storeValue(v)));
    return this;
  }
  insertRowsAfter(after, n) { this.maxRows += n; return this; }
  deleteRows(start, n) { this.data.splice(start - 1, n); return this; }
  /** Rows as objects keyed by header, for assertions. */
  rowsAsObjects() {
    const headers = this.data[0] || [];
    return this.data.slice(1).filter((r) => r.some((v) => v !== '' && v !== undefined)).map((r) => {
      const o = {};
      headers.forEach((h, i) => { o[h] = r[i] === undefined ? '' : r[i]; });
      return o;
    });
  }
}

class MockSpreadsheet {
  constructor() { this.sheets = {}; }
  getSheetByName(name) { return this.sheets[name] || null; }
  insertSheet(name) { return (this.sheets[name] = new MockSheet(name)); }
}

// ---------------------------------------------------------------------------
// Services
// ---------------------------------------------------------------------------

function createServices() {
  const props = {};
  const cache = {};
  const triggers = [];
  const state = {
    email: 'admin@example.com',
    oauthToken: 'oauth-token-1',
    fetchHandler: null, // (url, params) => {code, body, headers}
    fetchLog: [],
    lockFree: true,
  };
  const ss = new MockSpreadsheet();

  const response = (r) => ({
    getResponseCode: () => r.code,
    getContentText: () => (typeof r.body === 'string' ? r.body : JSON.stringify(r.body || {})),
    getHeaders: () => r.headers || {},
  });
  const doFetch = (url, params) => {
    state.fetchLog.push({ url, params });
    if (!state.fetchHandler) throw new Error('mock: no fetch handler for ' + url);
    return response(state.fetchHandler(url, params || {}));
  };

  const triggerBuilder = (handler) => {
    const t = { handler, kind: null };
    const chain = {
      timeBased: () => chain,
      everyMinutes: (n) => { t.kind = 'every' + n; return chain; },
      after: (ms) => { t.kind = 'after' + ms; return chain; },
      inTimezone: () => chain,
      create: () => { triggers.push(t); return { getHandlerFunction: () => handler }; },
    };
    return chain;
  };

  const globals = {
    console: { log() {}, warn() {}, error() {}, info() {} },
    PropertiesService: {
      getScriptProperties: () => ({
        getProperty: (k) => (k in props ? props[k] : null),
        setProperty: (k, v) => { props[k] = String(v); },
        deleteProperty: (k) => { delete props[k]; },
      }),
    },
    CacheService: {
      getScriptCache: () => ({
        get: (k) => (k in cache ? cache[k] : null),
        put: (k, v) => { cache[k] = String(v); },
        remove: (k) => { delete cache[k]; },
      }),
    },
    LockService: {
      getScriptLock: () => ({ tryLock: () => state.lockFree, releaseLock: () => {} }),
    },
    Session: { getActiveUser: () => ({ getEmail: () => state.email }) },
    ContentService: {
      MimeType: { JSON: 'application/json' },
      createTextOutput: (text) => ({ text, setMimeType() { return this; }, getContent() { return text; } }),
    },
    UrlFetchApp: {
      fetch: doFetch,
      fetchAll: (requests) => requests.map((r) => doFetch(r.url, r)),
    },
    ScriptApp: {
      getOAuthToken: () => state.oauthToken,
      getProjectTriggers: () => triggers.map((t) => ({ getHandlerFunction: () => t.handler, _t: t })),
      deleteTrigger: (tr) => { const i = triggers.indexOf(tr._t); if (i >= 0) triggers.splice(i, 1); },
      newTrigger: triggerBuilder,
    },
    SpreadsheetApp: {
      getActiveSpreadsheet: () => ss,
      getUi: () => ({ alert() {}, ButtonSet: {}, Button: {} }),
    },
    Utilities: {
      DigestAlgorithm: { SHA_256: 'sha256' },
      Charset: { UTF_8: 'utf8' },
      base64Decode: (s) => toSigned(Buffer.from(s, 'base64')),
      base64EncodeWebSafe: (v) => Buffer.from(Array.isArray(v) ? toBuffer(v) : Buffer.from(String(v))).toString('base64')
        .replace(/\+/g, '-').replace(/\//g, '_'),
      newBlob: (bytes) => ({ getDataAsString: () => toBuffer(bytes).toString('utf8') }),
      computeDigest: (alg, text) => toSigned(crypto.createHash('sha256').update(String(text), 'utf8').digest()),
      computeRsaSha256Signature: (input, key) => toSigned(crypto.sign('sha256', Buffer.from(input), key)),
      formatDate,
      parseDate,
      sleep() {},
    },
  };
  return { globals, props, cache, triggers, state, ss };
}

module.exports = { createServices, MockSheet, toSigned };
