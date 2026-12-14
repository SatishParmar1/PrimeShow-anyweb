import 'package:flutter/material.dart';

import '../lb_tokens.dart';

/// A white card holding rows, with hairlines between them. [onDark] gives the
/// shell version (Cream at 7 % on Violet).
class LbGroup extends StatelessWidget {
  const LbGroup({
    super.key,
    required this.children,
    this.onDark = false,
    this.radius = LbRadius.xl,
    this.dividerIndent = 0,
  });

  final List<Widget> children;
  final bool onDark;
  final double radius;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final line = onDark ? LbColors.onDarkFill : LbColors.hairline;
    return Material(
      color: onDark ? LbColors.onDarkFill : LbColors.card,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: dividerIndent,
                color: line,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// "Pinned ··········· Edit" – an Outfit section title with an optional action.
class LbSectionHeader extends StatelessWidget {
  const LbSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.style,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: style ?? LbType.section),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              textStyle: LbType.bodyMedium,
              padding: const EdgeInsets.symmetric(horizontal: LbSpace.xs),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Header of a light sheet: Cancel · Title · primary action.
class LbSheetHeader extends StatelessWidget {
  const LbSheetHeader({
    super.key,
    required this.title,
    required this.onCancel,
    required this.actionLabel,
    required this.onAction,
    this.busy = false,
  });

  final String title;
  final VoidCallback? onCancel;
  final String actionLabel;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  textStyle: LbType.input,
                  padding: EdgeInsets.zero,
                ),
                child: const Text('Cancel', maxLines: 1, softWrap: false),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: LbType.sheetTitle,
              ),
            ),
          ),
          SizedBox(
            width: 88,
            child: Align(
              alignment: Alignment.centerRight,
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: LbColors.violet,
                        textStyle: LbType.input.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(actionLabel, maxLines: 1, softWrap: false),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Round icon on a tinted circle, for empty and error states.
class LbStateIcon extends StatelessWidget {
  const LbStateIcon({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: LbColors.card,
      ),
      child: Icon(icon, size: 44, color: LbColors.mauve),
    );
  }
}
