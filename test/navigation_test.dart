import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/main.dart';
import 'package:prime/models/saved_site.dart';
import 'package:prime/services/first_run.dart';
import 'package:prime/services/privacy_store.dart';
import 'package:prime/services/site_icons.dart';
import 'package:prime/services/site_nav_store.dart';
import 'package:prime/services/site_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_webview.dart';

/// Lets animations and post-frame work run, frame by frame.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _skipTours(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    final skip = find.text('Skip tour');
    if (skip.evaluate().isEmpty) return;
    await t.tap(skip.first);
    await _settle(t);
  }
}

Future<void> _start(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const PrimeshowsApp());
  await _settle(t);
}

void main() {
  setUp(() async {
    InAppWebViewPlatform.instance = FakeWebViewPlatform();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'com.llfbandit.app_links/events',
      'com.llfbandit.app_links/messages',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    SharedPreferences.setMockInitialValues({
      'intro_seen_v1': true,
      'saved_sites_v1': jsonEncode([
        const SavedSite(
          id: '1',
          name: 'Daybook',
          url: 'https://daybook.example.com/',
          pinned: true,
          folder: 'Work',
        ).toJson(),
        const SavedSite(
          id: '2',
          name: 'Board',
          url: 'https://board.example.com/',
        ).toJson(),
      ]),
    });
    await FirstRun.init();
    await SiteNavStore.init();
    await SiteIcons.instance.init();
    await PrivacyStore.instance.init();
    await SiteStore.instance.load();
  });

  testWidgets('opening a site and coming back keeps the Lobby intact', (
    t,
  ) async {
    await _start(t);
    await _skipTours(t);

    await t.tap(find.text('Board').last);
    await _settle(t);
    expect(find.text('web page'), findsOneWidget);
    await _skipTours(t);

    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text('All links'), findsOneWidget);
    expect(find.text('Recently opened'), findsOneWidget);

    // Again from Pinned, with "Recently opened" now above the list.
    await t.tap(find.text('Daybook').first);
    await _settle(t);
    expect(find.text('web page'), findsOneWidget);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(SiteStore.instance.recent().map((s) => s.name), [
      'Daybook',
      'Board',
    ]);
  });

  testWidgets('the Lobby tour runs every step over Pinned and Recent', (
    t,
  ) async {
    await SiteStore.instance.markOpened('2');
    await _start(t);
    var steps = 0;
    while (steps < 5) {
      final next = find.text('Next');
      final done = find.text('Got it');
      if (next.evaluate().isNotEmpty) {
        await t.tap(next.last);
      } else if (done.evaluate().isNotEmpty) {
        await t.tap(done.last);
      } else {
        break;
      }
      steps++;
      await _settle(t);
    }
    expect(steps, 3);
  });

  testWidgets('Privacy, the pinned sheet and folder chips', (t) async {
    await _start(t);
    await _skipTours(t);

    await t.tap(find.byTooltip('Privacy and security'));
    await _settle(t);
    expect(find.text('Nothing leaves this device'), findsOneWidget);
    await t.tap(find.text('Block ads and trackers'));
    await _settle(t);
    expect(PrivacyStore.instance.blockAds, isFalse);
    await t.tap(find.text('Links'));
    await _settle(t);

    await t.longPress(find.text('Daybook').first);
    await _settle(t);
    await t.tap(find.text('Unpin'));
    await _settle(t);
    expect(find.text('Pinned'), findsNothing);

    await t.tap(find.text('Work').first);
    await _settle(t);
    expect(find.text('Board'), findsNothing);
    await t.tap(find.text('All'));
    await _settle(t);
    expect(find.text('Board'), findsOneWidget);
  });
}
