/// Page script for websites other than Primeshows: reads the site's own
/// menu so its pages can become the app's tabs, and hides the site's menu
/// bar when it is fixed to the bottom of the screen (the app's tab bar takes
/// its place).
///
/// `window.__lbNav.scan()` resolves to JSON:
/// `{bar: [...], menu: [...], shortcuts: [...]}`, each a list of
/// `{label, path}` on this host. `window.__lbNav.setHide(bool)` turns the
/// hiding on or off.
///
/// Written in ES5 so it also runs on older TV WebViews.
class SiteNavJs {
  SiteNavJs._();

  static String source({required bool hideSiteBar}) =>
      _source.replaceFirst('__HIDE__', hideSiteBar ? 'true' : 'false');

  /// Hide or show the site's bottom bar on the open page.
  static String setHide(bool hide) =>
      'window.__lbNav && window.__lbNav.setHide(${hide ? 'true' : 'false'});';

  static const String scanFunctionBody =
      'if (!window.__lbNav) return null; return await window.__lbNav.scan();';

  static const String _source = r'''
(function () {
  if (window.__lbNav) return;
  var HIDE = __HIDE__;
  var ATTR = 'data-lb-site-bar';
  var CLS = 'lb-hide-site-bar';
  var MAX_LABEL = 24;

  var style = document.createElement('style');
  style.textContent = 'html.' + CLS + ' [' + ATTR + ']{display:none !important;}';
  (document.head || document.documentElement).appendChild(style);

  function clean(s) { return (s || '').replace(/\s+/g, ' ').trim(); }

  function labelOf(a) {
    var t = clean(a.getAttribute('aria-label')) || clean(a.textContent) ||
      clean(a.getAttribute('title'));
    if (!t) {
      var img = a.querySelector('img[alt]');
      if (img) t = clean(img.getAttribute('alt'));
    }
    return t;
  }

  function pageOf(href, label, base) {
    if (!label || label.length > MAX_LABEL) return null;
    if (/^(log ?out|sign ?out)$/i.test(label)) return null;
    var u;
    try { u = new URL(href, base || location.href); } catch (e) { return null; }
    if (u.host !== location.host) return null;
    if (u.protocol !== 'http:' && u.protocol !== 'https:') return null;
    return { label: label, path: u.pathname + u.search };
  }

  function linksIn(el, max) {
    var out = [], seen = {};
    var as = el.querySelectorAll('a[href]');
    for (var i = 0; i < as.length && out.length < max; i++) {
      var raw = as[i].getAttribute('href') || '';
      if (raw.charAt(0) === '#' || /^(javascript|mailto|tel|sms):/i.test(raw)) continue;
      var l = pageOf(as[i].href, labelOf(as[i]));
      if (!l || seen[l.path]) continue;
      seen[l.path] = 1;
      out.push(l);
    }
    return out;
  }

  // A menu bar fixed to the bottom: full width, short, a few links, and
  // little text (so cookie banners don't count).
  function isBar(el) {
    if (!el || el === document.body || el === document.documentElement) return false;
    var cs = getComputedStyle(el);
    if (cs.position !== 'fixed' && cs.position !== 'sticky') return false;
    var r = el.getBoundingClientRect(), vw = innerWidth, vh = innerHeight;
    if (r.width < vw * 0.6 || r.height > Math.min(160, vh * 0.3)) return false;
    if (r.bottom < vh - 4) return false;
    if (clean(el.textContent).length > 240) return false;
    return el.querySelectorAll('a[href],button,[role=tab],[role=link]').length >= 3;
  }

  function findBar() {
    if (!document.elementsFromPoint) return null;
    var xs = [0.2, 0.5, 0.8];
    for (var i = 0; i < xs.length; i++) {
      var stack = document.elementsFromPoint(innerWidth * xs[i], innerHeight - 6);
      for (var j = 0; j < stack.length; j++) {
        if (isBar(stack[j])) return stack[j];
      }
    }
    return null;
  }

  function marked() { return document.querySelector('[' + ATTR + ']'); }

  // Only a bar whose links the app can show as tabs is hidden.
  var tries = 0, lastUrl = location.href;
  function applyHide() {
    var root = document.documentElement;
    if (!HIDE) { root.classList.remove(CLS); return; }
    if (location.href !== lastUrl) { lastUrl = location.href; tries = 0; }
    if (!marked() && tries < 20) {
      tries++;
      var bar = findBar();
      if (bar && linksIn(bar, 8).length >= 2) bar.setAttribute(ATTR, '');
    }
    root.classList.add(CLS);
  }

  // The main menu: the first <nav> (outside the footer) with 3 or more
  // pages, or else the header.
  function menuLinks() {
    var groups = [document.querySelectorAll('nav,[role=navigation]'),
      document.querySelectorAll('header')];
    for (var g = 0; g < groups.length; g++) {
      for (var i = 0; i < groups[g].length; i++) {
        var el = groups[g][i];
        if (el.closest && el.closest('footer')) continue;
        var ls = linksIn(el, 16);
        if (ls.length >= 3) return ls.slice(0, 16);
      }
    }
    return [];
  }

  // Shortcuts the site lists in its web app manifest.
  function shortcuts() {
    var m = document.querySelector('link[rel=manifest]');
    if (!m || !window.fetch) return Promise.resolve([]);
    return fetch(m.href, { credentials: 'same-origin' })
      .then(function (r) { return r.json(); })
      .then(function (j) {
        var out = [], list = (j && j.shortcuts) || [];
        for (var i = 0; i < list.length && out.length < 8; i++) {
          var s = list[i] || {};
          var l = pageOf(s.url, clean(s.short_name || s.name), m.href);
          if (l) out.push(l);
        }
        return out;
      })
      .catch(function () { return []; });
  }

  window.__lbNav = {
    scan: function () {
      var bar = marked() || findBar();
      var barLinks = bar ? linksIn(bar, 8) : [];
      if (barLinks.length < 2) barLinks = [];
      var menu = menuLinks();
      return shortcuts().then(function (sc) {
        return JSON.stringify({ bar: barLinks, menu: menu, shortcuts: sc });
      });
    },
    setHide: function (on) { HIDE = !!on; tries = 0; applyHide(); }
  };

  var timer = null;
  function later() {
    if (timer || !HIDE) return;
    timer = setTimeout(function () { timer = null; applyHide(); }, 500);
  }
  function start() {
    applyHide();
    try {
      new MutationObserver(later).observe(document.body, { childList: true, subtree: true });
    } catch (e) {}
  }
  if (document.body) start();
  else document.addEventListener('DOMContentLoaded', start);
  window.addEventListener('load', applyHide);
})();
''';
}
