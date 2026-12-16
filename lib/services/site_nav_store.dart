import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/site_nav.dart';

/// Each website's tabs, saved per link.
///
/// Kept in the same SharedPreferences file as the links, so Android backup
/// restores the tabs with them.
class SiteNavStore {
  SiteNavStore._();

  static const String _prefix = 'site_nav_v1:';

  static SharedPreferences? _prefs;

  /// Call once before the app starts.
  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('SiteNavStore: storage unavailable ($e)');
    }
  }

  static SiteNav load(String siteId) {
    final raw = _prefs?.getString('$_prefix$siteId');
    if (raw == null) return const SiteNav();
    try {
      return SiteNav.fromJson(jsonDecode(raw));
    } catch (_) {
      return const SiteNav();
    }
  }

  static Future<void> save(String siteId, SiteNav nav) async {
    await _prefs?.setString('$_prefix$siteId', jsonEncode(nav.toJson()));
  }

  /// Forget a deleted link's tabs.
  static Future<void> remove(String siteId) async {
    await _prefs?.remove('$_prefix$siteId');
  }
}
