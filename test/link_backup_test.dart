import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/models/saved_site.dart';
import 'package:prime/services/link_backup.dart';
import 'package:prime/services/site_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('backup preserves portable metadata and omits local state', () {
    final bytes = LinkBackup.encode([
      SavedSite(
        id: 'device-only-id',
        name: 'Café Board',
        url: 'https://person:secret@board.example/',
        folder: 'Work',
        pinned: true,
        startPage: 'https://board.example/today',
        lastOpened: DateTime(2026, 12, 16),
      ),
    ]);
    final link = LinkBackup.decode(bytes).single;
    expect(link.name, 'Café Board');
    expect(link.url, 'https://board.example/');
    expect(link.folder, 'Work');
    expect(link.pinned, isTrue);
    expect(link.startPage, 'https://board.example/today');
    expect(utf8.decode(bytes), isNot(contains('device-only-id')));
    expect(utf8.decode(bytes), isNot(contains('secret')));
    expect(utf8.decode(bytes), isNot(contains('opened')));
  });

  test(
    'merge skips normalized duplicates and persists imported metadata',
    () async {
      final store = SiteStore();
      await store.load();
      await store.add(name: 'Keep my name', url: 'https://www.board.example');
      final entries = LinkBackup.decode(
        LinkBackup.encode([
          const SavedSite(
            id: 'duplicate',
            name: 'A new name',
            url: 'https://board.example/',
            folder: 'Personal',
            pinned: true,
          ),
          const SavedSite(
            id: 'new',
            name: 'Notepad',
            url: 'https://notes.example/',
            folder: 'Work',
            pinned: true,
            startPage: 'https://notes.example/today',
          ),
        ]),
      );
      final result = await store.importLinks(entries);
      expect(result, (added: 1, skipped: 1));
      final reloaded = SiteStore();
      await reloaded.load();
      expect(reloaded.sites.first.name, 'Keep my name');
      expect(reloaded.sites.first.pinned, isFalse);
      expect(reloaded.sites.last.name, 'Notepad');
      expect(reloaded.sites.last.startPage, 'https://notes.example/today');
      expect(reloaded.folders, ['Work']);
      expect(reloaded.pinned.single.name, 'Notepad');
    },
  );

  test('a foreign start page rejects the entire backup', () async {
    final store = SiteStore();
    await store.load();
    final links = <BackupLink>[
      (
        name: 'Board',
        url: 'board.example',
        folder: null,
        pinned: false,
        startPage: null,
      ),
      (
        name: 'Notes',
        url: 'notes.example',
        folder: null,
        pinned: false,
        startPage: 'https://other.example/',
      ),
    ];
    await expectLater(store.importLinks(links), throwsFormatException);
    expect(store.sites, isEmpty);
    await store.add(name: 'Still works', url: 'notes.example');
    expect(store.sites.single.name, 'Still works');
  });

  test('rejects oversized data and unsupported backup versions', () async {
    final oversized = Stream<List<int>>.value(
      Uint8List(LinkBackup.maxBytes + 1),
    );
    await expectLater(LinkBackup.read(oversized), throwsFormatException);
    final unknownVersion = utf8.encode(
      '{"format":"linkbank-links","version":2,"links":[]}',
    );
    expect(() => LinkBackup.decode(unknownVersion), throwsFormatException);
  });

  test('rejects more than 1,000 entries even in a small file', () {
    final bytes = utf8.encode(
      jsonEncode({
        'format': 'linkbank-links',
        'version': 1,
        'links': List.filled(LinkBackup.maxLinks + 1, {
          'name': 'Board',
          'url': 'https://board.example/',
          'pinned': false,
        }),
      }),
    );
    expect(bytes.length, lessThan(LinkBackup.maxBytes));
    expect(() => LinkBackup.decode(bytes), throwsFormatException);
  });
}
