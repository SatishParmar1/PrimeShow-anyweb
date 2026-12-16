// Draws the LinkBank store listing, launcher icon and splash images with the
// app's own design code, so every colour and type size comes from LbColors /
// LbType. Skipped in normal test runs. To regenerate, from the project root:
//
//   flutter test test/store/store_assets_test.dart --dart-define=STORE_OUT=.
//
// then `dart run flutter_launcher_icons` and
// `dart run flutter_native_splash:create`. See store/PLAY_STORE.md.
//
// Layout: flat colour blocks from the palette (Midnight, Rose, Cream), a
// flush-left headline on the margin, the device cropped by the bottom edge,
// one magnified slice of the same real screen with a hard flat shadow, and
// the LinkBank symbol cropped large, tone on tone, behind. No gradients,
// glows or light purple.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/design/design.dart';
import 'package:prime/models/saved_site.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../harness.dart';

/// Project root to write into; empty skips every test here.
const String _out = String.fromEnvironment('STORE_OUT');
const bool _skip = _out == '';

/// The store screenshots' links: made-up sites on example domains.
const List<SavedSite> _shotSites = [
  SavedSite(
    id: 's1',
    name: 'Daybook',
    url: 'https://daybook.example.com/',
    pinned: true,
    folder: 'Work',
  ),
  SavedSite(
    id: 's2',
    name: 'Board',
    url: 'https://board.example.com/',
    pinned: true,
    folder: 'Work',
  ),
  SavedSite(
    id: 's3',
    name: 'Recipe box',
    url: 'https://recipes.example.org/',
    pinned: true,
  ),
  SavedSite(
    id: 's4',
    name: 'Team chat',
    url: 'https://chat.example.net/',
    pinned: true,
    folder: 'Work',
  ),
  SavedSite(
    id: 's5',
    name: 'Bills',
    url: 'https://bills.example.com/',
    folder: 'Home',
  ),
  SavedSite(id: 's6', name: 'Weather', url: 'https://weather.example.org/'),
  SavedSite(
    id: 's7',
    name: 'Reading list',
    url: 'https://read.example.net/',
    folder: 'Home',
  ),
];

/// One phone screenshot: the capture, its headline (line breaks set by hand),
/// its colour block, and the slice of the screen shown magnified, as
/// fractions of the screen's height.
class _Panel {
  const _Panel(
    this.name,
    this.headline,
    this.bg,
    this.zoomTop,
    this.zoomBottom,
  );

  final String name;
  final String headline;
  final Color bg;
  final double zoomTop;
  final double zoomBottom;
}

const List<_Panel> _panels = [
  _Panel('1-lobby', 'Your websites,\nas apps', LbColors.midnight, 0.222, 0.4),
  _Panel('2-add-link', 'Add a link\nin seconds', LbColors.rose, 0.516, 0.734),
  _Panel(
    '3-site-menu',
    'One menu\non every site',
    LbColors.cream,
    0.233,
    0.402,
  ),
  _Panel(
    '4-site-settings',
    'You decide what\na site can do',
    LbColors.midnight,
    0.43,
    0.565,
  ),
  _Panel('5-search', 'Find any\nlink fast', LbColors.rose, 0.215, 0.5),
  _Panel(
    '6-link-options',
    'Hold a link\nto manage it',
    LbColors.cream,
    0.72,
    0.985,
  ),
];

final GlobalKey _canvasKey = GlobalKey();

