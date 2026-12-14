import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/saved_site.dart';
import 'privacy_store.dart';
import 'site_icons.dart';
import 'site_nav_store.dart';

/// Result of adding/updating a site.
enum SiteSaveResult { saved, invalidUrl, duplicate, notFound }

/// Saved websites, stored locally on the device (SharedPreferences).
class SiteStore extends ChangeNotifier {
  SiteStore();

  /// The app's links, shared by the Lobby and every open site.
  static final SiteStore instance = SiteStore();

  static const String _sitesKey = 'saved_sites_v1';

  List<SavedSite> _sites = const [];
  bool _loaded = false;

  List<SavedSite> get sites => List.unmodifiable(_sites);
  bool get isLoaded => _loaded;

  /// Primeshows. It is never added to the list automatically; primeshows.org
  /// deep links still open it when the user hasn't saved it.
  static SavedSite get defaultSite => const SavedSite(
    id: 'default-primeshows',
    name: AppConfig.appName,
    url: AppConfig.homeUrl,
  );

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sitesKey);
      var sites = <SavedSite>[];
      if (raw != null && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            sites = decoded
                .map(SavedSite.fromJson)
                .whereType<SavedSite>()
                .toList();
          }
        } catch (e) {
          debugPrint('SiteStore: could not read saved sites ($e)');
        }
      }
      // A new install starts with an empty list (the Lobby shows its empty
      // state). Installs that already saved Primeshows keep it.
      _sites = sites;
    } catch (e) {
      debugPrint('SiteStore: storage unavailable ($e)');
      _sites = const [];
    }
    _loaded = true;
    notifyListeners();
  }

  /// The link [add] saved last (to store its settings under its id).
  SavedSite? lastAdded;

  Future<SiteSaveResult> add({
    required String name,
    required String url,
    String? folder,
  }) async {
    final normalized = normalizeUrl(url);
    if (normalized == null) return SiteSaveResult.invalidUrl;
    if (containsUrl(normalized)) return SiteSaveResult.duplicate;
    // Unique even when two links are added within the clock's resolution.
    var stamp = DateTime.now().microsecondsSinceEpoch;
    while (byId('$stamp') != null) {
      stamp++;
    }
    final site = SavedSite(
      id: '$stamp',
      name: name.trim().isEmpty ? defaultNameFor(normalized) : name.trim(),
      url: normalized,
      folder: cleanFolder(folder),
    );
    _sites = [..._sites, site];
    lastAdded = site;
    await _persist();
    return SiteSaveResult.saved;
  }

  Future<SiteSaveResult> update(
    String id, {
    required String name,
    required String url,
    String? folder,
  }) async {
    final index = _sites.indexWhere((s) => s.id == id);
    if (index < 0) return SiteSaveResult.notFound;
    final normalized = normalizeUrl(url);
    if (normalized == null) return SiteSaveResult.invalidUrl;
    if (containsUrl(normalized, exceptId: id)) return SiteSaveResult.duplicate;
    final f = cleanFolder(folder);
    final updated = _sites[index].copyWith(
      name: name.trim().isEmpty ? defaultNameFor(normalized) : name.trim(),
      url: normalized,
      folder: f,
      clearFolder: f == null,
    );
    _sites = [..._sites]..[index] = updated;
    await _persist();
    return SiteSaveResult.saved;
  }

  Future<void> _replace(String id, SavedSite Function(SavedSite) change) async {
    final index = _sites.indexWhere((s) => s.id == id);
    if (index < 0) return;
    _sites = [..._sites]..[index] = change(_sites[index]);
    await _persist();
  }

  Future<void> setPinned(String id, bool pinned) =>
      _replace(id, (s) => s.copyWith(pinned: pinned));

  /// Remembers when a link was opened, for "Recently opened".
  Future<void> markOpened(String id, {DateTime? at}) =>
      _replace(id, (s) => s.copyWith(lastOpened: at ?? DateTime.now()));

  /// Takes every link out of "Recently opened".
  Future<void> clearHistory() async {
    _sites = [
      for (final s in _sites)
        SavedSite(
          id: s.id,
          name: s.name,
          url: s.url,
          folder: s.folder,
          pinned: s.pinned,
        ),
    ];
    await _persist();
  }

  /// Folder names in use, A–Z.
  List<String> get folders {
    final names = {for (final s in _sites) ?s.folder}.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  List<SavedSite> get pinned => [
    for (final s in _sites)
      if (s.pinned) s,
  ];

  /// Opened links, most recent first.
  List<SavedSite> recent({int limit = 3}) {
    final opened = [
      for (final s in _sites)
        if (s.lastOpened != null) s,
    ]..sort((a, b) => b.lastOpened!.compareTo(a.lastOpened!));
    return opened.take(limit).toList();
  }

  /// "  work " → "Work"-style trim; empty → null.
  static String? cleanFolder(String? folder) {
    final f = folder?.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (f == null || f.isEmpty) return null;
    return f.length > 24 ? f.substring(0, 24) : f;
  }

  Future<void> remove(String id) async {
    _sites = _sites.where((s) => s.id != id).toList();
    await _persist();
    await SiteNavStore.remove(id);
    await SiteIcons.instance.remove(id);
    await PrivacyStore.instance.removeSite(id);
  }

  /// Deletes every link and what was stored for it.
  Future<void> removeAll() async {
    for (final s in List.of(_sites)) {
      await SiteNavStore.remove(s.id);
      await SiteIcons.instance.remove(s.id);
      await PrivacyStore.instance.removeSite(s.id);
    }
    _sites = const [];
    await _persist();
  }

  SavedSite? byId(String id) {
    for (final s in _sites) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// The saved site that owns [host], if any.
  SavedSite? siteForHost(String host) {
    for (final s in _sites) {
      if (s.ownsHost(host)) return s;
    }
    return null;
  }

  bool containsUrl(String normalizedUrl, {String? exceptId}) {
    final key = _compareKey(normalizedUrl);
    return _sites.any((s) => s.id != exceptId && _compareKey(s.url) == key);
  }

  Future<void> _persist() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sitesKey, _encode(_sites));
    } catch (e) {
      debugPrint('SiteStore: could not save ($e)');
    }
  }

  static String _encode(List<SavedSite> sites) =>
      jsonEncode(sites.map((s) => s.toJson()).toList());

  /// `HTTPS://WWW.Example.com/` and `https://example.com` count as the same.
  static String _compareKey(String url) {
    final u = Uri.tryParse(url);
    if (u == null) return url;
    var host = u.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    var path = u.path;
    if (path.endsWith('/')) path = path.substring(0, path.length - 1);
    final query = u.hasQuery ? '?${u.query}' : '';
    final port = u.hasPort ? ':${u.port}' : '';
    return '$host$port$path$query';
  }

  static final RegExp _hostPattern = RegExp(
    r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$',
  );

  /// Turns user input into a clean http(s) URL, or `null` if it isn't one.
  ///
  /// `example.com` → `https://example.com/`,
  /// `http://192.168.1.5:8080/app` stays as is.
  static String? normalizeUrl(String input) {
    var text = input.trim();
    if (text.isEmpty || text.contains(' ')) return null;
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(text)) {
      text = 'https://$text';
    }
    final uri = Uri.tryParse(text);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    final host = uri.host.toLowerCase();
    if (host.isEmpty || !_hostPattern.hasMatch(host)) return null;
    // Needs a dot (example.com) unless it's localhost.
    if (!host.contains('.') && host != 'localhost') return null;
    final cleaned = uri.replace(
      scheme: scheme,
      host: host,
      path: uri.path.isEmpty ? '/' : uri.path,
    );
    return cleaned.toString();
  }

  /// `https://www.my-site.com/` → `My-site`.
  static String defaultNameFor(String url) {
    var host = Uri.tryParse(url)?.host ?? url;
    if (host.startsWith('www.')) host = host.substring(4);
    final first = host.split('.').first;
    if (first.isEmpty) return host;
    return first[0].toUpperCase() + first.substring(1);
  }
}
