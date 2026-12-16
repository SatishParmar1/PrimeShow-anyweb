import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_site.dart';

/// Each saved website's own logo (its favicon or app icon), shown on its
/// tile in the Lobby, the More sheet, the splash and the TV menu.
///
/// The icon is read from the website itself (no third-party icon service),
/// scaled down to [_maxSide] px and kept as a PNG in the same
/// SharedPreferences file as the links, so Android backup restores it too.
/// When no icon can be read, the tile keeps its coloured letter.
class SiteIcons extends ChangeNotifier {
  SiteIcons._();

  static final SiteIcons instance = SiteIcons._();

  static const String _prefix = 'site_icon_v1:';
  static const String _triedPrefix = 'site_icon_tried_v1:';
  static const int _maxSide = 128;
  static const int _maxBytes = 1024 * 1024;
  static const int _maxConcurrentFetches = 4;
  static const Duration _timeout = Duration(seconds: 8);

  /// After a failed try, wait this long before trying again.
  static const Duration _retryAfter = Duration(days: 3);

  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';

  SharedPreferences? _prefs;
  final Map<String, Uint8List> _icons = {};
  final Map<String, String> _origins = {};
  final Set<String> _busy = {};
  final Queue<Completer<void>> _fetchWaiters = Queue();
  int _activeFetches = 0;

  Future<void> _acquireFetchSlot() async {
    if (_activeFetches < _maxConcurrentFetches) {
      _activeFetches++;
      return;
    }
    final waiter = Completer<void>();
    _fetchWaiters.addLast(waiter);
    await waiter.future;
  }

  void _releaseFetchSlot() {
    if (_fetchWaiters.isNotEmpty) {
      _fetchWaiters.removeFirst().complete();
    } else {
      _activeFetches--;
    }
  }

  /// Call once before the app starts.
  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      for (final key in _prefs!.getKeys()) {
        if (!key.startsWith(_prefix)) continue;
        final id = key.substring(_prefix.length);
        final raw = _prefs!.getString(key);
        if (raw == null) continue;
        try {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          _icons[id] = base64Decode(json['png'] as String);
          _origins[id] = json['origin'] as String;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('SiteIcons: storage unavailable ($e)');
    }
  }

  /// The logo for [site], or null to show the letter tile.
  Uint8List? of(SavedSite site) =>
      _origins[site.id] == site.origin ? _icons[site.id] : null;

  /// The logo is being read right now (the tile shimmers).
  bool isLoading(SavedSite site) => _busy.contains(site.id);

