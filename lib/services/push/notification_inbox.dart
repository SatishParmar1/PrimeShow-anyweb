import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'push_store.dart';

/// One notification kept on this device.
@immutable
class InboxItem {
  const InboxItem({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.link,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;

  /// The page it opens (already checked by [PushNotifications.linkOf]).
  final String? link;
  final bool read;

  InboxItem copyWith({bool? read}) => InboxItem(
    id: id,
    title: title,
    body: body,
    receivedAt: receivedAt,
    link: link,
    read: read ?? this.read,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'at': receivedAt.millisecondsSinceEpoch,
    if (link != null) 'link': link,
    'read': read,
  };

  static InboxItem? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final at = json['at'];
    if (id is! String || id.isEmpty || at is! int) return null;
    final link = json['link'];
    return InboxItem(
      id: id,
      title: json['title'] is String ? json['title'] as String : '',
      body: json['body'] is String ? json['body'] as String : '',
      receivedAt: DateTime.fromMillisecondsSinceEpoch(at),
      link: link is String && link.isNotEmpty ? link : null,
      read: json['read'] == true,
    );
  }
}

/// The notifications this device received, newest first, kept on the device
/// only (never sent anywhere). Written by the app and by the background
/// message handler, so [load] re-reads it when the app comes back.
class NotificationInbox extends ChangeNotifier {
  NotificationInbox(this._kv);

  static const String storageKey = 'push.inbox.v1';

  /// Older notifications are dropped past this many.
  static const int maxItems = 100;
  static const int _maxText = 1000;

  final PushKeyValue _kv;
  List<InboxItem> _items = const [];
  bool _loaded = false;

  List<InboxItem> get items => _items;
  bool get loaded => _loaded;
  int get unreadCount => _items.where((i) => !i.read).length;

  Future<List<InboxItem>> _read() async {
    try {
      final raw = await _kv.getString(storageKey);
      if (raw == null) return [];
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.map(InboxItem.fromJson).whereType<InboxItem>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<InboxItem> items) async {
    _items = List.unmodifiable(items);
    notifyListeners();
    await _kv.setString(
      storageKey,
      jsonEncode([for (final i in items) i.toJson()]),
    );
  }

  Future<void> load() async {
    _items = List.unmodifiable(await _read());
    _loaded = true;
    notifyListeners();
  }

  /// Keeps a notification. One with an [id] already kept is not added again
  /// (a tap on it marks it read when [read] is true).
  Future<void> add({
    required String id,
    required String title,
    required String body,
    String? link,
    DateTime? receivedAt,
    bool read = false,
  }) async {
    final t = _clip(title);
    final b = _clip(body);
    if (id.isEmpty || (t.isEmpty && b.isEmpty)) return;
    final items = await _read();
    final at = items.indexWhere((i) => i.id == id);
    if (at >= 0) {
      if (read && !items[at].read) {
        items[at] = items[at].copyWith(read: true);
        await _write(items);
      } else {
        _items = List.unmodifiable(items);
        notifyListeners();
      }
      return;
    }
    items.insert(
      0,
      InboxItem(
        id: id,
        title: t,
        body: b,
        link: link,
        receivedAt: receivedAt ?? DateTime.now(),
        read: read,
      ),
    );
    items.sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    await _write(items.take(maxItems).toList());
  }

  Future<void> markRead(String id) async {
    final items = await _read();
    final at = items.indexWhere((i) => i.id == id);
    if (at < 0 || items[at].read) return;
    items[at] = items[at].copyWith(read: true);
    await _write(items);
  }

  Future<void> markAllRead() async {
    final items = await _read();
    if (items.every((i) => i.read)) return;
    await _write([for (final i in items) i.copyWith(read: true)]);
  }

  Future<void> remove(String id) async {
    final items = await _read();
    await _write(items.where((i) => i.id != id).toList());
  }

  Future<void> clear() async {
    _items = const [];
    notifyListeners();
    await _kv.remove(storageKey);
  }

  static String _clip(String s) {
    final t = s.trim();
    return t.length <= _maxText ? t : t.substring(0, _maxText);
  }
}