void main() {
  setUpAll(() async {
    await loadFonts();
    // AppTelemetry reads its switches from here.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  // ---- Icons and splash ----------------------------------------------------

  testWidgets('Play icon', (t) async {
    await _draw(t, const Size(1024, 1024), const _PlayIcon(), [
      ('store/icon_512.png', 0.5),
      ('assets/icon/logo_mono.png', 0.5),
    ]);
  }, skip: _skip);

  testWidgets('launcher icon, adaptive layers', (t) async {
    await _draw(t, const Size(1024, 1024), const _PlayIcon(), [
      ('assets/icon/icon.png', 1),
    ]);
    await _draw(
      t,
      const Size(1024, 1024),
      const ColoredBox(color: LbColors.cream),
      [('assets/icon/icon_background.png', 1)],
    );
    // Adaptive foreground: the visible part is the middle 72 of 108 dp, so
    // the symbol is half the canvas (three quarters of what shows).
    await _draw(
      t,
      const Size(1024, 1024),
      const Center(child: _MonoSymbol(width: 512)),
      [('assets/icon/icon_foreground.png', 1)],
    );
  }, skip: _skip);

  testWidgets('launch splash', (t) async {
    await _draw(
      t,
      const Size(768, 768),
      const Center(child: _MonoSymbol(width: 470)),
      [('assets/icon/launch_splash.png', 1)],
    );
    // Android 12 shows the middle 640 px circle of a 960 px image.
    await _draw(
      t,
      const Size(960, 960),
      const Center(child: _MonoSymbol(width: 500)),
      [('assets/icon/launch_splash_android12.png', 1)],
    );
  }, skip: _skip);

  testWidgets('TV banner', (t) async {
    await _draw(t, const Size(640, 360), const _TvBanner(), [
      ('store/tv_banner_1280x720.png', 2),
      ('android/app/src/main/res/drawable-xhdpi/tv_banner.png', 0.5),
      ('android/app/src/main/res/drawable-xxhdpi/tv_banner.png', 0.75),
      ('android/app/src/main/res/drawable-xxxhdpi/tv_banner.png', 1),
    ]);
  }, skip: _skip);

  // ---- Screens -------------------------------------------------------------
  // Each screen is captured from the real app, then placed in the artwork.

  final screens = <String, ui.Image>{};

  // All captures run in one test: SiteStore queues its writes on one future
  // for the whole process, and a later test's fake clock never runs it. Each
  // capture still starts from a fresh app.
  final captures = <Future<void> Function(WidgetTester t)>[];
  void grab(
    String name,
    Future<void> Function(WidgetTester t) steps, {
    Screen screen = phone,
    double ratio = 2,
  }) {
    captures.add((t) async {
      debugPrint('capture $name');
      await t.pumpWidget(const SizedBox());
      await resetApp(sites: _shotSites, toursSeen: true);
      await startApp(t, screen: screen);
      // Same layout at the capture's density, so images decode sharp.
      t.view.physicalSize = screen.size * ratio;
      t.view.devicePixelRatio = ratio;
      await settle(t, 2);
      await _loadLogo(t);
      await steps(t);
      screens[name] = await _grabApp(t, ratio);
    });
  }

  grab('1-lobby', (t) async {});
  grab('2-add-link', (t) async {
    await tapText(t, 'Add link');
    await t.enterText(
      find.widgetWithText(TextField, 'example.com'),
      'notes.example.com',
    );
    await settle(t);
  });
  grab('3-site-menu', (t) async {
    await tapText(t, 'Board', last: true);
    await t.tap(find.text('More').last);
    await settle(t);
  });
  grab('4-site-settings', (t) async {
    await tapText(t, 'Board', last: true);
    await t.tap(find.text('More').last);
    await settle(t);
    await tapText(t, 'Site settings');
  });
  grab('5-search', (t) async {
    await t.enterText(find.byType(TextField).first, 'bo');
    await settle(t);
  });
  grab('6-link-options', (t) async {
    // The first match is the pinned tile; holding it opens its options.
    await t.longPress(find.text('Recipe box').first);
    await settle(t);
  });
  grab('tablet-lobby', (t) async {}, screen: tablet, ratio: 1.25);
  grab(
    'tablet-add-link',
    (t) => tapText(t, 'Add link'),
    screen: tablet,
    ratio: 1.25,
  );

  // TV (1920 × 1080): the real TV screens, no artwork.
  grab('tv-lobby', (t) async {}, screen: tv, ratio: 1);
  grab('tv-add-link', (t) => tapText(t, 'Add link'), screen: tv, ratio: 1);

  // Foldables: the bare screens, in the ratios Play asks for.
  Future<void> siteSettings(WidgetTester t) async {
    await tapText(t, 'Board', last: true);
    await t.tap(find.text('More').last);
    await settle(t);
    await tapText(t, 'Site settings');
  }

  const foldables = [
    'foldable/1-unfolded-1x1',
    'foldable/2-unfolded-4x3',
    'foldable/3-folded-10x16',
    'foldable/4-unfolded-3x4',
    'foldable/5-folded-10x16',
  ];
  grab(
    foldables[0],
    (t) async {},
    screen: const Screen('fold-square', Size(800, 800)),
    ratio: 2.5,
  );
  grab(
    foldables[1],
    (t) async {
      await tapText(t, 'Add link');
      await t.enterText(
        find.widgetWithText(TextField, 'example.com'),
        'notes.example.com',
      );
      await settle(t);
    },
    screen: const Screen('fold-landscape', Size(880, 660)),
    ratio: 2.5,
  );
  grab(
    foldables[2],
    (t) async {},
    screen: const Screen('fold-cover', Size(400, 640)),
    ratio: 3,
  );
  grab(
    foldables[3],
    siteSettings,
    screen: const Screen('fold-portrait', Size(690, 920)),
    ratio: 2.5,
  );
  grab(
    foldables[4],
    siteSettings,
    screen: const Screen('fold-cover', Size(400, 640)),
    ratio: 3,
  );

  testWidgets('capture the app', (t) async {
    for (final capture in captures) {
      await capture(t);
    }
    for (final name in foldables) {
      await _savePng(t, screens[name]!, 'store/screenshots/$name.png');
    }
    await _savePng(t, screens['tv-lobby']!, 'store/screenshots/tv/1-lobby.png');
    await _savePng(
      t,
      screens['tv-add-link']!,
      'store/screenshots/tv/2-add-link.png',
    );
  }, skip: _skip);

  testWidgets('phone screenshots', (t) async {
    for (var i = 0; i < _panels.length; i++) {
      final panel = _panels[i];
      await _draw(
        t,
        const Size(1080, 1920),
        _PhoneShot(
          screen: screens[panel.name]!,
          panel: panel,
          phoneLeft: i.isOdd,
        ),
        [('store/screenshots/phone/${panel.name}.png', 1)],
      );
    }
  }, skip: _skip);

  testWidgets('feature graphic', (t) async {
    await _draw(
      t,
      const Size(1024, 500),
      _FeatureGraphic(screen: screens['1-lobby']!),
      [('store/feature_graphic_1024x500.png', 1)],
    );
  }, skip: _skip);

  testWidgets('tablet screenshots', (t) async {
    await _draw(
      t,
      const Size(1920, 1200),
      _TabletShot(
        screen: screens['tablet-lobby']!,
        headline: 'Every site,\none tap away',
        bg: LbColors.cream,
      ),
      [('store/screenshots/tablet/1-lobby.png', 1)],
    );
    await _draw(
      t,
      const Size(1920, 1200),
      _TabletShot(
        screen: screens['tablet-add-link']!,
        headline: 'Add a link,\nset its rules',
        bg: LbColors.rose,
      ),
      [('store/screenshots/tablet/2-add-link.png', 1)],
    );
  }, skip: _skip);
}

// ---- Capture helpers ------------------------------------------------------

/// Decodes the header logo, which a test would otherwise leave blank.
Future<void> _loadLogo(WidgetTester t) async {
  for (final e in find.byType(Image).evaluate().toList()) {
    await t.runAsync(() => precacheImage((e.widget as Image).image, e));
  }
  await settle(t, 2);
}

/// What the app shows now, at [ratio] × its logical size.
Future<ui.Image> _grabApp(WidgetTester t, double ratio) async {
  final root = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  return (await t.runAsync(() => root.toImage(pixelRatio: ratio)))!;
}

/// Lays [child] out at [size] logical px and writes it once per target, each
/// at its own pixel ratio.
Future<void> _draw(
  WidgetTester t,
  Size size,
  Widget child,
  List<(String, double)> targets,
) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: DefaultTextStyle(
        style: LbType.body,
        child: RepaintBoundary(
          key: _canvasKey,
          child: SizedBox.fromSize(size: size, child: child),
        ),
      ),
    ),
  );
  await t.pump();
  final boundary =
      _canvasKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  for (final (file, ratio) in targets) {
    final image = (await t.runAsync(
      () => boundary.toImage(pixelRatio: ratio),
    ))!;
    await _savePng(t, image, file);
  }
}

