import 'package:flutter/material.dart';

import '../lb_tokens.dart';

/// The LinkBank symbol: a looped link with a keyhole diamond at its centre.
/// Drawn from the design's 100 × 56 vector, so it stays sharp at any size.
class LbSymbol extends StatelessWidget {
  const LbSymbol({super.key, this.width = 58, this.onDark = false});

  final double width;

  /// Reverse colours for Midnight / Violet backgrounds.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(width, width * 56 / 100),
        painter: _SymbolPainter(onDark: onDark),
      ),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter({required this.onDark});

  final bool onDark;

  static final Path _loop = Path()
    ..moveTo(50, 28)
    ..cubicTo(42, 15, 33, 8, 22, 8)
    ..cubicTo(11, 8, 4, 17, 4, 28)
    ..cubicTo(4, 39, 11, 48, 22, 48)
    ..cubicTo(33, 48, 42, 41, 50, 28)
    ..cubicTo(58, 15, 67, 8, 78, 8)
    ..cubicTo(89, 8, 96, 17, 96, 28)
    ..cubicTo(96, 39, 89, 48, 78, 48)
    ..cubicTo(67, 48, 58, 41, 50, 28)
    ..close();

  static final Path _diamond = Path()
    ..moveTo(50, 18.5)
    ..lineTo(59.5, 28)
    ..lineTo(50, 37.5)
    ..lineTo(40.5, 28)
    ..close();

  static final Path _keyhole = Path()
    ..addOval(Rect.fromCircle(center: const Offset(50, 25.6), radius: 3.1))
    ..moveTo(48.5, 27.2)
    ..lineTo(51.5, 27.2)
    ..lineTo(52.5, 32.8)
    ..lineTo(47.5, 32.8)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 56);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..shader = LinearGradient(
        colors: onDark ? LbColors.logoStrokeOnDark : LbColors.logoStroke,
        stops: onDark
            ? LbColors.logoStrokeOnDarkStops
            : LbColors.logoStrokeStops,
      ).createShader(const Rect.fromLTWH(0, 0, 100, 56));
    canvas.drawPath(_loop, stroke);
    canvas.drawPath(
      _diamond,
      Paint()..color = onDark ? LbColors.plum : LbColors.violet,
    );
    canvas.drawPath(_keyhole, Paint()..color = LbColors.cream);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SymbolPainter old) => old.onDark != onDark;
}

/// LinkBank wordmark with the app logo in front.
class LbWordmark extends StatelessWidget {
  const LbWordmark({
    super.key,
    this.fontSize = 22,
    this.onDark = false,
    this.showSymbol = true,
  });

  final double fontSize;
  final bool onDark;
  final bool showSymbol;

  @override
  Widget build(BuildContext context) {
    final base = LbType.wordmark.copyWith(
      fontSize: fontSize,
      letterSpacing: -0.01 * fontSize,
      color: onDark ? LbColors.cream : LbColors.text,
    );
    final text = Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Link'),
          TextSpan(
            text: 'Bank',
            style: TextStyle(color: onDark ? LbColors.rose : LbColors.mauve),
          ),
        ],
      ),
      style: base,
      semanticsLabel: 'LinkBank',
    );
    if (!showSymbol) return text;
    final imageSize = fontSize * 1.55;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(imageSize * 0.16),
          child: Image.asset(
            'assets/icon/logo_mono.png',
            width: imageSize,
            height: imageSize,
            cacheWidth: (imageSize * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
            excludeFromSemantics: true,
          ),
        ),
        SizedBox(width: fontSize * 0.3),
        text,
      ],
    );
  }
}
