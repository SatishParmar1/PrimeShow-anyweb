import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../models/saved_site.dart';

/// Cookies and stored data that websites keep inside the app.
abstract final class SiteData {
  static CookieManager get _cookies => CookieManager.instance();

  static Future<void> _pendingCleanup = Future<void>.value();

  static Future<void> waitForCleanup() => _pendingCleanup;

  /// Drops the queue. A widget test's futures stop completing when it ends,
  /// so the next test must not wait for its last cleanup.
  @visibleForTesting
  static void resetForTest() => _pendingCleanup = Future<void>.value();

  static Future<void> _queueCleanup(Future<void> Function() cleanup) {
    _pendingCleanup = _pendingCleanup.then((_) async {
      try {
        await cleanup();
      } catch (error) {
        debugPrint('SiteData: cleanup failed ($error)');
      }
    });
    return _pendingCleanup;
  }

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// The cookies [site] can read.
  static Future<List<Cookie>> cookiesOf(SavedSite site) async {
    try {
      return await _cookies.getCookies(url: WebUri(site.url));
    } catch (e) {
      debugPrint('SiteData: could not read cookies ($e)');
      return const [];
    }
  }

  /// Deletes one cookie of [site].
  static Future<void> deleteCookie(SavedSite site, Cookie cookie) async {
    final url = WebUri(site.url);
    for (final domain in {cookie.domain, null, '.${site.domain}'}) {
      try {
        await _cookies.deleteCookie(
          url: url,
          name: cookie.name,
          path: cookie.path ?? '/',
          domain: domain,
        );
      } catch (_) {}
    }
  }

  /// Deletes [site]'s cookies, and with [storage] its saved page data
  /// (local storage, databases, cache entries) too.
  static Future<void> clearSite(
    SavedSite site, {
    bool storage = true,
    Future<void>? after,
  }) => _queueCleanup(() async {
    if (after != null) await after;
    await _clearSite(site, storage: storage);
  });

  static Future<void> _clearSite(
    SavedSite site, {
    required bool storage,
  }) async {
    for (final c in await cookiesOf(site)) {
      await deleteCookie(site, c);
    }
    try {
      await _cookies.deleteCookies(url: WebUri(site.url));
      await _cookies.deleteCookies(
        url: WebUri(site.url),
        domain: '.${site.domain}',
      );
    } catch (error) {
      debugPrint('SiteData: could not clear cookies ($error)');
    }
    if (!storage) return;
    try {
      final web = WebStorageManager.instance();
      if (_isAndroid) {
        await web.deleteOrigin(origin: site.origin);
        if (site.host != site.domain) {
          await web.deleteOrigin(origin: '${site.uri.scheme}://${site.domain}');
        }
      } else if (_isIOS) {
        final records = await web.fetchDataRecords(
          dataTypes: WebsiteDataType.ALL.toSet(),
        );
        final mine = [
          for (final r in records)
            if (site.ownsHost(r.displayName) || r.displayName == site.domain) r,
        ];
        if (mine.isNotEmpty) {
          await web.removeDataFor(
            dataTypes: WebsiteDataType.ALL.toSet(),
            dataRecords: mine,
          );
        }
      }
    } catch (e) {
      debugPrint('SiteData: could not clear storage ($e)');
    }
  }

  /// Every website's cookies and stored data.
  static Future<void> clearAll() => _queueCleanup(() async {
    try {
      await _cookies.deleteAllCookies();
    } catch (error) {
      debugPrint('SiteData: could not clear all cookies ($error)');
    }
    try {
      final web = WebStorageManager.instance();
      if (_isAndroid) {
        await web.deleteAllData();
      } else if (_isIOS) {
        await web.removeDataModifiedSince(
          dataTypes: WebsiteDataType.ALL.toSet(),
          date: DateTime.fromMillisecondsSinceEpoch(0),
        );
      }
    } catch (e) {
      debugPrint('SiteData: could not clear storage ($e)');
    }
    try {
      await InAppWebViewController.clearAllCache();
    } catch (_) {}
  });

  /// "Ends when you close the site" / "Expires 12 Jan 2027".
  static String expiryOf(Cookie cookie, {DateTime? now}) {
    final ms = cookie.expiresDate;
    if (ms == null || cookie.isSessionOnly == true) {
      return 'Ends when you close the site';
    }
    final at = DateTime.fromMillisecondsSinceEpoch(ms);
    final today = now ?? DateTime.now();
    final days = at.difference(today).inDays;
    if (days >= 365) {
      final years = days ~/ 365;
      return 'Expires in $years ${years == 1 ? 'year' : 'years'}';
    }
    return 'Expires ${formatDay(at)}';
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// `12 Jan 2027`.
  static String formatDay(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';
}
