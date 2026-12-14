import 'package:flutter/material.dart';

import '../lb_tokens.dart';

/// The TV remote's cursor: a blush gap, a Violet ring and a slight scale-up
/// around the focused element. On phones it only draws the ring (keyboard
/// focus), never the scale.
class LbFocusFrame extends StatelessWidget {
  const LbFocusFrame({
    super.key,
    required this.focused,
    required this.child,
    this.radius = LbRadius.xl,
    this.scale = true,
  });

  final bool focused;
  final Widget child;
  final double radius;

  /// Scale to [LbSize.tvFocusScale] while focused (TV tiles).
  final bool scale;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final gap = LbSize.tvFocusGap;
    final ring = LbSize.tvFocusRing;
    return AnimatedScale(
      scale: focused && scale && !reduceMotion ? LbSize.tvFocusScale : 1,
      duration: LbMotion.focus,
      curve: LbMotion.ease,
      child: AnimatedContainer(
        duration: LbMotion.focus,
        curve: LbMotion.ease,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius + gap + ring),
          // Painted in order, so the widest (shadow, ring) goes first and the
          // blush gap last, on top of the ring.
          boxShadow: focused
              ? [
                  ...LbShadow.tvFocus,
                  BoxShadow(color: LbColors.violet, spreadRadius: gap + ring),
                  BoxShadow(color: LbColors.page, spreadRadius: gap),
                ]
              : null,
        ),
        child: child,
      ),
    );
  }
}
