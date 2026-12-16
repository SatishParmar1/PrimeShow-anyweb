// Every route and flow a person can take through the app, end to end, with a
// stand-in web view. A flow fails on any error, overflow or wrong result.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/screens/sites_home.dart';
import 'package:prime/screens/web_shell.dart';
import 'package:prime/services/first_run.dart';
import 'package:prime/services/privacy_store.dart';
import 'package:prime/services/site_store.dart';

import 'fake_webview.dart';
import 'harness.dart';

Finder _field(int index) => find.byType(TextField).at(index);

/// A field of the open sheet, not the Lobby's search field behind it.
Finder _sheetField(int index) => find
    .descendant(of: find.byType(BottomSheet), matching: find.byType(TextField))
    .at(index);

Future<void> _openSite(WidgetTester t, String name) async {
  await tapText(t, name, last: true);
  await skipTours(t);
  expect(find.byType(WebShell), findsOneWidget);
}

Future<void> _openMenu(WidgetTester t) async {
  await t.tap(find.text('More').last);
  await settle(t);
}

void main() {
  setUpAll(loadFonts);

  group('first run', () {
    testWidgets('intro, then the first link, then its page', (t) async {
      await resetApp(sites: const [], introSeen: false);
      await startApp(t);
      await tapText(t, 'Next');
      await tapText(t, 'Next');
      await tapText(t, 'Get started');
      expect(FirstRun.introSeen, isTrue);
      expect(find.text('No links yet'), findsOneWidget);

      await skipTours(t);
      await tapText(t, 'Add link');
      await t.enterText(_sheetField(0), 'net11.cc');
      await tapText(t, 'Save link');
      expect(SiteStore.instance.sites.single.url, contains('net11.cc'));
      await skipTours(t);

      await _openSite(t, SiteStore.instance.sites.single.name);
      expect(find.text('web page'), findsOneWidget);
      expect(FakeWeb.userScriptGroups, isEmpty);
    });

    testWidgets('Skip on the intro goes straight to the Lobby', (t) async {
      await resetApp(sites: const [], introSeen: false);
      await startApp(t);
      await tapText(t, 'Skip');
      expect(find.byType(SitesHome), findsOneWidget);
    });

    testWidgets('tapping a highlighted item moves the tour on', (t) async {
      await resetApp(sites: const []);
      await startApp(t);
      expect(find.text('Got it'), findsOneWidget);
      await t.tap(find.text('Add link').first);
      await settle(t);
      expect(find.text('Got it'), findsNothing);
      expect(FirstRun.tourSeen(FirstRun.lobbyEmptyTour), isTrue);
    });
  });

  group('links', () {
    testWidgets('the editor checks the address', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await tapText(t, 'Add link');
      await tapText(t, 'Save link');
      expect(find.text('Enter a web address'), findsOneWidget);

      await t.enterText(_sheetField(0), 'not a site');
      await tapText(t, 'Save link');
      expect(
        find.text('Enter a valid web address, e.g. example.com'),
        findsOneWidget,
      );

      await t.enterText(_sheetField(0), 'board.example.com');
      await tapText(t, 'Save link');
      expect(find.text('This link is already saved'), findsOneWidget);

      await pressBack(t);
      expect(SiteStore.instance.sites, hasLength(2));
    });

    testWidgets('a new link with a name and a new folder', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await tapText(t, 'Add link');
      await t.enterText(_sheetField(0), 'https://notes.example.org/today');
      await settle(t);
      expect(find.text('Preview'), findsOneWidget);
      expect(find.text('Block ads and trackers'), findsNothing);
      await tapText(t, 'None', last: true);
      await t.enterText(find.byType(TextField).last, 'Fun');
      await tapTooltip(t, 'Add folder');
      await tapText(t, 'Advanced settings');
      await t.ensureVisible(_sheetField(1));
      await t.enterText(_sheetField(1), 'Notes');
      await tapText(t, 'Advanced settings');
      await tapText(t, 'Save link');

      final notes = SiteStore.instance.sites.firstWhere(
        (s) => s.name == 'Notes',
      );
      expect(notes.folder, 'Fun');
      expect(find.text('Fun'), findsWidgets); // its folder chip
    });

    testWidgets('update and delete from the row menu', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await tapTooltip(t, 'Options for Board');
      await tapText(t, 'Update', last: true);
      await t.enterText(_sheetField(1), 'Team board');
      await tapText(t, 'Update', last: true);
      expect(find.text('Team board'), findsWidgets);

      await tapTooltip(t, 'Options for Team board');
      await tapText(t, 'Delete', last: true);
      await tapText(t, 'Cancel');
      expect(SiteStore.instance.sites, hasLength(2));

      await tapTooltip(t, 'Options for Team board');
      await tapText(t, 'Delete', last: true);
      await tapText(t, 'Delete', last: true);
      expect(SiteStore.instance.sites.map((s) => s.name), ['Daybook']);
    });

    testWidgets('pin from the row menu, unpin from the pinned tile', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await tapTooltip(t, 'Options for Board');
      await tapText(t, 'Pin', last: true);
      expect(SiteStore.instance.pinned.map((s) => s.name), contains('Board'));

      await t.ensureVisible(find.text('Board').first);
      await t.longPress(find.text('Board').first);
      await settle(t);
      await tapText(t, 'Unpin');
      expect(
        SiteStore.instance.pinned.map((s) => s.name),
        isNot(contains('Board')),
      );
    });

    testWidgets('search and folder chips', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await t.enterText(_field(0), 'day');
      await settle(t);
      expect(find.text('Board'), findsNothing);
      expect(find.text('Daybook'), findsWidgets);

      await t.enterText(_field(0), 'zzz');
      await settle(t);
      expect(find.text('No links match "zzz".'), findsOneWidget);

      await t.enterText(_field(0), '');
      await settle(t);
      await tapText(t, 'Work');
      expect(find.text('Board'), findsNothing);
      // Back clears the folder before it leaves the Lobby.
      await pressBack(t);
      expect(find.text('Board'), findsOneWidget);
    });
  });

  group('privacy', () {
    testWidgets('settings, rules, cookies, history and erase', (t) async {
      await resetApp(toursSeen: true);
      await SiteStore.instance.markOpened('2');
      await startApp(t);
      await tapTooltip(t, 'Settings');
      await tapText(t, 'Back up links');
      expect(find.text('Export links'), findsOneWidget);
      await pressBack(t);
      await tapText(t, 'Privacy and security');

      await tapText(t, 'Block third-party cookies');
      expect(PrivacyStore.instance.blockThirdPartyCookies, isTrue);

      await tapText(t, 'Redirect rules');
      expect(find.text('No rules yet'), findsOneWidget);
      await pressBack(t);

      await pressBack(t);
      await tapText(t, 'Cookies and site data');
      expect(find.text('Cookies and site data'), findsWidgets);
      await pressBack(t);

      await tapText(t, 'Clear "Recently opened"');
      expect(SiteStore.instance.recent(), isEmpty);

      await tapText(t, 'Erase all links and site data');
      await tapText(t, 'Cancel');
      expect(SiteStore.instance.sites, hasLength(2));
      await tapText(t, 'Erase all links and site data');
      await tapText(t, 'Erase all');
      expect(SiteStore.instance.sites, isEmpty);
      await pressBack(t);
      expect(find.text('No links yet'), findsOneWidget);
    });
  });

  group('site page', () {
    testWidgets('tab bar, menu actions and leaving', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await _openSite(t, 'Board');
      expect(FakeWeb.userScriptGroups, isEmpty);

      await tapText(t, 'Reload');
      expect(FakeWeb.reloads, greaterThan(0));

      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      await _openMenu(t);
      await tapText(t, 'Copy link');
      expect(copied, 'https://board.example.com/');
      expect(find.text('Link copied'), findsOneWidget);

      await _openMenu(t);
      await tapText(t, 'Request desktop site');
      expect(find.text('Desktop site on'), findsOneWidget);

      await _openMenu(t);
      await tapText(t, 'Text 100%');
      await tapTooltip(t, 'Larger text');
      expect(find.text('110%'), findsOneWidget);
      await pressBack(t);

      await _openMenu(t);
      await tapText(t, 'Find');
      await t.enterText(find.byType(TextField).last, 'news');
      await settle(t);
      await tapTooltip(t, 'Close find');
      expect(find.byTooltip('Close find'), findsNothing);

      await _openMenu(t);
      await tapText(t, 'Edit tabs');
      expect(find.text('Edit tabs'), findsWidgets);
      await tapText(t, 'Cancel');

      await _openMenu(t);
      await tapText(t, 'My links');
      expect(find.byType(WebShell), findsNothing);
      expect(find.byType(SitesHome), findsOneWidget);
    });

    testWidgets('switching sites again and again never breaks', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await _openSite(t, 'Board');
      for (var i = 0; i < 3; i++) {
        final other = i.isEven ? 'Daybook' : 'Board';
        await _openMenu(t);
        await t.tap(find.bySemanticsLabel('Switch to $other'));
        await settle(t);
        expect(find.byType(WebShell), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      await pressBack(t);
      expect(find.byType(SitesHome), findsOneWidget);
    });

    testWidgets('site settings: protection on and off', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await _openSite(t, 'Board');
      await _openMenu(t);
      await tapText(t, 'Site settings');
      await tapText(t, 'Block ads and trackers');
      expect(
        PrivacyStore.instance
            .settingsFor(SiteStore.instance.byId('2')!)
            .blockAds,
        isFalse,
      );
      await tapText(t, 'Keep me signed in');
      await pressBack(t);
      expect(find.byType(WebShell), findsOneWidget);
    });

    testWidgets('the first visit runs the site tour', (t) async {
      await resetApp();
      await FirstRun.markTourSeen(FirstRun.lobbyTour);
      await startApp(t);
      await tapText(t, 'Board', last: true);
      var steps = 0;
      while (steps < 4) {
        final next = find.text('Next');
        final done = find.text('Got it');
        if (next.evaluate().isEmpty && done.evaluate().isEmpty) break;
        await t.tap((next.evaluate().isNotEmpty ? next : done).last);
        await settle(t);
        steps++;
      }
      expect(steps, greaterThan(0));
      expect(FirstRun.tourSeen(FirstRun.shellTour), isTrue);
    });

    testWidgets('Back leaves the page for the Lobby', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t);
      await _openSite(t, 'Daybook');
      await pressBack(t);
      expect(find.byType(SitesHome), findsOneWidget);
      expect(SiteStore.instance.recent().first.name, 'Daybook');
    });
  });

  group('tablet', () {
    testWidgets('the link rail switches sites and returns', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t, screen: tablet);
      await _openSite(t, 'Board');
      await t.tap(find.bySemanticsLabel(RegExp('Daybook')).last);
      await settle(t);
      expect(find.byType(WebShell), findsOneWidget);
      await tapText(t, 'Lobby');
      expect(find.byType(SitesHome), findsOneWidget);
    });
  });

  group('TV', () {
    testWidgets('remote: move, open, use the side menu, go back', (t) async {
      await resetApp(toursSeen: true);
      await startApp(t, screen: tv);
      // Something always has focus.
      expect(FocusManager.instance.primaryFocus, isNotNull);
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
      ]) {
        await t.sendKeyEvent(key);
        await settle(t, 6);
        expect(FocusManager.instance.primaryFocus, isNotNull);
      }
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await settle(t);
      await skipTours(t);
      expect(find.byType(WebShell), findsOneWidget);

      // Into the side menu and back out again.
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await settle(t, 6);
      expect(FocusManager.instance.primaryFocus, isNotNull);
      await pressBack(t);
      await pressBack(t);
      expect(find.byType(SitesHome), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, isNotNull);
    });
  });
}
