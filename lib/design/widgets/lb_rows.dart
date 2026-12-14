import 'package:flutter/material.dart';

import '../../utils/app_device.dart';
import '../lb_tokens.dart';

/// What a row shows at its end.
enum LbRowTrailing { chevron, external, none }

/// A focus ring drawn inside a row (rows sit in a clipped [LbGroup]).
/// Only for a remote or keyboard: a touch leaves no ring behind.
Decoration? _focusRing(bool focused, {bool onDark = false}) =>
    focused &&
        (AppDevice.isTv ||
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional)
    ? BoxDecoration(
        border: Border.all(
          color: onDark ? LbColors.rose : LbColors.violet,
          width: AppDevice.isTv ? 3 : 2,
        ),
        borderRadius: BorderRadius.circular(LbRadius.md),
      )
    : null;

/// A row in an [LbGroup]: optional icon, a title (and a line under it), a
/// value on the right and a chevron. Tap runs [onTap].
class LbRow extends StatefulWidget {
  const LbRow({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.subtitle,
    this.value,
    this.valueColor,
    this.onTap,
    this.trailing = LbRowTrailing.chevron,
    this.danger = false,
    this.centered = false,
    this.onDark = false,
    this.autofocus = false,
    this.leading,
  });

  final String title;
  final IconData? icon;
  final Color? iconColor;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final VoidCallback? onTap;
  final LbRowTrailing trailing;

  /// Red text, for deleting.
  final bool danger;

  /// Title centred, no icon or chevron (a button row).
  final bool centered;
  final bool onDark;
  final bool autofocus;

  /// Replaces [icon] (a site tile, a status mark).
  final Widget? leading;

  @override
  State<LbRow> createState() => _LbRowState();
}

class _LbRowState extends State<LbRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final tv = AppDevice.isTv;
    final titleColor = w.danger
        ? (w.onDark ? LbColors.rose : LbColors.danger)
        : (w.onDark ? LbColors.cream : LbColors.text);
    final muted = w.onDark ? LbColors.onDarkMuted : LbColors.textMuted;
    final bodyStyle = tv
        ? LbType.bodyMedium.copyWith(fontSize: 22)
        : LbType.body;
    final captionStyle = tv
        ? LbType.caption.copyWith(fontSize: 18)
        : LbType.caption;
    final leading =
        w.leading ??
        (w.icon == null || w.centered
            ? null
            : Icon(
                w.icon,
                size: tv ? 26 : 20,
                color:
                    w.iconColor ??
                    (w.danger
                        ? titleColor
                        : (w.onDark
                              ? LbColors.onDarkSecondary
                              : LbColors.textSecondary)),
              ));
    final trailingIcon = w.centered || w.onTap == null
        ? null
        : switch (w.trailing) {
            LbRowTrailing.chevron => Icons.chevron_right_rounded,
            LbRowTrailing.external => Icons.north_east_rounded,
            LbRowTrailing.none => null,
          };

    final row = Container(
      constraints: BoxConstraints(minHeight: tv ? 72 : LbSize.compactRow),
      foregroundDecoration: _focusRing(_focused, onDark: w.onDark),
      padding: EdgeInsets.symmetric(
        horizontal: tv ? LbSpace.lg : LbSpace.md,
        vertical: LbSpace.xs,
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            leading,
            SizedBox(width: tv ? LbSpace.md : LbSpace.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: w.centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  w.title,
                  textAlign: w.centered ? TextAlign.center : TextAlign.start,
                  style:
                      (w.centered || w.danger
                              ? bodyStyle.copyWith(fontWeight: FontWeight.w600)
                              : bodyStyle)
                          .copyWith(color: titleColor),
                ),
                if (w.subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(w.subtitle!, style: captionStyle.copyWith(color: muted)),
                ],
              ],
            ),
          ),
          if (w.value != null) ...[
            const SizedBox(width: LbSpace.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                w.value!,
                textAlign: TextAlign.end,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: captionStyle.copyWith(
                  fontSize: tv ? 20 : 14,
                  color: w.valueColor ?? muted,
                ),
              ),
            ),
          ],
          if (trailingIcon != null) ...[
            const SizedBox(width: LbSpace.xxs),
            Icon(
              trailingIcon,
              size: trailingIcon == Icons.north_east_rounded ? 16 : 20,
              color: w.onDark ? LbColors.onDarkFaint : LbColors.chevron,
            ),
          ],
        ],
      ),
    );

    if (w.onTap == null) {
      return Semantics(
        container: true,
        label: [w.title, ?w.subtitle, ?w.value].join(', '),
        excludeSemantics: true,
        child: row,
      );
    }
    return Semantics(
      button: true,
      label: [w.title, ?w.subtitle, ?w.value].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: w.onTap,
        autofocus: w.autofocus,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        splashColor: w.onDark ? LbColors.onDarkFill : LbColors.segmentTrack,
        highlightColor: w.onDark ? LbColors.onDarkFill : LbColors.hairline,
        child: row,
      ),
    );
  }
}