Future<void> _savePng(WidgetTester t, ui.Image image, String file) async {
  await t.runAsync(() async {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$file')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

// ---- Pieces ---------------------------------------------------------------

bool _isDark(Color bg) => bg == LbColors.midnight;

/// Type and outlines on [bg].
Color _ink(Color bg) => _isDark(bg) ? LbColors.cream : LbColors.midnight;

/// The giant background symbol: one step darker than [bg].
Color _tone(Color bg) =>
    _isDark(bg) ? LbColors.violet : Color.lerp(bg, LbColors.midnight, 0.07)!;

/// Display headline: Outfit SemiBold, tight leading, slight negative tracking.
TextStyle _display(double size, Color color) => LbType.title.copyWith(
  fontSize: size,
  height: 0.98,
  letterSpacing: -0.025 * size,
  color: color,
);

/// The monochrome symbol in one colour, large, behind the artwork.
class _BigSymbol extends StatelessWidget {
  const _BigSymbol({required this.width, required this.color});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      child: _MonoSymbol(width: width),
    );
  }
}

/// A captured screen in a plain device outline.
class _Device extends StatelessWidget {
  const _Device({
    required this.screen,
    required this.width,
    required this.bezel,
    required this.radius,
    required this.color,
  });

  final ui.Image screen;
  final double width;
  final double bezel;
  final double radius;
  final Color color;

  double get screenHeight => width * screen.height / screen.width;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(bezel),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius + bezel),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: RawImage(
          image: screen,
          width: width,
          height: screenHeight,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// A horizontal slice of [screen] (from [top] to [bottom], as fractions of
/// its height), drawn [width] wide in an outlined card with a hard shadow.
class _Zoom extends StatelessWidget {
  const _Zoom({
    required this.screen,
    required this.top,
    required this.bottom,
    required this.width,
    required this.ink,
    required this.shadow,
  });

  final ui.Image screen;
  final double top;
  final double bottom;
  final double width;
  final Color ink;
  final Color shadow;

  static const double inset = 0.03;
  static const double border = 4;

  Rect get source => Rect.fromLTRB(
    screen.width * inset,
    screen.height * top,
    screen.width * (1 - inset),
    screen.height * bottom,
  );

  double get height => width * source.height / source.width + border * 2;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: LbColors.page,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: ink, width: border),
        boxShadow: [BoxShadow(color: shadow, offset: const Offset(14, 14))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CustomPaint(painter: _SlicePainter(screen, source)),
      ),
    );
  }
}

