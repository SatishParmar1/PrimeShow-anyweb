import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/models/site_nav.dart';
import 'package:prime/services/site_icons.dart';
import 'package:prime/utils/nav_icons.dart';

void main() {
  group('Site tabs', () {
    const news = NavLink('News', '/news');
    const sport = NavLink('Sport', '/sport');
    const video = NavLink('Video', '/video');
    const shop = NavLink('Shop', '/shop');

    test('with no menu found, tabs are Home, Back, Forward and Reload', () {
      expect(const SiteNav().tabs, TabSlot.builtIn);
      expect(const SiteNav(found: [news]).tabs, TabSlot.builtIn);
    });

    test('automatic tabs are Home and the first three pages found', () {
      final tabs = const SiteNav(found: [news, sport, video, shop]).tabs;
      expect(tabs, [
        const TabSlot.home(),
        const TabSlot.page(news),
        const TabSlot.page(sport),
        const TabSlot.page(video),
      ]);
    });

    test("the user's own tabs replace the automatic ones", () {
      final nav = const SiteNav(
        found: [news, sport],
      ).copyWith(chosen: [const TabSlot.page(sport), const TabSlot.reload()]);
      expect(nav.isAutomatic, isFalse);
      expect(nav.tabs, [const TabSlot.page(sport), const TabSlot.reload()]);
      expect(nav.copyWith(automatic: true).isAutomatic, isTrue);
    });

    test('tabs survive a save/load round trip', () {
      final nav = SiteNav(
        found: const [news, sport],
        siteBarFound: true,
        hideSiteBar: false,
        chosen: const [TabSlot.home(), TabSlot.page(sport)],
      );
      final back = SiteNav.fromJson(nav.toJson());
      expect(back.found, nav.found);
      expect(back.siteBarFound, isTrue);
      expect(back.hideSiteBar, isFalse);
      expect(back.chosen, nav.chosen);
    });

    test('a page tab matches its own page and the pages below it', () {
      expect(news.matches('/news'), isTrue);
      expect(news.matches('/news/123'), isTrue);
      expect(news.matches('/newsletter'), isFalse);
      expect(const NavLink('Find', '/search?q=').matches('/search'), isTrue);
    });

    test('broken stored data falls back to automatic tabs', () {
      expect(SiteNav.fromJson('nonsense').tabs, TabSlot.builtIn);
      expect(SiteNav.fromJson({'chosen': 'x'}).isAutomatic, isTrue);
    });
  });

  group('Tab icons', () {
    test('common words pick a matching icon', () {
      expect(
        NavIcons.forLink(const NavLink('Live TV', '/live')).$2,
        Icons.live_tv_rounded,
      );
      expect(
        NavIcons.forLink(const NavLink('Search', '/s')).$2,
        Icons.manage_search_rounded,
      );
      expect(
        NavIcons.forLink(const NavLink('Activity', '/a')).$2,
        isNot(Icons.live_tv_rounded),
      );
    });
  });

  group('Website logos', () {
    final base = Uri.parse('https://example.com/start/');

    test('apple-touch-icon comes first, then SVG, then the largest size', () {
      const html = '''
<link rel="icon" href="/favicon-16.png" sizes="16x16">
<link rel="icon" type="image/png" href="icon-96.png" sizes="96x96">
<link rel="apple-touch-icon" href="https://cdn.example.com/touch.png">
<link rel="icon" href="/logo.svg" type="image/svg+xml">
<link rel="stylesheet" href="/site.css">''';
      expect(SiteIcons.iconLinksIn(html, base).map((u) => u.toString()), [
        'https://cdn.example.com/touch.png',
        'https://example.com/logo.svg',
        'https://example.com/start/icon-96.png',
        'https://example.com/favicon-16.png',
      ]);
    });

    test("a build tool's placeholder logo is not the site's logo", () {
      const html = '<link rel="icon" type="image/svg+xml" href="/vite.svg">';
      expect(SiteIcons.iconLinksIn(html, base), isEmpty);
    });

    test('mask icons and links without an address are skipped', () {
      const html = '''
<link rel="mask-icon" href="/mask.svg">
<link rel="icon">
<LINK REL='shortcut icon' HREF='/f.ico'>''';
      expect(SiteIcons.iconLinksIn(html, base).map((u) => u.toString()), [
        'https://example.com/f.ico',
      ]);
    });
  });
}