/// A row with a switch. The whole row toggles it; only the row takes focus.
class LbSwitchRow extends StatefulWidget {
  const LbSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.subtitle,
    this.onDark = false,
    this.autofocus = false,
  });

  final String title;
  final bool value;

  /// Null shows the row disabled.
  final ValueChanged<bool>? onChanged;
  final IconData? icon;
  final String? subtitle;
  final bool onDark;
  final bool autofocus;

  @override
  State<LbSwitchRow> createState() => _LbSwitchRowState();
}

class _LbSwitchRowState extends State<LbSwitchRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final tv = AppDevice.isTv;
    final enabled = w.onChanged != null;
    final fg = w.onDark ? LbColors.cream : LbColors.text;
    final muted = w.onDark ? LbColors.onDarkMuted : LbColors.textMuted;
    return Semantics(
      toggled: w.value,
      enabled: enabled,
      label: [w.title, ?w.subtitle].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? () => w.onChanged!(!w.value) : null,
        autofocus: w.autofocus,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        splashColor: w.onDark ? LbColors.onDarkFill : LbColors.segmentTrack,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            constraints: BoxConstraints(minHeight: tv ? 72 : LbSize.compactRow),
            foregroundDecoration: _focusRing(_focused, onDark: w.onDark),
            padding: EdgeInsets.fromLTRB(
              tv ? LbSpace.lg : LbSpace.md,
              LbSpace.xxs,
              tv ? LbSpace.md : LbSpace.xs,
              LbSpace.xxs,
            ),
            child: Row(
              children: [
                if (w.icon != null) ...[
                  Icon(
                    w.icon,
                    size: tv ? 26 : 20,
                    color: w.onDark
                        ? LbColors.onDarkSecondary
                        : LbColors.textSecondary,
                  ),
                  SizedBox(width: tv ? LbSpace.md : LbSpace.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        w.title,
                        style:
                            (tv
                                    ? LbType.bodyMedium.copyWith(fontSize: 22)
                                    : LbType.body)
                                .copyWith(color: fg),
                      ),
                      if (w.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          w.subtitle!,
                          style:
                              (tv
                                      ? LbType.caption.copyWith(fontSize: 18)
                                      : LbType.caption)
                                  .copyWith(color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                ExcludeFocus(
                  child: Switch(
                    value: w.value,
                    onChanged: w.onChanged,
                    trackColor: w.onDark
                        ? WidgetStateProperty.resolveWith(
                            (s) => s.contains(WidgetState.selected)
                                ? LbColors.mauve
                                : LbColors.onDarkFillStrong,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small label above a group ("While browsing").
class LbGroupLabel extends StatelessWidget {
  const LbGroupLabel(this.text, {super.key, this.onDark = false});

  final String text;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        LbSpace.xxs,
        tv ? LbSpace.xl : LbSpace.lg,
        LbSpace.xxs,
        LbSpace.xs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: (tv ? LbType.label.copyWith(fontSize: 20) : LbType.label)
              .copyWith(
                color: onDark ? LbColors.onDarkMuted : LbColors.textSecondary,
              ),
        ),
      ),
    );
  }
}

/// A settings page: a back link with the previous page's name, a large
/// title, then [children]. Centred at a reading width on tablets and TV.
class LbSettingsPage extends StatelessWidget {
  const LbSettingsPage({
    super.key,
    required this.title,
    required this.backLabel,
    required this.children,
    this.subtitle,
    this.titleLeading,
    this.actions = const [],
  });

  final String title;
  final String backLabel;
  final String? subtitle;
  final Widget? titleLeading;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    final pad = tv ? LbSpace.tvPage : LbSpace.page;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: tv ? 72 : 52,
        automaticallyImplyLeading: false,
        titleSpacing: pad - LbSpace.xs,
        title: TextButton.icon(
          onPressed: () => Navigator.maybePop(context),
          icon: Icon(Icons.chevron_left_rounded, size: tv ? 30 : 22),
          label: Text(
            backLabel,
            style: tv ? LbType.body.copyWith(fontSize: 22) : LbType.body,
          ),
          style: TextButton.styleFrom(
            foregroundColor: LbColors.textSecondary,
            padding: const EdgeInsets.symmetric(horizontal: LbSpace.xs),
          ),
        ),
        actions: [
          ...actions,
          SizedBox(width: pad - LbSpace.xs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: tv ? 900 : 640),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                pad,
                0,
                pad,
                LbSpace.xxl + LbSpace.lg,
              ),
              children: [
                Row(
                  children: [
                    if (titleLeading != null) ...[
                      titleLeading!,
                      const SizedBox(width: LbSpace.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: tv
                                  ? LbType.title.copyWith(fontSize: 44)
                                  : LbType.title,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style:
                                  (tv
                                          ? LbType.caption.copyWith(
                                              fontSize: 18,
                                            )
                                          : LbType.caption)
                                      .copyWith(color: LbColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
