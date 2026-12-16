import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/push/notification_inbox.dart';
import 'package:prime/services/push/push_store.dart';

void main() {
  late MemoryKeyValue kv;
  late NotificationInbox inbox;

  setUp(() {
    kv = MemoryKeyValue();
    inbox = NotificationInbox(kv);
  });

  Future<void> add(String id, {int minutesAgo = 0, String? link}) => inbox.add(
    id: id,
    title: 'Title $id',
    body: 'Body $id',
    link: link,
    receivedAt: DateTime(
      2026,
      12,
      16,
      12,
    ).subtract(Duration(minutes: minutesAgo)),
  );

  test('starts empty and loads nothing from an empty store', () async {
    await inbox.load();
    expect(inbox.loaded, isTrue);
    expect(inbox.items, isEmpty);
    expect(inbox.unreadCount, 0);
  });

  test('keeps notifications newest first, unread', () async {
    await add('a', minutesAgo: 10);
    await add('b', minutesAgo: 1);
    await add('c', minutesAgo: 5);
    expect(inbox.items.map((i) => i.id), ['b', 'c', 'a']);
    expect(inbox.unreadCount, 3);
  });

  test('persists and reloads', () async {
    await add('a', link: 'https://primeshows.org/x');
    final again = NotificationInbox(kv);
    await again.load();
    expect(again.items.single.title, 'Title a');
    expect(again.items.single.link, 'https://primeshows.org/x');
  });

  test('a repeated id is not added twice; a tap marks it read', () async {
    await add('a');
    await add('a');
    expect(inbox.items, hasLength(1));
    await inbox.add(id: 'a', title: 'Title a', body: 'Body a', read: true);
    expect(inbox.items.single.read, isTrue);
  });

  test('ignores a message with no id, or no title and no text', () async {
    await inbox.add(id: '', title: 'x', body: 'y');
    await inbox.add(id: 'z', title: '  ', body: '');
    expect(inbox.items, isEmpty);
  });

  test('markRead, markAllRead, remove and clear', () async {
    await add('a');
    await add('b');
    await inbox.markRead('a');
    expect(inbox.unreadCount, 1);
    await inbox.markAllRead();
    expect(inbox.unreadCount, 0);
    await inbox.remove('a');
    expect(inbox.items.map((i) => i.id), ['b']);
    await inbox.clear();
    expect(inbox.items, isEmpty);
    expect(kv.values.containsKey(NotificationInbox.storageKey), isFalse);
  });

  test('keeps at most maxItems, dropping the oldest', () async {
    for (var i = 0; i < NotificationInbox.maxItems + 5; i++) {
      await add('n$i', minutesAgo: NotificationInbox.maxItems + 5 - i);
    }
    expect(inbox.items, hasLength(NotificationInbox.maxItems));
    expect(inbox.items.first.id, 'n${NotificationInbox.maxItems + 4}');
    expect(inbox.items.any((i) => i.id == 'n0'), isFalse);
  });

  test('picks up what another writer (the background handler) added', () async {
    await inbox.load();
    final background = NotificationInbox(kv);
    await background.add(id: 'bg', title: 'From background', body: 'x');
    expect(inbox.items, isEmpty);
    await inbox.load();
    expect(inbox.items.single.id, 'bg');
  });

  test('a corrupt store reads as empty instead of throwing', () async {
    kv.values[NotificationInbox.storageKey] = '{not json';
    await inbox.load();
    expect(inbox.items, isEmpty);
    kv.values[NotificationInbox.storageKey] = jsonEncode([
      {'id': 'ok', 'at': 1, 'title': 't'},
      {'no': 'id'},
      'junk',
    ]);
    await inbox.load();
    expect(inbox.items.map((i) => i.id), ['ok']);
  });

  test('clips very long text', () async {
    await inbox.add(id: 'l', title: 'x' * 5000, body: 'y');
    expect(inbox.items.single.title.length, 1000);
  });
}
