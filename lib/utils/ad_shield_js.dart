import 'dart:convert';

import 'ad_block.dart';

/// Keeps ad blocking from being noticed.
///
/// Sites check whether their ad scripts loaded; when [AdBlock] stops them,
/// some cover the page with an "AdBlock detected" box. This script, run before
/// the page's own, makes blocked ads look loaded:
///
/// * a blocked ad script, image or frame reports "loaded", not "failed";
/// * `fetch` and XMLHttpRequest calls to ad servers answer with an empty page;
/// * the ad libraries pages call (`adsbygoogle`, `googletag`) and the common
///   detectors (FuckAdBlock, BlockAdBlock) are stand-ins that see no blocker.
///
/// If a box still appears, one whose words say an ad blocker was found, it is
/// taken off with its backdrop, and the page scrolls again.
abstract final class AdShieldJs {
  static String source() =>
      _template.replaceFirst('__AD_DOMAINS__', jsonEncode(AdBlock.domains));

  static const String _template = r'''
(function () {
  if (window.__lbAdShield) return;
  window.__lbAdShield = true;

  var AD = __AD_DOMAINS__;
  function isAd(u) {
    if (!u) return false;
    try {
      var h = new URL(String(u), location.href).hostname.toLowerCase();
      for (var i = 0; i < AD.length; i++) {
        var d = AD[i];
        if (h === d || h.slice(-d.length - 1) === '.' + d) return true;
      }
    } catch (e) {}
    return false;
  }
  function soon(fn) { setTimeout(fn, 20); }

  // 1. A blocked ad element "loads" instead of failing.
  window.addEventListener('error', function (e) {
    var t = e.target;
    if (!t || t === window || !t.tagName) return;
    var tag = t.tagName;
    if (tag !== 'SCRIPT' && tag !== 'IMG' && tag !== 'IFRAME' && tag !== 'LINK') return;
    if (!isAd(t.src || t.href)) return;
    e.stopImmediatePropagation();
    e.preventDefault();
    soon(function () {
      try { t.dispatchEvent(new Event('load')); } catch (x) {}
    });
  }, true);

  // 2. fetch and XMLHttpRequest to ad servers get an empty answer.
  var realFetch = window.fetch;
  if (realFetch) {
    window.fetch = function (input, init) {
      var u = typeof input === 'string' ? input : (input && input.url);
      if (isAd(u)) {
        return Promise.resolve(new Response('', {
          status: 200,
          headers: { 'Content-Type': 'text/plain' }
        }));
      }
      return realFetch.apply(this, arguments);
    };
  }
  var XP = window.XMLHttpRequest && XMLHttpRequest.prototype;
  if (XP) {
    var open = XP.open, send = XP.send;
    XP.open = function (m, u) {
      this.__lbAd = isAd(u);
      return open.apply(this, arguments);
    };
    XP.send = function () {
      if (!this.__lbAd) return send.apply(this, arguments);
      var x = this;
      var fake = { readyState: 4, status: 200, statusText: 'OK',
                   responseText: '', response: '' };
      for (var k in fake) {
        try { Object.defineProperty(x, k, { value: fake[k], configurable: true }); }
        catch (e) {}
      }
      soon(function () {
        ['readystatechange', 'load', 'loadend'].forEach(function (type) {
          try { x.dispatchEvent(new Event(type)); } catch (e) {}
        });
      });
    };
  }

  // 3. Stand-ins for ad libraries and blocker detectors.
  function chain() {
    var fn = function () { return proxy; };
    var proxy = new Proxy(fn, {
      get: function (t, k) {
        if (k === 'then' || typeof k === 'symbol') return undefined;
        return fn;
      },
      apply: function () { return proxy; }
    });
    return proxy;
  }
  try {
    var ads = [];
    ads.loaded = true;
    ads.push = function () { return 1; };
    window.adsbygoogle = ads;
  } catch (e) {}
  try {
    var run = function (f) { try { if (typeof f === 'function') f(); } catch (e) {} return 1; };
    var tag = {
      cmd: { push: run },
      apiReady: true,
      pubadsReady: true,
      pubads: function () { return chain(); },
      defineSlot: function () { return chain(); },
      defineOutOfPageSlot: function () { return chain(); },
      sizeMapping: function () { return chain(); },
      companionAds: function () { return chain(); },
      content: function () { return chain(); },
      enableServices: function () {},
      display: function () {},
      destroySlots: function () { return true; }
    };
    window.googletag = new Proxy(tag, {
      get: function (t, k) { return k in t ? t[k] : chain(); }
    });
  } catch (e) {}
  function Detector() {}
  Detector.prototype = {
    check: function () { this.emitEvent(false); return false; },
    emitEvent: function (found) {
      var list = found ? [] : (this._clean || []);
      list.forEach(function (f) { try { f(); } catch (e) {} });
      return this;
    },
    clearEvent: function () {},
    on: function (found, f) { return found ? this : this.onNotDetected(f); },
    onDetected: function () { return this; },
    onNotDetected: function (f) {
      (this._clean = this._clean || []).push(f);
      soon(function () { try { f(); } catch (e) {} });
      return this;
    },
    setOption: function () { return this; }
  };
  ['fuckAdBlock', 'blockAdBlock', 'sniffAdBlock'].forEach(function (name) {
    var one = new Detector();
    try {
      Object.defineProperty(window, name, {
        get: function () { return one; }, set: function () {}, configurable: true
      });
    } catch (e) {}
  });
  ['FuckAdBlock', 'BlockAdBlock'].forEach(function (name) {
    try {
      Object.defineProperty(window, name, {
        get: function () { return Detector; }, set: function () {}, configurable: true
      });
    } catch (e) {}
  });
  window.canRunAds = true;
  window.isAdBlockActive = false;

  // 4. A box that still says an ad blocker was found is taken off.
  var WALL = /(ad\s?-?block(er)?s?|ad\s?-?blocking|content blocker)[^.]{0,40}(detected|enabled|active|found|is on|turned on|installed)|(disable|turn off|pause|deactivate|whitelist|allowlist)[^.]{0,30}ad\s?-?block|using an? ad\s?-?block/i;

  function covering(el) {
    var r = el.getBoundingClientRect();
    return r.width >= innerWidth * 0.9 && r.height >= innerHeight * 0.9;
  }
  // The box around the words: the outermost layer laid over the page that is
  // still only a box (little text, no video), never a site that is itself
  // laid out as a fixed layer.
  function wallOf(start) {
    var el = start, layers = [];
    while (el && el !== document.body && el !== document.documentElement) {
      var cs = getComputedStyle(el);
      if (cs.position === 'fixed' || cs.position === 'sticky' ||
          (cs.position === 'absolute' && (parseInt(cs.zIndex, 10) || 0) >= 100)) {
        layers.push(el);
      }
      el = el.parentElement;
    }
    for (var i = layers.length - 1; i >= 0; i--) {
      var l = layers[i];
      if ((l.textContent || '').length < 1500 && !l.querySelector('video')) return l;
    }
    return null;
  }
  function removeBackdrops() {
    var all = document.body ? document.body.querySelectorAll('div,section') : [];
    for (var i = 0; i < all.length; i++) {
      var el = all[i];
      if ((el.innerText || '').trim().length > 10) continue;
      var cs = getComputedStyle(el);
      if (cs.position !== 'fixed') continue;
      if ((parseInt(cs.zIndex, 10) || 0) < 10) continue;
      if (el.querySelector('video,iframe,img,canvas')) continue;
      if (covering(el)) el.remove();
    }
  }
  function unlock() {
    [document.documentElement, document.body].forEach(function (el) {
      if (!el) return;
      if (getComputedStyle(el).overflowY === 'hidden') {
        el.style.setProperty('overflow', 'auto', 'important');
      }
      el.style.removeProperty('filter');
      el.classList.remove('modal-open', 'no-scroll', 'noscroll', 'overflow-hidden');
    });
  }
  function sweep(root) {
    if (!root || !document.body) return;
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    var hits = [], n;
    while ((n = walker.nextNode())) {
      var text = n.nodeValue;
      if (text && text.length < 400 && WALL.test(text)) hits.push(n.parentElement);
    }
    // Words split over several tags ("AdBlock <b>Detected</b>").
    if (root.querySelectorAll) {
      var heads = root.querySelectorAll('h1,h2,h3,h4,p');
      for (var i = 0; i < heads.length; i++) {
        var t = heads[i].textContent || '';
        if (t.length < 400 && WALL.test(t)) hits.push(heads[i]);
      }
    }
    var removed = false;
    hits.forEach(function (el) {
      var wall = el && el.isConnected && wallOf(el);
      if (wall) { wall.remove(); removed = true; }
    });
    if (removed) { removeBackdrops(); unlock(); }
  }

  var pending = [], timer = null;
  function queue(node) {
    pending.push(node);
    if (timer) return;
    timer = setTimeout(function () {
      var list = pending; pending = []; timer = null;
      list.forEach(function (el) { if (el.isConnected) sweep(el); });
    }, 300);
  }
  new MutationObserver(function (records) {
    for (var i = 0; i < records.length; i++) {
      var r = records[i];
      for (var j = 0; j < r.addedNodes.length; j++) {
        var node = r.addedNodes[j];
        var el = node.nodeType === 1 ? node : node.parentElement;
        if (el && el.tagName !== 'SCRIPT' && el.tagName !== 'STYLE') queue(el);
      }
    }
  }).observe(document.documentElement, { childList: true, subtree: true });
  document.addEventListener('DOMContentLoaded', function () { sweep(document.body); });
  window.addEventListener('load', function () { sweep(document.body); });
})();
''';
}
