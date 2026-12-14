/// How one saved link behaves while it's open: sign-in, protection, view.
class SiteSettings {
  const SiteSettings({
    this.keepSignedIn = true,
    this.blockAds = true,
    this.blockRedirects = true,
    this.desktopSite = false,
    this.textZoom = 100,
    this.rules = const {},
  });

  /// Defaults for a new link. Primeshows keeps its ads: they pay for it.
  factory SiteSettings.defaultsFor({required bool isPrimeshows}) =>
      SiteSettings(blockAds: !isPrimeshows);

  /// False is a private session: the site's cookies and storage are
  /// deleted when you leave it.
  final bool keepSignedIn;

  /// Block requests to known ad and tracker servers.
  final bool blockAds;

  /// Stop the site sending you to other sites without a tap.
  final bool blockRedirects;

  /// Load the site as on a computer.
  final bool desktopSite;

  /// Text size in percent (80–200).
  final int textZoom;

  /// Other sites by host: true = allowed (opens inside this link),
  /// false = always blocked.
  final Map<String, bool> rules;

  static const int minZoom = 80;
  static const int maxZoom = 200;
  static const int zoomStep = 10;

  /// The rule for [host] or one of its parent domains.
  bool? ruleFor(String host) {
    var h = host.toLowerCase();
    if (h.startsWith('www.')) h = h.substring(4);
    while (true) {
      final r = rules[h];
      if (r != null) return r;
      final dot = h.indexOf('.');
      if (dot < 0 || h.indexOf('.', dot + 1) < 0) return null;
      h = h.substring(dot + 1);
    }
  }

  SiteSettings copyWith({
    bool? keepSignedIn,
    bool? blockAds,
    bool? blockRedirects,
    bool? desktopSite,
    int? textZoom,
    Map<String, bool>? rules,
  }) => SiteSettings(
    keepSignedIn: keepSignedIn ?? this.keepSignedIn,
    blockAds: blockAds ?? this.blockAds,
    blockRedirects: blockRedirects ?? this.blockRedirects,
    desktopSite: desktopSite ?? this.desktopSite,
    textZoom: (textZoom ?? this.textZoom).clamp(minZoom, maxZoom),
    rules: rules ?? this.rules,
  );

  /// A copy with [host] set to [allowed], or removed when null.
  SiteSettings withRule(String host, bool? allowed) {
    var h = host.trim().toLowerCase();
    if (h.startsWith('www.')) h = h.substring(4);
    final next = Map<String, bool>.of(rules);
    if (allowed == null) {
      next.remove(h);
    } else {
      next[h] = allowed;
    }
    return copyWith(rules: next);
  }

  Map<String, dynamic> toJson() => {
    'signedIn': keepSignedIn,
    'ads': blockAds,
    'redirects': blockRedirects,
    'desktop': desktopSite,
    'zoom': textZoom,
    'rules': rules,
  };

  static SiteSettings fromJson(Object? json, {required SiteSettings fallback}) {
    if (json is! Map) return fallback;
    bool flag(String key, bool def) {
      final v = json[key];
      return v is bool ? v : def;
    }

    final zoom = json['zoom'];
    final rawRules = json['rules'];
    return SiteSettings(
      keepSignedIn: flag('signedIn', fallback.keepSignedIn),
      blockAds: flag('ads', fallback.blockAds),
      blockRedirects: flag('redirects', fallback.blockRedirects),
      desktopSite: flag('desktop', fallback.desktopSite),
      textZoom: zoom is int ? zoom.clamp(minZoom, maxZoom) : fallback.textZoom,
      rules: rawRules is Map
          ? {
              for (final e in rawRules.entries)
                if (e.key is String && e.value is bool)
                  e.key as String: e.value as bool,
            }
          : const {},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SiteSettings &&
      other.keepSignedIn == keepSignedIn &&
      other.blockAds == blockAds &&
      other.blockRedirects == blockRedirects &&
      other.desktopSite == desktopSite &&
      other.textZoom == textZoom &&
      _sameRules(other.rules, rules);

  static bool _sameRules(Map<String, bool> a, Map<String, bool> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
    keepSignedIn,
    blockAds,
    blockRedirects,
    desktopSite,
    textZoom,
    rules.length,
  );
}
