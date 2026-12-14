/// A page of a website that can become a tab: its label and path
/// (`/news`, or `/search?q=` with a query).
class NavLink {
  const NavLink(this.label, this.path);

  final String label;
  final String path;

  /// The path without its query, for matching the current page.
  String get bare {
    final q = path.indexOf('?');
    return q < 0 ? path : path.substring(0, q);
  }

  /// The current page is this link's page or one below it (`/news/123`).
  bool matches(String currentPath) {
    final p = bare;
    if (p == '/' || p.isEmpty) return currentPath == '/';
    return currentPath == p || currentPath.startsWith('$p/');
  }

  Map<String, dynamic> toJson() => {'label': label, 'path': path};

  static NavLink? fromJson(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final path = json['path'];
    if (label is! String || path is! String) return null;
    if (label.trim().isEmpty || !path.startsWith('/')) return null;
    return NavLink(label.trim(), path);
  }

  @override
  bool operator ==(Object other) =>
      other is NavLink && other.label == label && other.path == path;

  @override
  int get hashCode => Object.hash(label, path);
}

/// One slot of a website's tab bar (More is always added after these).
///
/// Stored as a key: `home`, `back`, `forward`, `reload`, or `page` with a
/// [NavLink].
class TabSlot {
  const TabSlot._(this.kind, [this.link]);

  const TabSlot.home() : this._(TabSlotKind.home);
  const TabSlot.back() : this._(TabSlotKind.back);
  const TabSlot.forward() : this._(TabSlotKind.forward);
  const TabSlot.reload() : this._(TabSlotKind.reload);
  const TabSlot.page(NavLink link) : this._(TabSlotKind.page, link);

  final TabSlotKind kind;
  final NavLink? link;

  /// The four buttons every website can have.
  static const List<TabSlot> builtIn = [
    TabSlot.home(),
    TabSlot.back(),
    TabSlot.forward(),
    TabSlot.reload(),
  ];

  String get label => switch (kind) {
    TabSlotKind.home => 'Home',
    TabSlotKind.back => 'Back',
    TabSlotKind.forward => 'Forward',
    TabSlotKind.reload => 'Reload',
    TabSlotKind.page => link!.label,
  };

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (link != null) 'link': link!.toJson(),
  };

  static TabSlot? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = TabSlotKind.values.asNameMap()[json['kind']];
    if (kind == null) return null;
    if (kind != TabSlotKind.page) return TabSlot._(kind);
    final link = NavLink.fromJson(json['link']);
    return link == null ? null : TabSlot.page(link);
  }

  @override
  bool operator ==(Object other) =>
      other is TabSlot && other.kind == kind && other.link?.path == link?.path;

  @override
  int get hashCode => Object.hash(kind, link?.path);
}

enum TabSlotKind { home, back, forward, reload, page }

/// What the app knows about one website's own menu, and the tabs the user
/// chose for it.
class SiteNav {
  const SiteNav({
    this.found = const [],
    this.siteBarFound = false,
    this.hideSiteBar = true,
    this.chosen,
  });

  /// Most tabs in the bar, not counting More.
  static const int maxTabs = 4;

  /// Pages read from the website's own menu.
  final List<NavLink> found;

  /// The website has its own menu bar fixed to the bottom of the screen.
  final bool siteBarFound;

  /// Hide that bar, since the app's tabs replace it.
  final bool hideSiteBar;

  /// The user's own tabs, in order; null means automatic.
  final List<TabSlot>? chosen;

  bool get isAutomatic => chosen == null;

  /// The tabs to show (without More).
  ///
  /// Automatic: Home plus the first three pages from the site's menu. With
  /// fewer than two pages found: Home, Back, Forward and Reload.
  List<TabSlot> get tabs {
    if (chosen != null) return chosen!;
    if (found.length < 2) return TabSlot.builtIn;
    return [
      const TabSlot.home(),
      for (final l in found.take(maxTabs - 1)) TabSlot.page(l),
    ];
  }

  SiteNav copyWith({
    List<NavLink>? found,
    bool? siteBarFound,
    bool? hideSiteBar,
    List<TabSlot>? chosen,
    bool automatic = false,
  }) => SiteNav(
    found: found ?? this.found,
    siteBarFound: siteBarFound ?? this.siteBarFound,
    hideSiteBar: hideSiteBar ?? this.hideSiteBar,
    chosen: automatic ? null : (chosen ?? this.chosen),
  );

  Map<String, dynamic> toJson() => {
    'found': [for (final l in found) l.toJson()],
    'siteBarFound': siteBarFound,
    'hideSiteBar': hideSiteBar,
    if (chosen != null) 'chosen': [for (final t in chosen!) t.toJson()],
  };

  static SiteNav fromJson(Object? json) {
    if (json is! Map) return const SiteNav();
    final found = json['found'];
    final chosen = json['chosen'];
    return SiteNav(
      found: found is List
          ? [for (final l in found) ?NavLink.fromJson(l)]
          : const [],
      siteBarFound: json['siteBarFound'] == true,
      hideSiteBar: json['hideSiteBar'] != false,
      chosen: chosen is List
          ? [
              for (final t in chosen) ?TabSlot.fromJson(t),
            ].take(maxTabs).toList()
          : null,
    );
  }
}
