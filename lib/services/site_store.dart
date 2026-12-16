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

typedef BackupLink = ({
  String name,
  String url,
  String? folder,
  bool pinned,
  String? startPage,
});

typedef BackupImportResult = ({int added, int skipped});

/// Saved websites, stored locally on the device (SharedPreferences).
class SiteStore extends ChangeNotifier {
  SiteStore();

  /// The app's links, shared by the Lobby and every open site.
  static final SiteStore instance = SiteStore();

  static const String _sitesKey = 'saved_sites_v1';

  List<SavedSite> _sites = const [];
  bool _loaded = false;
  Future<void> _pendingWrite = Future<void>.value();

  List<SavedSite> get sites => List.unmodifiable(_sites);
  bool get isLoaded => _loaded;

  /// Back to a fresh store. A widget test's futures stop completing when it
  /// ends, so the next test must not queue behind its last write.
  @visibleForTesting
  void resetForTest() {
    _sites = const [];
    _loaded = false;
    lastAdded = null;
    _pendingWrite = Future<void>.value();
  }

  /// Primeshows. It is never added to the list automatically; primeshows.org
  /// deep links still open it when the user hasn't saved it.
  static SavedSite get defaultSite => const SavedSite(
    id: 'default-primeshows',
    name: AppConfig.appName,
    url: AppConfig.homeUrl,
  );

  Future<T> _write<T>(Future<T> Function() action) {
    final result = _pendingWrite.then((_) => action());
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> load() => _write(() async {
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
  });

  /// The link [add] saved last (to store its settings under its id).
  SavedSite? lastAdded;

  Future<SiteSaveResult> add({
    required String name,
    required String url,
    String? folder,
    String? startPage,
  }) => _write(() async {
    final normalized = normalizeUrl(url);
    if (normalized == null) return SiteSaveResult.invalidUrl;
    if (containsUrl(normalized)) return SiteSaveResult.duplicate;
    // Unique even when two links are added within the clock's resolution.
    var stamp = DateTime.now().microsecondsSinceEpoch;
    while (byId('$stamp') != null) {
      stamp++;
    }
    var site = SavedSite(
      id: '$stamp',
      name: name.trim().isEmpty ? defaultNameFor(normalized) : name.trim(),
      url: normalized,
      folder: cleanFolder(folder),
    );
    site = site.copyWith(startPage: site.validStartPage(startPage));
    _sites = [..._sites, site];
    lastAdded = site;
    await _persist();
    return SiteSaveResult.saved;
  });

  Future<SiteSaveResult> update(
    String id, {
    required String name,
    required String url,
    String? folder,
    String? startPage,
  }) => _write(() async {
    final index = _sites.indexWhere((s) => s.id == id);
    if (index < 0) return SiteSaveResult.notFound;
    final normalized = normalizeUrl(url);
    if (normalized == null) return SiteSaveResult.invalidUrl;
    if (containsUrl(normalized, exceptId: id)) return SiteSaveResult.duplicate;
    final f = cleanFolder(folder);
    final existing = _sites[index];
    var updated = existing.copyWith(
      name: name.trim().isEmpty ? defaultNameFor(normalized) : name.trim(),
      url: normalized,
      folder: f,
      clearFolder: f == null,
    );
    final validatedPage = updated.validStartPage(
      startPage ?? existing.startPage,
    );
    updated = updated.copyWith(
      startPage: validatedPage,
      clearStartPage: validatedPage == null,
    );
    _sites = [..._sites]..[index] = updated;
    await _persist();
    return SiteSaveResult.saved;
  });

  Future<void> _replace(String id, SavedSite Function(SavedSite) change) =>
      _write(() async {
        final index = _sites.indexWhere((s) => s.id == id);
        if (index < 0) return;
        _sites = [..._sites]..[index] = change(_sites[index]);
        await _persist();
      });

  Future<void> setPinned(String id, bool pinned) =>
      _replace(id, (s) => s.copyWith(pinned: pinned));

  Future<void> movePinned(String id, int offset) => _write(() async {
    final ordered = pinned;
    final from = ordered.indexWhere((site) => site.id == id);
    final to = from + offset;
    if (from < 0 || to < 0 || to >= ordered.length || from == to) return;
    ordered.insert(to, ordered.removeAt(from));
    final ranks = {for (final (index, site) in ordered.indexed) site.id: index};
    await _commitSites([
      for (final site in _sites)
        if (ranks[site.id] case final int rank)
          site.copyWith(pinOrder: rank)
        else
          site,
    ]);
  });

  Future<bool> setStartPage(String id, String value) => _write(() async {
    final index = _sites.indexWhere((site) => site.id == id);
    if (index < 0) return false;
    final site = _sites[index];
    final page = site.validStartPage(value);
    if (page == null) return false;
    await _commitSites([..._sites]..[index] = site.copyWith(startPage: page));
    return true;
  });

  /// Remembers when a link was opened, for "Recently opened".
  Future<void> markOpened(String id, {DateTime? at}) =>
      _replace(id, (s) => s.copyWith(lastOpened: at ?? DateTime.now()));

  /// Takes every link out of "Recently opened".
  Future<void> clearHistory() => _write(() async {
    _sites = [
      for (final s in _sites)
        SavedSite(
          id: s.id,
          name: s.name,
          url: s.url,
          folder: s.folder,
          pinned: s.pinned,
          pinOrder: s.pinOrder,
          startPage: s.startPage,
        ),
    ];
    await _persist();
  });

  /// Merges an entire valid backup in one write. Existing links take priority.
  Future<BackupImportResult> importLinks(
    List<BackupLink> links,
  ) => _write(() async {
    if (!_loaded) throw StateError('Saved links have not been loaded.');
    final keys = {for (final site in _sites) _compareKey(site.url)};
    final ids = {for (final site in _sites) site.id};
    final imported = <SavedSite>[];
    var nextId = DateTime.now().microsecondsSinceEpoch;
    for (final link in links) {
      final url = normalizeUrl(link.url);
      if (url == null || Uri.parse(url).userInfo.isNotEmpty) {
        throw const FormatException(
          'The backup contains an invalid website address.',
        );
      }
      while (!ids.add('$nextId')) {
        nextId++;
      }
      final site = SavedSite(
        id: '$nextId',
        name: link.name.trim().isEmpty ? defaultNameFor(url) : link.name.trim(),
        url: url,
        folder: cleanFolder(link.folder),
        pinned: link.pinned,
      );
      final startPage = site.validStartPage(link.startPage);
      if (link.startPage != null && startPage == null) {
        throw const FormatException(
          'The backup contains an invalid start page.',
        );
      }
      if (keys.add(_compareKey(url))) {
        imported.add(site.copyWith(startPage: startPage));
      }
    }
    if (imported.isNotEmpty) {
      await _commitSites([..._sites, ...imported]);
    }
    return (added: imported.length, skipped: links.length - imported.length);
  });

  Future<void> _commitSites(List<SavedSite> updated) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getString(_sitesKey);
    try {
      if (!await prefs.setString(_sitesKey, _encode(updated))) {
        throw StateError('Could not save links.');
      }
    } catch (_) {
      // SharedPreferences updates its cache before writing to disk.
      try {
        if (previous == null) {
          await prefs.remove(_sitesKey);
        } else {
          await prefs.setString(_sitesKey, previous);
        }
      } catch (_) {
        debugPrint('SiteStore: could not restore the previous links');
      }
      rethrow;
    }
    _sites = updated;
    notifyListeners();
  }

