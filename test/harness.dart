// Shared set-up for the app-level tests: a stand-in web view, two saved links,
// the app's real fonts, and screenshots on request.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/main.dart';
import 'package:prime/models/saved_site.dart';
import 'package:prime/services/first_run.dart';
import 'package:prime/services/privacy_store.dart';
import 'package:prime/services/site_data.dart';
import 'package:prime/services/site_icons.dart';
import 'package:prime/services/site_nav_store.dart';
import 'package:prime/services/site_store.dart';
import 'package:prime/utils/app_device.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fake_webview.dart';

/// Screen sizes every screen is checked at (logical pixels).
class Screen {
  const Screen(this.name, this.size, {this.tv = false, this.textScale = 1});
  final String name;
  final Size size;
  final bool tv;
  final double textScale;
}

const smallPhone = Screen('small-phone', Size(320, 640), textScale: 1.3);
const phone = Screen('phone', Size(390, 844));
const phoneLandscape = Screen('phone-landscape', Size(844, 390));
const tablet = Screen('tablet', Size(1280, 800));
const tv = Screen('tv', Size(1920, 1080), tv: true);
const allScreens = [smallPhone, phone, phoneLandscape, tablet, tv];

/// Two saved links: Daybook (pinned, in Work) and Board.
List<SavedSite> get seedSites => const [
  SavedSite(
    id: '1',
    name: 'Daybook',
    url: 'https://daybook.example.com/',
    pinned: true,
    folder: 'Work',
  ),
  SavedSite(id: '2', name: 'Board', url: 'https://board.example.com/'),
];

/// Fresh app state before each test. Call it inside the test body, not in
/// setUp: the stores' queues must belong to the test's own fake-async zone.
Future<void> resetApp({
  List<SavedSite>? sites,
  bool introSeen = true,
  bool toursSeen = false,
}) async {
  InAppWebViewPlatform.instance = FakeWebViewPlatform();
  FakeWeb.reset();
  AppDevice.isTv = false;
  SiteStore.instance.resetForTest();
  SiteData.resetForTest();
  // AppTelemetry and the notification inbox read their values from here.
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final channel in [
    'com.llfbandit.app_links/events',
    'com.llfbandit.app_links/messages',
    'dev.fluttercommunity.plus/share',
    'dev.fluttercommunity.plus/connectivity',
    'dev.fluttercommunity.plus/connectivity_status',
    'primeshows/device',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
      if (call.method == 'check') return ['wifi'];
      return null;
    });
  }
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/url_launcher'),
    (_) async => true,
  );
  final values = <String, Object>{
    'saved_sites_v1': jsonEncode([
      for (final s in sites ?? seedSites) s.toJson(),
    ]),
  };
  if (introSeen) values['intro_seen_v1'] = true;
  SharedPreferences.setMockInitialValues(values);
  await FirstRun.init();
  if (toursSeen) {
    for (final tour in const [
      FirstRun.lobbyEmptyTour,
      FirstRun.lobbyTour,
      FirstRun.shellTour,
    ]) {
      await FirstRun.markTourSeen(tour);
    }
  }
  await SiteNavStore.init();
  await SiteIcons.instance.init();
  await PrivacyStore.instance.init();
  await SiteStore.instance.load();
}

bool _fontsLoaded = false;

/// The app's own fonts, so screenshots show real text, not boxes.
Future<void> loadFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final families = {
    'Outfit': ['Outfit-Medium', 'Outfit-SemiBold', 'Outfit-Bold'],
    'Inter': ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      final bytes = File('assets/fonts/$f.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  // Icons.
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter';
  final icons = File(
    '$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

final GlobalKey _shotKey = GlobalKey();

/// Starts the app at [screen].
Future<void> startApp(WidgetTester t, {Screen screen = phone}) async {
  t.view.physicalSize = screen.size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = screen.textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  AppDevice.isTv = screen.tv;
  addTearDown(() => AppDevice.isTv = false);
  await t.pumpWidget(
    RepaintBoundary(key: _shotKey, child: const PrimeshowsApp()),
  );
  await settle(t);
}

/// Lets animations and post-frame work run, frame by frame.
Future<void> settle(WidgetTester t, [int frames = 30]) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Closes any tour: "Skip tour", or "Got it" on a one-step tour.
Future<void> skipTours(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    var button = find.text('Skip tour');
    if (button.evaluate().isEmpty) button = find.text('Got it');
    if (button.evaluate().isEmpty) return;
    await t.tap(button.first);
    await settle(t);
  }
}

Future<void> tapText(WidgetTester t, String text, {bool last = false}) async {
  final f = find.text(text);
  expect(f, findsWidgets, reason: 'no "$text" on screen');
  await t.ensureVisible(last ? f.last : f.first);
  await t.pump();
  await t.tap(last ? f.last : f.first);
  await settle(t);
}

Future<void> tapTooltip(WidgetTester t, String tooltip) async {
  final f = find.byTooltip(tooltip);
  expect(f, findsWidgets, reason: 'no "$tooltip" button');
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first);
  await settle(t);
}

/// Android's Back button.
Future<void> pressBack(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await settle(t);
}

/// Where screenshots go; set with --dart-define=SHOTS=folder.
const String shotDir = String.fromEnvironment('SHOTS');

/// Saves what is on screen as `<name>.png` when [shotDir] is set.
Future<void> shot(WidgetTester t, String name) async {
  if (shotDir.isEmpty) return;
  await t.runAsync(() async {
    final boundary =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$shotDir/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}
