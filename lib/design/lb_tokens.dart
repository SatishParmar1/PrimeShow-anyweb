import 'package:flutter/material.dart';

/// LinkBank design language v1.1 – every colour, type size, space, radius and
/// duration the app uses. Screens and widgets read values from here (or from
/// the theme built from here), never as literals.
///
/// Two surfaces:
///  * App pages – blush page, white cards, Violet buttons, Mauve links.
///  * Shell – menus and alerts drawn over a website: Midnight / Violet with
///    Cream text, so they never blend into the site.
abstract final class LbColors {
  // ---- Brand palette -------------------------------------------------------
  /// Text, shell, TV.
  static const Color midnight = Color(0xFF190019);

  /// Main buttons, sheets.
  static const Color violet = Color(0xFF2B124C);

  /// Selected on dark.
  static const Color plum = Color(0xFF522B5B);

  /// Links, switches, progress.
  static const Color mauve = Color(0xFF854F6C);

  /// Focus, accents on dark.
  static const Color rose = Color(0xFFDFB6B2);

  /// Text on dark.
  static const Color cream = Color(0xFFFBE4D8);

  // ---- App pages (light) ---------------------------------------------------
  static const Color page = Color(0xFFF6EEEC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color text = midnight;

  /// Labels under site tiles.
  static const Color textStrong = Color(0xFF3A2A3C);
  static const Color textSecondary = Color(0xFF5B475E);
  static const Color textMuted = Color(0xFF746475);

  /// Chevrons and other decorative marks.
  static const Color chevron = Color(0xFFA99AA8);

  /// Section rules and panel edges.
  static const Color rule = Color(0xFFE6D6D3);

  /// Lines between rows inside a white card.
  static const Color hairline = Color(0xFFF0E4E1);

  /// Outline of secondary buttons.
  static const Color outline = Color(0xFFE0CFCC);

  /// Outline of idle tiles on TV.
  static const Color tileOutline = Color(0xFFEFE3E0);
  static const Color segmentTrack = Color(0xFFEADCD9);
  static const Color switchOff = Color(0xFFE3D3D0);
  static const Color sheetHandle = Color(0xFFD6C5C2);

  /// Dims the page behind a sheet or dialog (Midnight at 60 %).
  static const Color scrim = Color(0x99190019);

  // ---- Status --------------------------------------------------------------
  static const Color allowed = Color(0xFF2E7D4F);
  static const Color allowedBg = Color(0xFFE6F2EA);
  static const Color danger = Color(0xFFB4233A);
  static const Color dangerBg = Color(0xFFFBE9EA);
  static const Color allowedOnDark = Color(0xFF9FD8A8);

  // ---- Shell (Cream over Midnight / Violet) -------------------------------
  static const Color onDark = cream;

  /// Cream at 75 %.
  static const Color onDarkSecondary = Color(0xBFFBE4D8);

  /// Cream at 62 %.
  static const Color onDarkMuted = Color(0x9EFBE4D8);

  /// Cream at 40 % – chevrons on dark.
  static const Color onDarkFaint = Color(0x66FBE4D8);

  /// Cream at 24 % – sheet handle on dark.
  static const Color onDarkHandle = Color(0x3DFBE4D8);

  /// Cream at 12 % – secondary buttons on dark.
  static const Color onDarkFillStrong = Color(0x1FFBE4D8);

  /// Cream at 7 % – tiles and groups inside the shell menu.
  static const Color onDarkFill = Color(0x12FBE4D8);

  // ---- Site tiles ----------------------------------------------------------
  /// Background of a saved site's square icon, picked by its domain.
  static const List<Color> siteTiles = [
    Color(0xFF3F7A68),
    Color(0xFF4D52B0),
    Color(0xFF2E5E86),
    Color(0xFFA9612F),
    Color(0xFF9E3F6B),
    Color(0xFF6E4C9A),
    Color(0xFF2F78A6),
    Color(0xFF5C8240),
    Color(0xFFB7832B),
  ];

  /// Primeshows keeps its own tile colour on every device.
  static const Color primeshowsTile = Color(0xFFA23B5A);

  // ---- Logo ----------------------------------------------------------------
  static const List<Color> logoStroke = [
    Color(0xFFE7C3BE),
    Color(0xFF9C6680),
    Color(0xFF4A2560),
    Color(0xFF2B124C),
  ];
  static const List<double> logoStrokeStops = [0, 0.47, 0.53, 1];
  static const List<Color> logoStrokeOnDark = [
    Color(0xFFF6D9D3),
    Color(0xFFC58FA0),
    Color(0xFF7A4A78),
  ];
  static const List<double> logoStrokeOnDarkStops = [0, 0.5, 1];

  /// App icon background: Violet-ish to Midnight.
  static const Color iconGradientStart = Color(0xFF3A1A5E);
}

/// Font families. Outfit SemiBold for the logo, titles and numbers; Inter for
/// every other word. Bundled in assets/fonts (weights: Outfit 500–700,
/// Inter 400–600); see pubspec.yaml.
abstract final class LbFonts {
  static const String display = 'Outfit';
  static const String body = 'Inter';
}

/// The type scale (design sizes are CSS px = Flutter logical px).
abstract final class LbType {
  static const TextStyle _display = TextStyle(
    fontFamily: LbFonts.display,
    fontWeight: FontWeight.w600,
    color: LbColors.text,
    height: 1.2,
  );
  static const TextStyle _body = TextStyle(
    fontFamily: LbFonts.body,
    fontWeight: FontWeight.w400,
    color: LbColors.text,
    height: 1.4,
  );

