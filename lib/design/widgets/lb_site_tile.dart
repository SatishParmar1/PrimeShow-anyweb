import 'package:flutter/material.dart';

import '../lb_tokens.dart';

/// A saved site's square icon: a colour picked from its domain with a white
/// letter (Primeshows gets its own colour and a play mark).
class LbSiteTile extends StatelessWidget {
  const LbSiteTile({
    super.key,
    required this.name,
    required this.domain,
    this.isPrimeshows = false,
    this.size = LbSize.tileSmall,
    this.elevated = false,
  });

  final String name;
  final String domain;
  final bool isPrimeshows;
  final double size;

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

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorFor(domain, isPrimeshows: isPrimeshows),
          borderRadius: BorderRadius.circular(LbRadius.tile(size)),
          border: Border.all(color: LbColors.card.withValues(alpha: 0.14)),
          boxShadow: elevated ? LbShadow.tile : null,
        ),
        child: glyph,
      ),
    );
  }
}
