import '../config/app_config.dart';

/// A website the user saved in the Lobby.
class SavedSite {
  const SavedSite({
    required this.id,
    required this.name,
    required this.url,
    this.folder,
    this.pinned = false,
    this.lastOpened,
  });

  final String id;
  final String name;

  /// Normalised http(s) URL, e.g. `https://example.com/`.
  final String url;

  /// Folder the link is filed in ("Work", "Bills"…), or null.
  final String? folder;

  /// Shown in the Lobby's Pinned grid.
  final bool pinned;

  /// When the link was last opened, for "Recently opened".
  final DateTime? lastOpened;

  Uri get uri => Uri.parse(url);

  String get host => uri.host.toLowerCase();

  /// Host without a leading `www.` – links to this domain and its
  /// sub-domains stay inside the app.
  String get domain => host.startsWith('www.') ? host.substring(4) : host;

  /// `https://example.com` (no path).
  String get origin => '${uri.scheme}://${uri.authority}';

  bool get isSecure => uri.scheme == 'https';

  /// True for primeshows.org – gets the full Primeshows navigation.
  bool get isPrimeshows => AppConfig.isAllowedHost(host);

  bool ownsHost(String? otherHost) {
    if (otherHost == null || otherHost.isEmpty) return false;
    final h = otherHost.toLowerCase();
    final d = domain;
    if (d.isEmpty) return false;
    return h == d || h.endsWith('.$d');
  }

  SavedSite copyWith({
    String? name,
    String? url,
    String? folder,
    bool clearFolder = false,
    bool? pinned,
    DateTime? lastOpened,
  }) => SavedSite(
    id: id,
    name: name ?? this.name,
    url: url ?? this.url,
    folder: clearFolder ? null : (folder ?? this.folder),
    pinned: pinned ?? this.pinned,
    lastOpened: lastOpened ?? this.lastOpened,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    if (folder != null) 'folder': folder,
    if (pinned) 'pinned': true,
    if (lastOpened != null) 'opened': lastOpened!.millisecondsSinceEpoch,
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
    return SavedSite(
      id: id,
      name: name,
      url: url,
      folder: folder is String && folder.trim().isNotEmpty
          ? folder.trim()
          : null,
      pinned: json['pinned'] == true,
      lastOpened: opened is int
          ? DateTime.fromMillisecondsSinceEpoch(opened)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SavedSite &&
      other.id == id &&
      other.name == name &&
      other.url == url &&
      other.folder == folder &&
      other.pinned == pinned &&
      other.lastOpened == lastOpened;

  @override
  int get hashCode => Object.hash(id, name, url, folder, pinned, lastOpened);
}