class _SlicePainter extends CustomPainter {
  _SlicePainter(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_SlicePainter old) => old.image != image;
}

/// 1080 × 1920: headline flush left on the 96 px margin, the phone on one
/// side cropped by the bottom edge, the magnified slice overlapping it from
/// the other side at the height where that slice sits in the phone.
class _PhoneShot extends StatelessWidget {
  const _PhoneShot({
    required this.screen,
    required this.panel,
    required this.phoneLeft,
  });

  final ui.Image screen;
  final _Panel panel;
  final bool phoneLeft;

  static const double margin = 96;
  static const double phoneTop = 560;
  static const double phoneWidth = 640;
  static const double bezel = 14;
  static const double zoomWidth = 760;

  @override
  Widget build(BuildContext context) {
    final bg = panel.bg;
    final ink = _ink(bg);
    final device = _Device(
      screen: screen,
      width: phoneWidth,
      bezel: bezel,
      radius: 52,
      color: ink,
    );
    final zoom = _Zoom(
      screen: screen,
      top: panel.zoomTop,
      bottom: panel.zoomBottom,
      width: zoomWidth,
      ink: ink,
      shadow: _isDark(bg) ? LbColors.rose : LbColors.midnight,
    );
    final sliceMiddle =
        phoneTop +
        bezel +
        device.screenHeight * (panel.zoomTop + panel.zoomBottom) / 2;
    final zoomTop = (sliceMiddle - zoom.height / 2).clamp(
      phoneTop + 40,
      1920 - margin - zoom.height,
    );
    const phoneOuter = phoneWidth + bezel * 2;

    return ColoredBox(
      color: bg,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: phoneLeft ? 360 : -560,
            top: 1040,
            child: _BigSymbol(width: 1280, color: _tone(bg)),
          ),
          Positioned(
            left: margin,
            top: 120,
            child: Text(panel.headline, style: _display(112, ink)),
          ),
          Positioned(
            left: phoneLeft ? margin : 1080 - margin - phoneOuter,
            top: phoneTop,
            child: device,
          ),
          Positioned(
            left: phoneLeft ? 1080 - margin - zoomWidth : margin,
            top: zoomTop,
            child: zoom,
          ),
        ],
      ),
    );
  }
}

/// 1024 × 500: Cream block, monochrome logo and headline on the left margin,
/// the phone on the right cropped by the bottom edge.
class _FeatureGraphic extends StatelessWidget {
  const _FeatureGraphic({required this.screen});

  final ui.Image screen;

