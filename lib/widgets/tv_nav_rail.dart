import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import 'site_card.dart';

/// One entry of the TV side menu.
class TvRailEntry {
  const TvRailEntry(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Android TV side menu: a blush panel beside the website. Collapsed to icons
/// while you browse; expands with labels when the remote moves focus into it.
///
/// Up / Down move between items, OK opens one, Right goes back to the page.
class TvNavRail extends StatefulWidget {
  const TvNavRail({
    super.key,
    required this.site,
    required this.entries,
    required this.focusNodes,
    required this.selectedIndex,
    required this.onSelect,
    required this.onExit,
  });

  /// The open site, shown at the top of the menu.
  final SavedSite site;

  final List<TvRailEntry> entries;

  /// One focus node per entry (owned by the parent so it can focus the rail).
  final List<FocusNode> focusNodes;

  /// Entry for the current page, or -1.
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  /// Called when the user presses Right to leave the menu.
  final VoidCallback onExit;

  @override
  State<TvNavRail> createState() => _TvNavRailState();
}

class _TvNavRailState extends State<TvNavRail> {
  bool _expanded = false;

  int get _focusedIndex => widget.focusNodes.indexWhere((n) => n.hasFocus);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final count = widget.focusNodes.length;

    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (isDown) {
        final current = _focusedIndex < 0 ? 0 : _focusedIndex;
        final next = key == LogicalKeyboardKey.arrowDown
            ? (current + 1).clamp(0, count - 1)
            : (current - 1).clamp(0, count - 1);
        widget.focusNodes[next].requestFocus();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      if (isDown) widget.onExit();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      return KeyEventResult.handled; // already at the left edge
    }
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (event is KeyDownEvent && _focusedIndex >= 0) {
        widget.onSelect(_focusedIndex);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      onFocusChange: (hasFocus) => setState(() => _expanded = hasFocus),
      child: AnimatedContainer(
        duration: LbMotion.base,
        curve: LbMotion.ease,
        width: _expanded
            ? LbSize.tvRailWidthExpanded
            : LbSize.tvRailWidthCollapsed,
        decoration: BoxDecoration(
          color: LbColors.page,
          border: const Border(right: BorderSide(color: LbColors.rule)),
          boxShadow: _expanded ? LbShadow.shell : null,
        ),
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: LbSpace.xl),
              _RailLogo(site: widget.site, expanded: _expanded),
              const SizedBox(height: LbSpace.lg),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  itemCount: widget.entries.length,
                  itemBuilder: (context, i) => _RailItem(
                    entry: widget.entries[i],
                    focusNode: widget.focusNodes[i],
                    selected: i == widget.selectedIndex,
                    expanded: _expanded,
                    onTap: () => widget.onSelect(i),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailLogo extends StatelessWidget {
  const _RailLogo({required this.site, required this.expanded});
  final SavedSite site;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final secure = site.uri.scheme == 'https';
    return SizedBox(
      height: LbSize.tileMedium + LbSpace.xs,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: 0,
          maxWidth: LbSize.tvRailWidthExpanded,
          child: Padding(
            padding: const EdgeInsets.only(left: LbSpace.xl),
            child: Row(
              children: [
                SiteAvatar(site: site, size: LbSize.tileMedium),
                const SizedBox(width: LbSpace.sm),
                Expanded(
                  child: AnimatedOpacity(
                    opacity: expanded ? 1 : 0,
                    duration: LbMotion.focus,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          site.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LbType.bodyStrong,
                        ),
                        if (secure)
                          Row(
                            children: [
                              const Icon(
                                Icons.lock_rounded,
                                size: 11,
                                color: LbColors.allowed,
                              ),
                              const SizedBox(width: LbSpace.xxs),
                              Text(
                                'Secure',
                                style: LbType.caption.copyWith(
                                  color: LbColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: LbSpace.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.entry,
    required this.focusNode,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final TvRailEntry entry;
  final FocusNode focusNode;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    // Focused: Violet with Cream (the remote's cursor). Selected (current
    // page, not focused): white card with Violet. Otherwise plain text.
    final Color fg = _focused
        ? LbColors.cream
        : widget.selected
        ? LbColors.violet
        : LbColors.text;
    final Color bg = _focused
        ? LbColors.violet
        : widget.selected
        ? LbColors.card
        : Colors.transparent;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    // The label fades out when the rail is collapsed; screen readers still
    // get it here.
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.entry.label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LbSpace.xxs),
        child: AnimatedScale(
          scale: _focused && !reduceMotion ? 1.03 : 1,
          duration: LbMotion.focus,
          curve: LbMotion.ease,
          child: InkWell(
            focusNode: widget.focusNode,
            onTap: widget.onTap,
            onFocusChange: (f) => setState(() => _focused = f),
            borderRadius: BorderRadius.circular(LbRadius.xl),
            focusColor: Colors.transparent,
            child: AnimatedContainer(
              duration: LbMotion.focus,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(LbRadius.xl),
                color: bg,
              ),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 0,
                  maxWidth: LbSize.tvRailWidthExpanded - 28,
                  child: Row(
                    children: [
                      const SizedBox(width: 18),
                      Icon(widget.entry.icon, color: fg, size: 26),
                      const SizedBox(width: 18),
                      Expanded(
                        child: AnimatedOpacity(
                          opacity: widget.expanded ? 1 : 0,
                          duration: LbMotion.focus,
                          child: Text(
                            widget.entry.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LbType.bodyMedium.copyWith(
                              color: fg,
                              fontSize: 16,
                              fontWeight: widget.selected || _focused
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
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
      ),
    );
  }
}