  int countNewLinks(List<BackupLink> links) {
    final keys = {for (final site in _sites) _compareKey(site.url)};
    return links
        .where(
          (link) => keys.add(_compareKey(normalizeUrl(link.url) ?? link.url)),
        )
        .length;
  }

  /// Folder names in use, A–Z.
  List<String> get folders {
    final names = {for (final s in _sites) ?s.folder}.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  List<SavedSite> get pinned {
    final entries = _sites.indexed.where((entry) => entry.$2.pinned).toList()
      ..sort((a, b) {
        final left = a.$2.pinOrder;
        final right = b.$2.pinOrder;
        if (left == right) return a.$1.compareTo(b.$1);
        if (left == null) return 1;
        if (right == null) return -1;
        return left.compareTo(right);
      });
    return [for (final entry in entries) entry.$2];
  }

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

  Future<void> remove(String id) => _write(() async {
    _sites = _sites.where((s) => s.id != id).toList();
    await _persist();
    await SiteNavStore.remove(id);
    await SiteIcons.instance.remove(id);
    await PrivacyStore.instance.removeSite(id);
  });

  /// Deletes every link and what was stored for it.
  Future<void> removeAll() => _write(() async {
    for (final s in List.of(_sites)) {
      await SiteNavStore.remove(s.id);
      await SiteIcons.instance.remove(s.id);
      await PrivacyStore.instance.removeSite(s.id);
    }
    _sites = const [];
    await _persist();
  });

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
    return siteForUrl(normalizedUrl, exceptId: exceptId) != null;
  }

  SavedSite? siteForUrl(String normalizedUrl, {String? exceptId}) {
    final key = _compareKey(normalizedUrl);
    for (final site in _sites) {
      if (site.id != exceptId && _compareKey(site.url) == key) return site;
    }
    return null;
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
    final fragment = u.hasFragment ? '#${u.fragment}' : '';
    return '$host$port$path$query$fragment';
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