  @override
  Widget build(BuildContext context) {
    const bg = LbColors.cream;
    return ColoredBox(
      color: bg,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: 420,
            top: 150,
            child: _BigSymbol(width: 760, color: _tone(bg)),
          ),
          Positioned(
            left: 88,
            top: 88,
            bottom: 88,
            width: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _MonoSymbol(width: 92),
                    const SizedBox(width: 16),
                    Text('LinkBank', style: _display(36, _ink(bg))),
                  ],
                ),
                const Spacer(),
                Text('Your websites,\nas apps', style: _display(64, _ink(bg))),
              ],
            ),
          ),
          Positioned(
            right: 88,
            top: 72,
            child: _Device(
              screen: screen,
              width: 290,
              bezel: 8,
              radius: 26,
              color: _ink(bg),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1920 × 1200: headline flush left on a 160 px margin, the tablet below
/// and to the right, cropped by the right and bottom edges.
class _TabletShot extends StatelessWidget {
  const _TabletShot({
    required this.screen,
    required this.headline,
    required this.bg,
  });

  final ui.Image screen;
  final String headline;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: bg,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: -360,
            top: 560,
            child: _BigSymbol(width: 1300, color: _tone(bg)),
          ),
          Positioned(
            left: 160,
            top: 140,
            child: Text(headline, style: _display(104, _ink(bg))),
          ),
          Positioned(
            left: 760,
            top: 460,
            child: _Device(
              screen: screen,
              width: 1360,
              bezel: 18,
              radius: 30,
              color: _ink(bg),
            ),
          ),
        ],
      ),
    );
  }
}

/// The brand sheet's monochrome symbol: the Midnight loop in front, the other
/// loop behind it at 55 %, the keyhole cut out. Same paths as
/// store/linkbank-symbol-mono.svg, traced from the sheet.
class _MonoSymbol extends StatelessWidget {
  const _MonoSymbol({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, width * _MonoPainter.box.height / _MonoPainter.box.width),
    painter: const _MonoPainter(),
  );
}

class _MonoPainter extends CustomPainter {
  const _MonoPainter();

  static const Rect box = Rect.fromLTRB(85.2, 78.7, 1914.8, 925.3);

  static final Path _front = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(701.1, 502)
    ..cubicTo(881.1, 254.6, 1174.3, 78.7, 1462.8, 78.7)
    ..cubicTo(1708.2, 78.7, 1914.8, 217.4, 1914.8, 502)
    ..cubicTo(1914.8, 786.6, 1708.2, 925.3, 1462.8, 925.3)
    ..cubicTo(1174.3, 925.3, 881.1, 749.4, 701.1, 502)
    ..close()
    ..moveTo(1104.1, 502)
    ..cubicTo(1240.2, 371.3, 1384.4, 352, 1447.6, 352)
    ..cubicTo(1525.2, 352, 1616.6, 393.6, 1616.6, 502)
    ..cubicTo(1616.6, 610.4, 1525.2, 652, 1447.6, 652)
    ..cubicTo(1384.4, 652, 1240.2, 632.7, 1104.1, 502)
    ..close();

  static final Path _key = Path.combine(
    PathOperation.union,
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(1000, 430), radius: 70)),
    Path()
      ..moveTo(963, 480)
      ..lineTo(1037, 480)
      ..lineTo(1053, 598)
      ..lineTo(947, 598)
      ..close(),
  );

  /// The front loop mirrored, less what the front loop covers.
  static final Path _back = Path.combine(
    PathOperation.difference,
    _front.transform(
      (Matrix4.identity()
            ..setEntry(0, 0, -1)
            ..setEntry(0, 3, 2000))
          .storage,
    ),
    _front,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / box.width)
      ..translate(-box.left, -box.top)
      ..drawPath(
        _back,
        Paint()..color = LbColors.midnight.withValues(alpha: 0.55),
      )
      ..drawPath(
        Path.combine(PathOperation.difference, _front, _key),
        Paint()..color = LbColors.midnight,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_MonoPainter old) => false;
}

/// Play, launcher and header icon: the monochrome symbol on Cream, full bleed
/// (Play and the launchers round the corners themselves).
class _PlayIcon extends StatelessWidget {
  const _PlayIcon();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: LbColors.cream,
    child: Center(child: _MonoSymbol(width: 760)),
  );
}

class _TvBanner extends StatelessWidget {
  const _TvBanner();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: LbColors.cream,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _MonoSymbol(width: 180),
            const SizedBox(width: 28),
            Text('LinkBank', style: _display(76, LbColors.midnight)),
          ],
        ),
      ),
    );
  }
}