  /// Page titles ("Notifications").
  static final TextStyle title = _display.copyWith(fontSize: 30);

  /// Section titles ("Pinned", "Site settings").
  static final TextStyle section = _display.copyWith(fontSize: 20);

  /// Sheet and dialog titles ("Add link").
  static final TextStyle sheetTitle = _display.copyWith(fontSize: 19);

  /// Empty and error state headings.
  static final TextStyle stateTitle = _display.copyWith(fontSize: 22);

  /// The LinkBank wordmark in an app bar.
  static final TextStyle wordmark = _display.copyWith(
    fontSize: 22,
    letterSpacing: -0.22,
    height: 1,
  );

  static final TextStyle body = _body.copyWith(fontSize: 15);
  static final TextStyle bodyMedium = _body.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w500,
  );
  static final TextStyle bodyStrong = _body.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  /// Text fields (16 px so iOS doesn't zoom).
  static final TextStyle input = _body.copyWith(fontSize: 16);

  /// Secondary lines and notes ("board.example.com · Today").
  static final TextStyle caption = _body.copyWith(
    fontSize: 13,
    color: LbColors.textMuted,
  );

  /// Field labels and small headings above a group.
  static final TextStyle label = _body.copyWith(
    fontSize: 13,
    color: LbColors.textSecondary,
  );

  /// Chips and segmented controls.
  static final TextStyle chip = _body.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );

  /// Buttons.
  static final TextStyle button = _body.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  /// Labels under icons in tool grids and the tab bar.
  static final TextStyle tiny = _body.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );
}

/// Spacing on a 4 px grid.
abstract final class LbSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  /// Side padding of phone pages.
  static const double page = 20;

  /// Side padding of TV pages (5 % overscan of 960 logical px).
  static const double tvPage = 48;

  /// Gap between rows of tiles or sections.
  static const double section = 26;
}

abstract final class LbRadius {
  /// Segmented control thumb.
  static const double xs = 7;

  /// Small buttons, segmented track, inline actions.
  static const double sm = 10;

  /// Buttons, fields, grouped rows inside sheets.
  static const double md = 12;

  /// Search field, shell menu tiles.
  static const double lg = 14;

  /// Cards, alerts, sheets.
  static const double xl = 16;

  /// Shell menu sheet and large panels.
  static const double xxl = 20;

  /// Pill (chips, floating button).
  static const double pill = 999;

  /// Corner of a square site icon of [size].
  static double tile(double size) => size * 0.28;
}

abstract final class LbSize {
  /// Minimum touch target.
  static const double touch = 44;
  static const double button = 44;
  static const double field = 50;
  static const double search = 46;
  static const double row = 64;
  static const double compactRow = 48;
  static const double fab = 54;
  static const double tabBar = 62;

  /// Site icons: in rows, in grids / headers.
  static const double tileSmall = 38;
  static const double tileMedium = 44;
  static const double tileLarge = 64;

  /// TV focus: ring width, gap to the page, scale.
  static const double tvFocusRing = 4;
  static const double tvFocusGap = 1.5;
  static const double tvFocusScale = 1.06;
  static const double tvRailWidthCollapsed = 92;
  static const double tvRailWidthExpanded = 240;
}

abstract final class LbMotion {
  /// TV focus moves – must feel instant.
  static const Duration focus = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 450);
  static const Curve ease = Curves.easeOutCubic;
}

abstract final class LbShadow {
  /// Floating "Add link" button.
  static const List<BoxShadow> fab = [
    BoxShadow(color: Color(0x592B124C), blurRadius: 28, offset: Offset(0, 12)),
  ];

  /// Site tiles on a light page.
  static const List<BoxShadow> tile = [
    BoxShadow(color: Color(0x1F2B124C), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// Alerts and sheets drawn over a website.
  static const List<BoxShadow> shell = [
    BoxShadow(color: Color(0x59190019), blurRadius: 36, offset: Offset(0, 16)),
  ];

  /// TV tile in focus.
  static const List<BoxShadow> tvFocus = [
    BoxShadow(color: Color(0x38190019), blurRadius: 60, offset: Offset(0, 24)),
  ];

  /// Segmented control thumb and switch knob.
  static const List<BoxShadow> thumb = [
    BoxShadow(color: Color(0x1F190019), blurRadius: 2, offset: Offset(0, 1)),
  ];
}
