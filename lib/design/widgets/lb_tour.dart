import 'package:flutter/material.dart';
import 'package:showcaseview/showcaseview.dart';

import '../lb_tokens.dart';

/// One highlighted step of a showcase tour, in LinkBank's shell style: the
/// screen dims to Midnight around [child] and a Violet card explains it.
///
/// The card's buttons take focus, so the tour works with a TV remote too.
class LbTourStep extends StatelessWidget {
  const LbTourStep({
    super.key,
    required this.showcaseKey,
    required this.scope,
    required this.title,
    required this.body,
    required this.step,
    required this.total,
    required this.child,
    this.radius = LbRadius.lg,
    this.padding = const EdgeInsets.all(LbSpace.xxs),
  });

  /// Identifies this step in [ShowcaseView.startShowCase].
  final GlobalKey showcaseKey;

  /// The [ShowcaseView] scope the screen registered.
  final String scope;
  final String title;
  final String body;

  /// 1-based position of this step, and the number of steps in the tour.
  final int step;
  final int total;
  final Widget child;

  /// Corner radius of the highlighted cut-out.
  final double radius;

  /// Room between [child] and the edge of the cut-out.
  final EdgeInsets padding;

  /// Whether the screen's tour is still registered. While a screen closes its
  /// tour goes first, and the step then shows [child] alone.
  bool get _registered {
    try {
      ShowcaseView.getNamed(scope);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_registered) return KeyedSubtree(key: showcaseKey, child: child);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    return Showcase.withWidget(
      key: showcaseKey,
      scope: scope,
      targetShapeBorder: shape,
      targetBorderRadius: BorderRadius.circular(radius),
      targetPadding: padding,
      overlayColor: LbColors.midnight,
      overlayOpacity: 0.72,
      // Tapping the highlighted item moves the tour on, like "Next".
      onTargetClick: () => ShowcaseView.getNamed(scope).next(),
      disposeOnTap: false,
      container: LbTourCard(
        title: title,
        body: body,
        step: step,
        total: total,
        onNext: () => ShowcaseView.getNamed(scope).next(),
        onSkip: () => ShowcaseView.getNamed(scope).dismiss(),
      ),
      child: child,
    );
  }
}

/// The card shown next to a highlighted step.
class LbTourCard extends StatefulWidget {
  const LbTourCard({
    super.key,
    required this.title,
    required this.body,
    required this.step,
    required this.total,
    required this.onNext,
    required this.onSkip,
  });

  final String title;
  final String body;
  final int step;
  final int total;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  State<LbTourCard> createState() => _LbTourCardState();
}

class _LbTourCardState extends State<LbTourCard> {
  final FocusNode _next = FocusNode(debugLabel: 'tour next');

  @override
  void initState() {
    super.initState();
    // Take focus from the page underneath, so OK on a remote (or Enter on a
    // keyboard) moves the tour on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _next.requestFocus();
    });
  }

  @override
  void dispose() {
    _next.dispose();
    super.dispose();
  }

  static final WidgetStateProperty<BorderSide?> _focusRing =
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(color: LbColors.rose, width: 2)
            : null,
      );

  @override
  Widget build(BuildContext context) {
    final last = widget.step >= widget.total;
    final width = MediaQuery.sizeOf(context).width;
    return FocusScope(
      // Arrow keys stay inside the card while it is open.
      autofocus: true,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (width - 2 * LbSpace.page).clamp(200, 340),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: LbColors.violet,
              borderRadius: BorderRadius.circular(LbRadius.xl),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                LbSpace.lg,
                LbSpace.md,
                LbSpace.sm,
                LbSpace.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.total > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: LbSpace.xxs),
                      child: Text(
                        '${widget.step} of ${widget.total}',
                        style: LbType.tiny.copyWith(
                          color: LbColors.onDarkMuted,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(right: LbSpace.sm),
                    child: Text(
                      widget.title,
                      style: LbType.sheetTitle.copyWith(color: LbColors.cream),
                    ),
                  ),
                  const SizedBox(height: LbSpace.xs),
                  Padding(
                    padding: const EdgeInsets.only(right: LbSpace.sm),
                    child: Text(
                      widget.body,
                      style: LbType.body.copyWith(
                        color: LbColors.onDarkSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: LbSpace.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!last)
                        TextButton(
                          onPressed: widget.onSkip,
                          style: TextButton.styleFrom(
                            foregroundColor: LbColors.onDarkSecondary,
                          ).copyWith(side: _focusRing),
                          child: const Text('Skip tour'),
                        ),
                      const SizedBox(width: LbSpace.xxs),
                      FilledButton(
                        focusNode: _next,
                        onPressed: widget.onNext,
                        // Focused (remote/keyboard): the button turns Plum
                        // with Cream text and a Rose ring, so the change is
                        // plain to see on the Violet card.
                        style:
                            FilledButton.styleFrom(
                              backgroundColor: LbColors.cream,
                              foregroundColor: LbColors.violet,
                            ).copyWith(
                              side: _focusRing,
                              backgroundColor: WidgetStateProperty.resolveWith(
                                (s) => s.contains(WidgetState.focused)
                                    ? LbColors.plum
                                    : LbColors.cream,
                              ),
                              foregroundColor: WidgetStateProperty.resolveWith(
                                (s) => s.contains(WidgetState.focused)
                                    ? LbColors.cream
                                    : LbColors.violet,
                              ),
                            ),
                        child: Text(last ? 'Got it' : 'Next'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
