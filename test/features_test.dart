import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/design/design.dart';
import 'package:prime/models/saved_site.dart';
import 'package:prime/models/site_settings.dart';
import 'package:prime/screens/privacy_screen.dart';
import 'package:prime/screens/site_settings_screen.dart';
import 'package:prime/services/privacy_store.dart';
import 'package:prime/services/site_data.dart';
import 'package:prime/services/site_store.dart';
import 'package:prime/utils/ad_block.dart';
import 'package:prime/utils/app_device.dart';
import 'package:prime/utils/when.dart';
import 'package:prime/widgets/more_sheet.dart';
import 'package:prime/widgets/redirect_rules.dart';
import 'package:prime/widgets/splash_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _daybook = SavedSite(
  id: '1',
  name: 'Daybook',
  url: 'https://daybook.example.com/',
);

Widget _app(Widget child) => MaterialApp(theme: LbTheme.light(), home: child);

void main() {
  group('Links', () {
    test('folder, pin and last opened survive a round trip', () {
      final at = DateTime(2026, 12, 14, 9, 12);
      final s = _daybook.copyWith(folder: 'Work', pinned: true, lastOpened: at);
      expect(SavedSite.fromJson(s.toJson()), s);
      // Links saved before folders existed still load.
      final old = SavedSite.fromJson({
        'id': '1',
        'name': 'Daybook',
        'url': 'https://daybook.example.com/',
      });
      expect(old, _daybook);
      expect(old!.pinned, isFalse);
      expect(old.folder, isNull);
    });

    test('folders, pinned and recently opened', () async {
      SharedPreferences.setMockInitialValues({});
      final store = SiteStore();
      await store.load();
      await store.add(
        name: 'Board',
        url: 'board.example.com',
        folder: ' work ',
      );
      await store.add(name: 'Bank', url: 'bank.example.in', folder: 'Bills');
      await store.add(name: 'Recipes', url: 'recipes.example.com');
      final ids = [for (final s in store.sites) s.id];
      expect(store.folders, ['Bills', 'work']);

      await store.setPinned(ids[1], true);
      expect(store.pinned.map((s) => s.name), ['Bank']);

      await store.markOpened(ids[0], at: DateTime(2026, 12, 14, 8));
      await store.markOpened(ids[2], at: DateTime(2026, 12, 14, 9));
      expect(store.recent().map((s) => s.name), ['Recipes', 'Board']);

      await store.clearHistory();
      expect(store.recent(), isEmpty);
      expect(store.pinned, hasLength(1), reason: 'pins stay');

      await store.update(ids[0], name: 'Board', url: 'board.example.com');
      expect(store.byId(ids[0])!.folder, isNull, reason: 'moved out');

      await store.removeAll();
      expect(store.sites, isEmpty);
    });

    test('folder names are tidied', () {
      expect(SiteStore.cleanFolder('  Family   photos '), 'Family photos');
      expect(SiteStore.cleanFolder('   '), isNull);
      expect(SiteStore.cleanFolder(null), isNull);
    });
  });

  group('Site settings', () {
    test('a rule covers the host and its sub-domains', () {
      final s = const SiteSettings()
          .withRule('www.Accounts.example.com', true)
          .withRule('ads.example.net', false);
      expect(s.ruleFor('accounts.example.com'), isTrue);
      expect(s.ruleFor('login.accounts.example.com'), isTrue);
      expect(s.ruleFor('x.ads.example.net'), isFalse);
      expect(s.ruleFor('example.net'), isNull);
      expect(
        s.withRule('ads.example.net', null).ruleFor('ads.example.net'),
        isNull,
      );
    });

    test('round trip, text size limits and broken data', () {
      final s = const SiteSettings(
        keepSignedIn: false,
        desktopSite: true,
        textZoom: 130,
      ).withRule('a.example.com', true);
      expect(
        SiteSettings.fromJson(s.toJson(), fallback: const SiteSettings()),
        s,
      );
      expect(const SiteSettings().copyWith(textZoom: 500).textZoom, 200);
      expect(const SiteSettings().copyWith(textZoom: 10).textZoom, 80);
      const fallback = SiteSettings(blockAds: false);
      expect(SiteSettings.fromJson('nonsense', fallback: fallback), fallback);
    });

    test('Primeshows keeps its ads; other links block them', () async {
      SharedPreferences.setMockInitialValues({});
      final store = PrivacyStore.instance;
      await store.init();
      await store.eraseAll();
      const shows = SavedSite(
        id: 'p',
        name: 'Primeshows',
        url: 'https://primeshows.org/',
      );
      expect(store.blocksAdsOn(shows), isFalse);
      expect(store.blocksAdsOn(_daybook), isTrue);
      await store.setBlockAds(false);
      expect(store.blocksAdsOn(_daybook), isFalse, reason: 'master switch');
      await store.setBlockAds(true);
    });

    test('stopped redirects are counted per link', () async {
      SharedPreferences.setMockInitialValues({});
      final store = PrivacyStore.instance;
      await store.init();
      await store.eraseAll();
      await store.recordBlockedRedirect('1');
      await store.recordBlockedRedirect('1');
      await store.recordBlockedRedirect('2');
      expect(store.blockedRedirects(siteId: '1'), 2);
      expect(store.blockedRedirects(), 3);
      await store.removeSite('1');
      expect(store.blockedRedirects(), 1);
    });

    test('rule hosts are cleaned from what people type', () {
      expect(cleanHost('https://Promo.Example.net/x?y'), 'promo.example.net');
      expect(cleanHost('www.example.com'), 'example.com');
      expect(cleanHost('not a host'), isNull);
      expect(cleanHost('localhost'), isNull);
    });
  });

  group('Ad blocking', () {
    bool blocked(String url) => AdBlock.domains.any(
      // Android needs the whole URL to match.
      (d) => RegExp('^(?:${AdBlock.filterFor(d)})\$').hasMatch(url),
    );

    test('ad servers and their sub-domains are blocked', () {
      expect(
        blocked('https://securepubads.g.doubleclick.net/tag/js/gpt.js'),
        isTrue,
      );
      expect(blocked('https://www.google-analytics.com/analytics.js'), isTrue);
      expect(blocked('http://popads.net:8080/a'), isTrue);
    });

    test('ordinary pages are not', () {
      expect(blocked('https://example.com/?ref=doubleclick.net'), isFalse);
      expect(blocked('https://daybook.example.com/notes'), isFalse);
      expect(blocked('https://www.google.com/search?q=ads'), isFalse);
    });
  });

  test('when a link was opened reads naturally', () {
    final now = DateTime(2026, 12, 14, 9, 14);
    expect(whenOpened(now, now: now), 'Just now');
    expect(whenOpened(DateTime(2026, 12, 14, 9, 12), now: now), '2 min ago');
    expect(whenOpened(DateTime(2026, 12, 14, 8, 5), now: now), 'Today, 8:05');
    expect(whenOpened(DateTime(2026, 12, 13, 18), now: now), 'Yesterday');
    expect(whenOpened(DateTime(2026, 12, 11, 18), now: now), 'Fri, 11 Dec');
    expect(whenOpened(DateTime(2026, 10, 2), now: now), '2 Oct');
    expect(whenOpened(DateTime(2025, 10, 2), now: now), '2 Oct 2025');
  });

  test('cookie expiry in words', () {
    final now = DateTime(2026, 12, 14);
    expect(
      SiteData.expiryOf(
        Cookie(name: 's', value: '1'),
        now: now,
      ),
      'Ends when you close the site',
    );
    expect(
      SiteData.expiryOf(
        Cookie(
          name: 'a',
          value: '1',
          expiresDate: DateTime(2027, 1, 12).millisecondsSinceEpoch,
        ),
        now: now,
      ),
      'Expires 12 Jan 2027',
    );
    expect(
      SiteData.expiryOf(
        Cookie(
          name: 'l',
          value: '1',
          expiresDate: DateTime(2028, 1, 1).millisecondsSinceEpoch,
        ),
        now: now,
      ),
      'Expires in 1 year',
    );
  });

  group('Screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AppDevice.isTv = false;
      await PrivacyStore.instance.init();
      await PrivacyStore.instance.eraseAll();
    });

    testWidgets('loading screen shows the site, its address and progress', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(SplashOverlay(visible: true, site: _daybook, progress: 42)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Daybook'), findsOneWidget);
      expect(find.text('daybook.example.com'), findsOneWidget);
      expect(find.text('Loading page…'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.42,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Privacy screen lists its choices', (tester) async {
      await tester.pumpWidget(_app(const PrivacyScreen()));
      await tester.pump();
      expect(find.text('Privacy and security'), findsOneWidget);
      expect(find.text('Saved links stay on this device'), findsOneWidget);
      expect(find.text('Block ads and trackers'), findsOneWidget);
      expect(find.text('0 rules'), findsOneWidget);
      await tester.tap(find.text('Block ads and trackers'));
      await tester.pump();
      expect(PrivacyStore.instance.blockAds, isFalse);
    });

    testWidgets('Site settings: switches save, rules show', (tester) async {
      await PrivacyStore.instance.saveSettings(
        _daybook.id,
        const SiteSettings()
            .withRule('accounts.example.com', true)
            .withRule('promo.example.net', false),
      );
      await tester.pumpWidget(_app(const SiteSettingsScreen(site: _daybook)));
      await tester.pump();
      expect(find.text('accounts.example.com'), findsOneWidget);
      expect(find.text('Allowed'), findsOneWidget);
      expect(find.text('promo.example.net'), findsOneWidget);
      await tester.tap(find.text('Keep me signed in'));
      await tester.pump();
      expect(PrivacyStore.instance.settingsFor(_daybook).keepSignedIn, isFalse);
    });

    testWidgets('shell menu: Forward is off without a next page', (
      tester,
    ) async {
      MoreAction? picked;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await showMoreSheet(
                context,
                currentPath: '/',
                site: _daybook,
                info: const ShellMenuInfo(
                  canGoBack: true,
                  textZoom: 110,
                  blocksAds: true,
                  redirectsStopped: 1,
                  cookieCount: 12,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Text 110%'), findsOneWidget);
      expect(
        find.text('Ad blocking on · 1 redirect stopped · 12 cookies'),
        findsOneWidget,
      );
      await tester.tap(find.text('Forward'));
      await tester.pumpAndSettle();
      expect(picked, isNull, reason: 'disabled');
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();
      expect(picked?.type, MoreActionType.find);
    });
  });
}
