import '../config/app_config.dart';

/// A website the user saved in the Lobby.
class SavedSite {
  const SavedSite({
    required this.id,
    required this.name,
    required this.url,
    this.folder,
    this.pinned = false,
    this.pinOrder,
    this.lastOpened,
    this.startPage,
  });

  final String id;
  final String name;

  /// Normalised http(s) URL, e.g. `https://example.com/`.
  final String url;

  /// Folder the link is filed in ("Work", "Bills"…), or null.
  final String? folder;

  /// Shown in the Lobby's Pinned grid.
  final bool pinned;
  final int? pinOrder;

  /// When the link was last opened, for "Recently opened".
  final DateTime? lastOpened;
  final String? startPage;

  Uri get uri => Uri.parse(url);

  String get host => uri.host.toLowerCase();

  /// Host without a leading `www.` – links to this domain and its
  /// sub-domains stay inside the app.
  String get domain => host.startsWith('www.') ? host.substring(4) : host;

  /// `https://example.com` (no path).
  String get origin => '${uri.scheme}://${uri.authority}';

  bool get isSecure => uri.scheme == 'https';

  /// Id prefix of a link opened but not saved (from a notification).
  static const String unsavedPrefix = 'unsaved:';

  /// A link for [url] that isn't in the Lobby yet; it can be added from
  /// the shell's menu.
  static SavedSite unsaved({required String url, required String name}) =>
      SavedSite(id: '$unsavedPrefix$url', name: name, url: url);

  bool get isUnsaved => id.startsWith(unsavedPrefix);

  /// True for primeshows.org – gets the full Primeshows navigation.
  bool get isPrimeshows => AppConfig.isAllowedHost(host);

  bool ownsHost(String? otherHost) {
    if (otherHost == null || otherHost.isEmpty) return false;
    final h = otherHost.toLowerCase();
    final d = domain;
    if (d.isEmpty) return false;
    return h == d || h.endsWith('.$d');
  }

  /// Accepts a page on this website, without embedded credentials.
  String? validStartPage(String? value) {
    final text = value?.trim();
    if (text == null || text.isEmpty || text.length > 4096) return null;
    final page = Uri.tryParse(text);
    if (page == null ||
        (page.scheme != 'https' && page.scheme != 'http') ||
        page.authority.contains('@') ||
        !ownsHost(page.host)) {
      return null;
    }
    return page.toString();
  }

  SavedSite copyWith({
    String? name,
    String? url,
    String? folder,
    bool clearFolder = false,
    bool? pinned,
    int? pinOrder,
    DateTime? lastOpened,
    String? startPage,
    bool clearStartPage = false,
  }) => SavedSite(
    id: id,
    name: name ?? this.name,
    url: url ?? this.url,
    folder: clearFolder ? null : (folder ?? this.folder),
    pinned: pinned ?? this.pinned,
    pinOrder: pinned == false ? null : pinOrder ?? this.pinOrder,
    lastOpened: lastOpened ?? this.lastOpened,
    startPage: clearStartPage ? null : (startPage ?? this.startPage),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    if (folder != null) 'folder': folder,
    if (pinned) 'pinned': true,
    if (pinned && pinOrder != null) 'pinOrder': pinOrder,
    if (lastOpened != null) 'opened': lastOpened!.millisecondsSinceEpoch,
    if (startPage != null) 'startPage': startPage,
  };

  static SavedSite? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final url = json['url'];
    if (id is! String || name is! String || url is! String) return null;
    if (Uri.tryParse(url)?.host.isNotEmpty != true) return null;
    final folder = json['folder'];
    final opened = json['opened'];
    final site = SavedSite(
      id: id,
      name: name,
      url: url,
      folder: folder is String && folder.trim().isNotEmpty
          ? folder.trim()
          : null,
      pinned: json['pinned'] == true,
      pinOrder: json['pinOrder'] is int ? json['pinOrder'] as int : null,
      lastOpened: opened is int
          ? DateTime.fromMillisecondsSinceEpoch(opened)
          : null,
    );
    final startPage = json['startPage'];
    return startPage is String
        ? site.copyWith(startPage: site.validStartPage(startPage))
        : site;
  }

  @override
  bool operator ==(Object other) =>
      other is SavedSite &&
      other.id == id &&
      other.name == name &&
      other.url == url &&
      other.folder == folder &&
      other.pinned == pinned &&
      other.pinOrder == pinOrder &&
      other.lastOpened == lastOpened &&
      other.startPage == startPage;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    url,
    folder,
    pinned,
    pinOrder,
    lastOpened,
    startPage,
  );
}
