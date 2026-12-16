import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_site.dart';
import '../models/site_settings.dart';

/// Privacy choices for the whole app and for each link, and a count of the
/// redirects LinkBank stopped. Everything stays in the app's own storage on
/// this device (and in its Android backup); nothing is sent anywhere.
class PrivacyStore extends ChangeNotifier {
  PrivacyStore._();

  static final PrivacyStore instance = PrivacyStore._();

  static const String _globalKey = 'privacy_v1';
  static const String _sitePrefix = 'site_settings_v1:';
  static const String _blockedKey = 'blocked_redirects_v1';

  /// Stopped redirects are counted over this many days.
  static const Duration statsWindow = Duration(days: 30);
  static const int _maxStamps = 500;

  SharedPreferences? _prefs;

  bool _blockAds = true;
  bool _blockThirdPartyCookies = false;
  bool _clearCookiesOnClose = false;
  final Map<String, SiteSettings> _sites = {};

  /// Site id → times (ms) a redirect was stopped.
  Map<String, List<int>> _blocked = {};

  /// Master switch: off turns ad and tracker blocking off for every link.
  bool get blockAds => _blockAds;

  /// Cookies set by other sites inside a page (Android).
  bool get blockThirdPartyCookies => _blockThirdPartyCookies;

  bool get clearCookiesOnClose => _clearCookiesOnClose;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('PrivacyStore: storage unavailable ($e)');
      return;
    }
    final raw = _prefs?.getString(_globalKey);
    if (raw != null) {
      try {
        final m = jsonDecode(raw);
        if (m is Map) {
          _blockAds = m['ads'] is bool ? m['ads'] as bool : true;
          _blockThirdPartyCookies = m['thirdParty'] == true;
          _clearCookiesOnClose = m['clearOnClose'] == true;
        }
      } catch (_) {}
    }
    final stats = _prefs?.getString(_blockedKey);
    if (stats != null) {
      try {
        final m = jsonDecode(stats);
        if (m is Map) {
          _blocked = {
            for (final e in m.entries)
              if (e.key is String && e.value is List)
                e.key as String: [
                  for (final t in e.value as List)
                    if (t is int) t,
                ],
          };
        }
      } catch (_) {}
    }
    _prune();
  }

  Future<void> _saveGlobal() async {
    notifyListeners();
    await _prefs?.setString(
      _globalKey,
      jsonEncode({
        'ads': _blockAds,
        'thirdParty': _blockThirdPartyCookies,
        'clearOnClose': _clearCookiesOnClose,
      }),
    );
  }

  Future<void> setBlockAds(bool v) async {
    _blockAds = v;
    await _saveGlobal();
  }

  Future<void> setBlockThirdPartyCookies(bool v) async {
    _blockThirdPartyCookies = v;
    await _saveGlobal();
  }

  Future<void> setClearCookiesOnClose(bool v) async {
    _clearCookiesOnClose = v;
    await _saveGlobal();
  }

  // ---- Per link ----

  SiteSettings settingsFor(SavedSite site) {
    final cached = _sites[site.id];
    if (cached != null) return cached;
    final fallback = SiteSettings.defaultsFor(isPrimeshows: site.isPrimeshows);
    final raw = _prefs?.getString('$_sitePrefix${site.id}');
    SiteSettings s = fallback;
    if (raw != null) {
      try {
        s = SiteSettings.fromJson(jsonDecode(raw), fallback: fallback);
      } catch (_) {}
    }
    return _sites[site.id] = s;
  }

  /// Ads and trackers are blocked on [site] right now (both switches on).
  bool blocksAdsOn(SavedSite site) => _blockAds && settingsFor(site).blockAds;

  Future<void> saveSettings(String siteId, SiteSettings settings) async {
    _sites[siteId] = settings;
    notifyListeners();
    await _prefs?.setString(
      '$_sitePrefix$siteId',
      jsonEncode(settings.toJson()),
    );
  }

  /// Forget a deleted link.
  Future<void> removeSite(String siteId) async {
    _sites.remove(siteId);
    _blocked.remove(siteId);
    notifyListeners();
    await _prefs?.remove('$_sitePrefix$siteId');
    await _saveBlocked();
  }

  // ---- Stopped redirects ----

  Future<void> recordBlockedRedirect(String siteId) async {
    final list = _blocked.putIfAbsent(siteId, () => []);
    list.add(DateTime.now().millisecondsSinceEpoch);
    if (list.length > _maxStamps) list.removeRange(0, list.length - _maxStamps);
    notifyListeners();
    await _saveBlocked();
  }

  /// Redirects stopped in the last [statsWindow], for one link or all.
  int blockedRedirects({String? siteId}) {
    _prune();
    if (siteId != null) return _blocked[siteId]?.length ?? 0;
    return _blocked.values.fold(0, (n, l) => n + l.length);
  }

  void _prune() {
    final since = DateTime.now().subtract(statsWindow).millisecondsSinceEpoch;
    for (final l in _blocked.values) {
      l.removeWhere((t) => t < since);
    }
    _blocked.removeWhere((_, l) => l.isEmpty);
  }

  Future<void> _saveBlocked() async {
    await _prefs?.setString(_blockedKey, jsonEncode(_blocked));
  }

  /// Number of redirect rules across all links.
  int ruleCount(Iterable<SavedSite> sites) =>
      sites.fold(0, (n, s) => n + settingsFor(s).rules.length);

  /// Back to a fresh install: every choice and count.
  Future<void> eraseAll() async {
    final keys = _prefs?.getKeys() ?? const <String>{};
    for (final k in keys) {
      if (k.startsWith(_sitePrefix)) await _prefs?.remove(k);
    }
    _sites.clear();
    _blocked = {};
    await _prefs?.remove(_blockedKey);
    _blockAds = true;
    _blockThirdPartyCookies = false;
    _clearCookiesOnClose = false;
    await _saveGlobal();
  }
}