  /// Reads [site]'s logo unless it is already saved (or a recent try
  /// failed). [hints] are icon addresses the open page lists; they are tried
  /// first, and a try with hints ignores the wait after a failure.
  Future<void> ensure(SavedSite site, {List<String> hints = const []}) async {
    if (of(site) != null || _busy.contains(site.id)) return;
    final prefs = _prefs;
    if (prefs == null) return;
    if (hints.isEmpty) {
      final tried = prefs.getInt('$_triedPrefix${site.id}');
      if (tried != null &&
          DateTime.now().millisecondsSinceEpoch - tried <
              _retryAfter.inMilliseconds) {
        return;
      }
    }
    _busy.add(site.id);
    notifyListeners();
    await _acquireFetchSlot();
    final client = HttpClient()
      ..connectionTimeout = _timeout
      ..userAgent = _userAgent;
    try {
      final png = await _find(client, site, hints);
      if (png != null) {
        _icons[site.id] = png;
        _origins[site.id] = site.origin;
        await prefs.setString(
          '$_prefix${site.id}',
          jsonEncode({'origin': site.origin, 'png': base64Encode(png)}),
        );
        await prefs.remove('$_triedPrefix${site.id}');
        notifyListeners();
      } else {
        await prefs.setInt(
          '$_triedPrefix${site.id}',
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    } catch (e) {
      debugPrint('SiteIcons: ${site.domain}: $e');
    } finally {
      client.close(force: true);
      _releaseFetchSlot();
      _busy.remove(site.id);
      notifyListeners();
    }
  }

  /// Forget a deleted link's logo.
  Future<void> remove(String siteId) async {
    _icons.remove(siteId);
    _origins.remove(siteId);
    await _prefs?.remove('$_prefix$siteId');
    await _prefs?.remove('$_triedPrefix$siteId');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------

  Future<Uint8List?> _find(
    HttpClient client,
    SavedSite site,
    List<String> hints,
  ) async {
    final candidates = <Uri>[];
    void add(Uri? u) {
      if (u != null &&
          (u.scheme == 'https' || u.scheme == 'http') &&
          !candidates.contains(u)) {
        candidates.add(u);
      }
    }

    for (final h in hints) {
      if (!_placeholderIcon.hasMatch(h)) add(Uri.tryParse(h));
    }
    // The icons the home page lists, best first.
    final page = await _get(client, site.uri, maxBytes: 512 * 1024);
    if (page != null) {
      final html = utf8.decode(page.$1, allowMalformed: true);
      for (final u in iconLinksIn(html, page.$2)) {
        add(u);
      }
    }
    final origin = Uri.parse(site.origin);
    add(origin.resolve('/apple-touch-icon.png'));
    add(origin.resolve('/favicon.ico'));

    // The first large icon wins; otherwise the largest small one.
    Uint8List? fallback;
    var fallbackSide = 0;
    for (final u in candidates.take(6)) {
      final got = await _get(client, u, maxBytes: _maxBytes);
      if (got == null) continue;
      final decoded = await _toPng(got.$1);
      if (decoded == null) continue;
      final (png, side) = decoded;
      if (side >= 48) return png;
      if (side > fallbackSide) {
        fallback = png;
        fallbackSide = side;
      }
    }
    return fallbackSide >= 16 ? fallback : null;
  }

  /// `<link rel="…icon…" href sizes>` in [html], best first:
  /// apple-touch-icon, then SVG (it scales to any size), then by declared
  /// size.
  @visibleForTesting
  static List<Uri> iconLinksIn(String html, Uri base) {
    final found = <(Uri, int)>[];
    final linkTag = RegExp(r'<link\b[^>]*>', caseSensitive: false);
    String? attr(String tag, String name) {
      final m = RegExp(
        '\\b$name\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s>]+))',
        caseSensitive: false,
      ).firstMatch(tag);
      return m == null ? null : (m[1] ?? m[2] ?? m[3]);
    }

    for (final m in linkTag.allMatches(html)) {
      final tag = m[0]!;
      final rel = (attr(tag, 'rel') ?? '').toLowerCase();
      if (!rel.contains('icon')) continue;
      final href = attr(tag, 'href');
      if (href == null || href.isEmpty) continue;
      // Build tools' placeholder logos, not the website's own.
      if (_placeholderIcon.hasMatch(href)) continue;
      final type = (attr(tag, 'type') ?? '').toLowerCase();
      final svg = type.contains('svg') || href.toLowerCase().endsWith('.svg');
      final Uri uri;
      try {
        uri = base.resolve(href.replaceAll('&amp;', '&'));
      } catch (_) {
        continue;
      }
      var size = 16;
      final sizes = attr(tag, 'sizes');
      if (sizes != null) {
        for (final s in sizes.split(RegExp(r'\s+'))) {
          final n = int.tryParse(s.toLowerCase().split('x').first);
          if (n != null) size = math.max(size, n);
        }
      }
      if (svg) size = 900;
      if (rel.contains('apple-touch-icon')) size = math.max(size, 180) + 1000;
      if (rel.contains('mask-icon')) continue;
      found.add((uri, size));
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final f in found) f.$1];
  }

  static final RegExp _placeholderIcon = RegExp(
    r'(^|/)(vite|vercel|next|react|nuxt|svelte|astro)\.svg(\?|$)',
    caseSensitive: false,
  );

  /// GET [uri]; the body and the final address (after redirects).
  Future<(Uint8List, Uri)?> _get(
    HttpClient client,
    Uri uri, {
    required int maxBytes,
  }) async {
    try {
      final request = await client.getUrl(uri).timeout(_timeout);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(_timeout)) {
        builder.add(chunk);
        if (builder.length > maxBytes) break;
      }
      final finalUri = response.redirects.isEmpty
          ? uri
          : uri.resolveUri(response.redirects.last.location);
      return (builder.takeBytes(), finalUri);
    } catch (_) {
      return null;
    }
  }

  /// Decodes an image (PNG, JPEG, GIF, WebP, ICO, BMP or SVG) and
  /// re-encodes it as a PNG no larger than [_maxSide]; returns it with its
  /// original size.
  static Future<(Uint8List, int)?> _toPng(Uint8List bytes) async {
    if (_looksLikeSvg(bytes)) return _svgToPng(bytes);
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      var side = 0;
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          side = math.min(w, h);
          final big = math.max(w, h);
          if (big <= _maxSide) return ui.TargetImageSize(width: w, height: h);
          final scale = _maxSide / big;
          return ui.TargetImageSize(
            width: (w * scale).round(),
            height: (h * scale).round(),
          );
        },
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      if (data == null) return null;
      return (data.buffer.asUint8List(), side);
    } catch (_) {
      return null;
    }
  }

  static bool _looksLikeSvg(Uint8List bytes) {
    final head = utf8
        .decode(bytes.take(512).toList(), allowMalformed: true)
        .toLowerCase();
    return head.contains('<svg');
  }

  /// Draws an SVG icon at [_maxSide] px.
  static Future<(Uint8List, int)?> _svgToPng(Uint8List bytes) async {
    try {
      final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
      final w = info.size.width, h = info.size.height;
      if (w <= 0 || h <= 0) {
        info.picture.dispose();
        return null;
      }
      final scale = _maxSide / math.max(w, h);
      final outW = (w * scale).round(), outH = (h * scale).round();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..scale(scale)
        ..drawPicture(info.picture);
      final image = await recorder.endRecording().toImage(outW, outH);
      info.picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return null;
      return (data.buffer.asUint8List(), _maxSide);
    } catch (_) {
      return null;
    }
  }
}
