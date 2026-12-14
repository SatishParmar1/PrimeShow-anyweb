import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/site_icons.dart';
import '../utils/app_device.dart';
import 'site_card.dart';

/// Loading screen shown over a site until its first page is ready; fades
/// out when [visible] becomes false.
///
/// The site's logo sits inside a ring that fills with the page's real
/// [progress] (0–100), over a soft glow in the site's colour. A comet runs
/// round the ring while the connection opens, the logo breathes, and a
/// status line says how far it has got. Under reduced motion only the ring
/// and the words change.
///
/// Primeshows keeps its branded artwork on its own dark background.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({
    super.key,
    required this.visible,
    required this.site,
    this.progress = 0,
  });

  final bool visible;
  final SavedSite site;
  final int progress;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay>
    with SingleTickerProviderStateMixin {
  /// Background of the Primeshows splash image (the site's own colour).
  static const Color _primeshowsBackground = Color(0xFF00040A);

  /// After this long, say that the page is slow.
  static const Duration _slowAfter = Duration(seconds: 8);

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  Timer? _slowTimer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(_slowAfter, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(SplashOverlay old) {
    super.didUpdateWidget(old);
    _syncMotion();
  }

  void _syncMotion() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.visible && !still) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _spin.dispose();
    super.dispose();
  }

  String get _status {
    final p = widget.progress;
    if (_slow && p < 90) return 'Taking longer than usual…';
    if (p < 15) return 'Connecting…';
    if (p < 70) return 'Loading the page';
    return 'Almost there';
  }

  @override
  Widget build(BuildContext context) {
    final site = widget.site;
    final primeshows = site.isPrimeshows;
    final tv = AppDevice.isTv;
    final still = MediaQuery.disableAnimationsOf(context);
    final accent = primeshows
        ? LbColors.rose
        : LbSiteTile.colorFor(site.domain, isPrimeshows: false);
    final hasLogo = SiteIcons.instance.of(site) != null;
    final glow = hasLogo || primeshows ? LbColors.mauve : accent;
    final tile = tv ? 96.0 : LbSize.tileLarge;
    final ring = tile + (tv ? 56 : 40);
    final onDark = primeshows;
    final fraction = (widget.progress.clamp(0, 100)) / 100;
    final background = primeshows ? _primeshowsBackground : LbColors.page;
    final secure = site.uri.scheme == 'https';

    // The page shows behind the overlay, outside any Material: give text
    // its own style so it isn't drawn with the debug underline.
    return Material(
      type: MaterialType.transparency,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedOpacity(
          opacity: widget.visible ? 1 : 0,
          duration: LbMotion.slow,
          curve: Curves.easeOut,
          child: Container(
            // Opaque all over (a gradient replaces the colour): the glow is
            // mixed into the page colour, which fills the rest.
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.12),
                radius: 0.9,
                colors: [
                  Color.alphaBlend(
                    glow.withValues(alpha: onDark ? 0.22 : 0.16),
                    background,
                  ),
                  background,
                ],
              ),
            ),
            alignment: Alignment.center,
            child: Semantics(
              liveRegion: true,
              label: 'Opening ${site.name}, ${widget.progress} percent',
              child: ExcludeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (primeshows) ...[
                      Image.asset(
                        'assets/icon/splash.png',
                        width: tv ? 260 : 200,
                        height: tv ? 260 : 200,
                        errorBuilder: (_, _, _) => Text(
                          AppConfig.appName,
                          style: LbType.title.copyWith(color: LbColors.cream),
                        ),
                      ),
                      SizedBox(height: tv ? LbSpace.lg : LbSpace.sm),
                      SizedBox(
                        width: tv ? 320 : 200,
                        child: _LineProgress(
                          fraction: fraction,
                          spin: still ? null : _spin,
                          color: LbColors.rose,
                          track: LbColors.onDarkFill,
                        ),
                      ),
                    ] else ...[
                      SizedBox(
                        width: ring,
                        height: ring,
                        child: AnimatedBuilder(
                          animation: _spin,
                          builder: (context, child) {
                            final t = _spin.value;
                            // Breathing: 1.0 → 1.04 → 1.0 over each turn.
                            final breathe = still
                                ? 1.0
                                : 1 + 0.04 * math.sin(t * math.pi * 2).abs();
                            return CustomPaint(
                              painter: _RingPainter(
                                fraction: fraction,
                                spin: still ? null : t,
                                start: accent,
                                end: LbColors.violet,
                                track: LbColors.segmentTrack,
                                stroke: tv ? 5 : 4,
                              ),
                              child: Center(
                                child: Transform.scale(
                                  scale: breathe,
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: SiteAvatar(
                            site: site,
                            size: tile,
                            elevated: true,
                          ),
                        ),
                      ),
                      SizedBox(height: tv ? LbSpace.xl : LbSpace.lg),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: LbSpace.xxl,
                        ),
                        child: Text(
                          site.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tv ? LbType.title : LbType.stateTitle,
                        ),
                      ),
                      const SizedBox(height: LbSpace.xxs),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (secure) ...[
                            Icon(
                              Icons.lock_rounded,
                              size: tv ? 18 : 13,
                              color: LbColors.allowed,
                            ),
                            const SizedBox(width: LbSpace.xxs),
                          ],
                          Text(
                            site.domain,
                            style: (tv ? LbType.body : LbType.caption).copyWith(
                              color: LbColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: tv ? LbSpace.xl : LbSpace.lg),
                    AnimatedSwitcher(
                      duration: LbMotion.base,
                      child: Text(
                        widget.progress > 0 && widget.progress < 100
                            ? '$_status · ${widget.progress}%'
                            : _status,
                        key: ValueKey(_status),
                        style: (tv ? LbType.body : LbType.caption).copyWith(
                          color: onDark
                              ? LbColors.onDarkSecondary
                              : LbColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A ring round the logo: a faint track, the page's progress drawn as a
/// gradient arc, and (while it moves) a short comet running round ahead.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.spin,
    required this.start,
    required this.end,
    required this.track,
    required this.stroke,
  });

  final double fraction;
  final double? spin;
  final Color start;
  final Color end;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 1);
    const top = -math.pi / 2;

    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );

    if (fraction > 0) {
      final sweep = math.pi * 2 * fraction;
      canvas.drawArc(
        arcRect,
        top,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: math.pi * 2,
            colors: [start, end, start],
            transform: const GradientRotation(top),
          ).createShader(rect),
      );
    }

    final s = spin;
    if (s != null) {
      // A comet: a short arc fading from its head.
      final head = top + math.pi * 2 * s;
      const length = math.pi * 0.55;
      canvas.drawArc(
        arcRect,
        head - length,
        length,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: length,
            colors: [end.withValues(alpha: 0), end.withValues(alpha: 0.85)],
            transform: GradientRotation(head - length),
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.spin != spin || old.start != start;
}

/// Primeshows: a slim bar under the artwork that fills with the progress,
/// with a light sweeping along it while it moves.
class _LineProgress extends StatelessWidget {
  const _LineProgress({
    required this.fraction,
    required this.spin,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Animation<double>? spin;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(LbRadius.pill),
      child: SizedBox(
        height: 4,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: track),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fraction.clamp(0.04, 1),
              child: ColoredBox(color: color),
            ),
          ],
        ),
      ),
    );
    final s = spin;
    if (s == null) return bar;
    return AnimatedBuilder(
      animation: s,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(-1.5 + 3 * s.value, 0),
          end: Alignment(-0.5 + 3 * s.value, 0),
          colors: [
            Colors.transparent,
            LbColors.cream.withValues(alpha: 0.6),
            Colors.transparent,
          ],
        ).createShader(r),
        child: child,
      ),
      child: bar,
    );
  }
}
