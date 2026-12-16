import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/browser_bookmarks.dart';
import 'package:prime/services/site_store.dart';
import 'package:prime/services/tv_link_pairing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  test(
    'browser import preserves nested folder names and filters invalid URLs',
    () {
      final links = BrowserBookmarks.decode(
        utf8.encode('''
<!DOCTYPE NETSCAPE-Bookmark-file-1>
<TITLE>Bookmarks</TITLE>
<DL><p>
  <DT><H3>Work &amp; Projects</H3>
  <DL><p>
    <DT><A HREF="https://example.com/tasks#mine">My tasks</A>
    <DT><H3>Reports</H3>
    <DL><p><DT><A HREF="https://example.com/report">Report</A></DL><p>
    <DT><A HREF="javascript:alert(1)">Skip</A>
    <DT><A HREF="https://user:pass@example.com/">Skip credentials</A>
  </DL><p>
  <DT><A HREF="https://another.example/">Outside</A>
</DL>
'''),
      );
      expect(links.map((link) => link.name), ['My tasks', 'Report', 'Outside']);
      expect(links.map((link) => link.folder), [
        'Work & Projects',
        'Reports',
        null,
      ]);
      expect(links.first.url, 'https://example.com/tasks#mine');
    },
  );

  test(
    'pin order and start page survive loading without changing list order',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SiteStore();
      await store.load();
      await store.add(name: 'Board', url: 'https://board.example.com');
      await store.add(name: 'Notes', url: 'https://notes.example.com');
      final board = store.sites.first;
      final notes = store.sites.last;
      await store.setPinned(board.id, true);
      await store.setPinned(notes.id, true);
      await store.movePinned(notes.id, -1);
      expect(
        await store.setStartPage(board.id, 'https://board.example.com/#mine'),
        isTrue,
      );
      await store.clearHistory();
      final restarted = SiteStore();
      await restarted.load();
      expect(restarted.sites.map((site) => site.id), [board.id, notes.id]);
      expect(restarted.pinned.map((site) => site.id), [notes.id, board.id]);
      expect(
        restarted.byId(board.id)?.startPage,
        'https://board.example.com/#mine',
      );
      expect(restarted.siteForUrl('https://board.example.com/#mine'), isNull);
    },
  );

  test(
    'import preview counts existing links and repeats the same way as import',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = SiteStore();
      await store.load();
      await store.add(name: 'Board', url: 'https://board.example.com');
      final links = BrowserBookmarks.decode(
        utf8.encode('''
<DL><DT><A HREF="http://www.board.example.com/">Old Board</A>
<DT><A HREF="https://notes.example.org/#mine">Notes</A>
<DT><A HREF="https://notes.example.org/#mine">Repeated Notes</A></DL>
'''),
      );
      expect(store.countNewLinks(links), 1);
      expect(await store.importLinks(links), (added: 1, skipped: 2));
      expect(store.sites.first.name, 'Board');
    },
  );

  test('TV codes only accept private HTTP endpoints with a matching shape', () {
    const token = 'abcdefghijklmnopqrstuvwxyz123456';
    expect(
      TvLinkPairing.parsePairingCode('http://192.168.1.20:54321/#$token'),
      isNotNull,
    );
    expect(
      TvLinkPairing.parsePairingCode('http://8.8.8.8:54321/#$token'),
      isNull,
    );
    expect(
      TvLinkPairing.parsePairingCode('http://192.168.1.20:54321/admin#$token'),
      isNull,
    );
    expect(
      TvLinkPairing.parsePairingCode('http://192.168.1.20:54321/#invalid'),
      isNull,
    );
  });

  testWidgets('paste into empty Home and save the prefilled link', (
    tester,
  ) async {
    await resetApp(toursSeen: true, sites: const []);
    await startApp(tester);
    const address = 'https://notes.example.org/today';
    await tester.enterText(find.byType(TextField), address);
    await settle(tester);
    await tapText(tester, 'Add this link');
    expect(
      tester
          .widget<TextField>(
            find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byType(TextField),
                )
                .first,
          )
          .controller
          ?.text,
      address,
    );
    await tapText(tester, 'Save link');
    expect(SiteStore.instance.sites.single.url, address);
  });
}
