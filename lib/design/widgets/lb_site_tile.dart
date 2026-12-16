import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../lb_tokens.dart';

/// A saved site's square icon: the website's own logo on a white tile when
/// the app has it, otherwise a colour picked from its domain with a white
/// letter (Primeshows gets its own colour and a play mark).
class LbSiteTile extends StatelessWidget {
  const LbSiteTile({
    super.key,
    required this.name,
    required this.domain,
    this.isPrimeshows = false,
    this.size = LbSize.tileSmall,
    this.elevated = false,
    this.logo,
  });

  final String name;
  final String domain;
  final bool isPrimeshows;
  final double size;

  /// The website's own icon (PNG bytes), if the app has read it.
  final Uint8List? logo;

  /// Soft shadow for tiles that sit in a grid on the page.
  final bool elevated;

  static Color colorFor(String domain, {bool isPrimeshows = false}) {
    if (isPrimeshows) return LbColors.primeshowsTile;
    final tiles = LbColors.siteTiles;
    // A stable hash: String.hashCode may differ between runs.
    var h = 0;
    for (final c in domain.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return tiles[h % tiles.length];
  }

  String get _letter {
    final n = name.trim();
    if (n.isNotEmpty) return n.characters.first.toUpperCase();
    return domain.isNotEmpty ? domain.characters.first.toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    final logo = this.logo;
    if (logo != null) {
      final radius = LbRadius.tile(size);
      final inset = size * 0.14;
      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(inset),
          decoration: BoxDecoration(
            color: LbColors.card,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: LbColors.tileOutline),
            boxShadow: elevated ? LbShadow.tile : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              (radius - inset).clamp(2, radius),
            ),
            child: Image.memory(
              logo,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              // A logo that fails to draw falls back to the letter.
              errorBuilder: (_, _, _) => _letterTile(inner: true),
            ),
          ),
        ),
      );
    }
    return _letterTile();
  }

  Widget _letterTile({bool inner = false}) {
    final glyph = isPrimeshows
        ? Icon(Icons.play_arrow_rounded, color: LbColors.card, size: size * 0.6)
        : Text(
            _letter,
            style: LbType.section.copyWith(
              color: LbColors.card,
              fontSize: size * 0.44,
              height: 1,
            ),
          );

    final tile = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorFor(domain, isPrimeshows: isPrimeshows),
        borderRadius: BorderRadius.circular(LbRadius.tile(size)),
        border: Border.all(color: LbColors.card.withValues(alpha: 0.14)),
        boxShadow: elevated && !inner ? LbShadow.tile : null,
      ),
      child: glyph,
    );
    return inner ? tile : ExcludeSemantics(child: tile);
  }
}
