import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';
import '../models/site_nav.dart';
import '../utils/app_device.dart';
import '../utils/nav_icons.dart';

/// Arrow Up/Down move between rows (TV remotes).
const Map<ShortcutActivator, Intent> _dpadShortcuts = {
  SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
};

/// Icons for a tab slot (outlined, filled).
(IconData, IconData) tabSlotIcons(TabSlot slot) => switch (slot.kind) {
  TabSlotKind.home => (Icons.home_outlined, Icons.home_rounded),
  TabSlotKind.back => (Icons.arrow_back_rounded, Icons.arrow_back_rounded),
  TabSlotKind.forward => (
    Icons.arrow_forward_rounded,
    Icons.arrow_forward_rounded,
  ),
  TabSlotKind.reload => (Icons.refresh_rounded, Icons.refresh_rounded),
  TabSlotKind.page => NavIcons.forLink(slot.link!),
};

/// Lets the user choose, order and remove a website's tabs. Returns the new
/// [SiteNav], or null when cancelled.
///
/// [currentPage] is offered as "This page" when it isn't a tab yet.
///
/// A blush sheet from the bottom on phones and tablets, a centred dialog on
/// TV (the same frame as the link editor).
Future<SiteNav?> showTabEditor(
  BuildContext context, {
  required SiteNav nav,
  NavLink? currentPage,
}) {
  final editor = _TabEditor(nav: nav, currentPage: currentPage);
  if (AppDevice.isTv) {
    return showDialog<SiteNav>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(LbSpace.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LbSpace.lg,
              LbSpace.xs,
              LbSpace.lg,
              LbSpace.lg,
            ),
            child: editor,
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<SiteNav>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(
        LbSpace.page,
        0,
        LbSpace.page,
        LbSpace.xl,
      ),
      child: editor,
    ),
  );
}

class _TabEditor extends StatefulWidget {
  const _TabEditor({required this.nav, this.currentPage});

  final SiteNav nav;
  final NavLink? currentPage;

  @override
  State<_TabEditor> createState() => _TabEditorState();
}

class _TabEditorState extends State<_TabEditor> {
  late List<TabSlot> _tabs = [...widget.nav.tabs];
  late bool _automatic = widget.nav.isAutomatic;
  late bool _hideSiteBar = widget.nav.hideSiteBar;

  bool get _isTv => AppDevice.isTv;
  bool get _full => _tabs.length >= SiteNav.maxTabs;

  /// Pages and buttons that can still be added, "This page" first.
  List<(TabSlot, String?)> get _available {
    final out = <(TabSlot, String?)>[];
    final page = widget.currentPage;
    final foundPaths = {for (final l in widget.nav.found) l.bare};
    if (page != null && !foundPaths.contains(page.bare)) {
      out.add((TabSlot.page(page), 'This page'));
    }
    for (final l in widget.nav.found) {
      out.add((TabSlot.page(l), l.path));
    }
    for (final b in TabSlot.builtIn) {
      out.add((b, null));
    }
    return [
      for (final a in out)
        if (!_tabs.contains(a.$1)) a,
    ];
  }

  void _edit(void Function() change) => setState(() {
    change();
    _automatic = false;
  });

  void _move(int from, int to) =>
      _edit(() => _tabs.insert(to, _tabs.removeAt(from)));

  void _remove(int i) => _edit(() => _tabs.removeAt(i));

  void _add(TabSlot slot) => _edit(() => _tabs.add(slot));

  void _useAutomatic() => setState(() {
    _automatic = true;
    _tabs = [...widget.nav.copyWith(automatic: true).tabs];
  });

  void _save() {
    Navigator.pop(
      context,
      widget.nav.copyWith(
        hideSiteBar: _hideSiteBar,
        chosen: _tabs,
        automatic: _automatic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = _available;
    // Phone tabs run left to right; the TV menu runs top to bottom.
    final earlier = _isTv ? 'up' : 'left';
    final later = _isTv ? 'down' : 'right';
    return Shortcuts(
      shortcuts: _dpadShortcuts,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LbSheetHeader(
              title: 'Edit tabs',
              onCancel: () => Navigator.pop(context),
              actionLabel: 'Save',
              onAction: _tabs.isEmpty ? null : _save,
            ),
            const SizedBox(height: LbSpace.xs),
            Text(
              _automatic
                  ? 'Chosen from this site\'s own menu. Up to '
                        '${SiteNav.maxTabs} tabs; More is always last.'
                  : 'Up to ${SiteNav.maxTabs} tabs; More is always last.',
              style: LbType.caption,
            ),
            const SizedBox(height: LbSpace.md),
            _Label(
              _isTv
                  ? 'In the side menu (${_tabs.length} of ${SiteNav.maxTabs})'
                  : 'In the tab bar (${_tabs.length} of ${SiteNav.maxTabs})',
            ),
            const SizedBox(height: LbSpace.xs),
            if (_tabs.isEmpty)
              Text('Add at least one tab.', style: LbType.caption)
            else
              LbGroup(
                radius: LbRadius.lg,
                dividerIndent: LbSpace.md + 20 + LbSpace.sm,
                children: [
                  for (final (i, slot) in _tabs.indexed)
                    _Row(
                      slot: slot,
                      actions: [
                        _RowButton(
                          icon: _isTv
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_back_rounded,
                          tooltip: 'Move ${slot.label} $earlier',
                          onPressed: i == 0 ? null : () => _move(i, i - 1),
                        ),
                        _RowButton(
                          icon: _isTv
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_forward_rounded,
                          tooltip: 'Move ${slot.label} $later',
                          onPressed: i == _tabs.length - 1
                              ? null
                              : () => _move(i, i + 1),
                        ),
                        _RowButton(
                          icon: Icons.remove_circle_outline_rounded,
                          tooltip: 'Remove ${slot.label}',
                          color: LbColors.danger,
                          // TV remotes start here: always enabled.
                          autofocus: i == 0,
                          onPressed: () => _remove(i),
                        ),
                      ],
                    ),
                ],
              ),
            if (available.isNotEmpty) ...[
              const SizedBox(height: LbSpace.lg),
              _Label(_full ? 'Add a tab (remove one first)' : 'Add a tab'),
              const SizedBox(height: LbSpace.xs),
              LbGroup(
                radius: LbRadius.lg,
                dividerIndent: LbSpace.md + 20 + LbSpace.sm,
                children: [
                  for (final (slot, detail) in available)
                    _Row(
                      slot: slot,
                      detail: detail,
                      actions: [
                        _RowButton(
                          icon: Icons.add_circle_outline_rounded,
                          tooltip: 'Add ${slot.label}',
                          color: LbColors.violet,
                          onPressed: _full ? null : () => _add(slot),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if (widget.nav.siteBarFound) ...[
              const SizedBox(height: LbSpace.lg),
              LbGroup(
                radius: LbRadius.lg,
                children: [
                  SwitchListTile(
                    value: _hideSiteBar,
                    onChanged: (v) => setState(() => _hideSiteBar = v),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: LbSpace.md,
                    ),
                    title: Text(
                      "Hide the site's own tab bar",
                      style: LbType.bodyMedium,
                    ),
                    subtitle: Text(
                      'These tabs take its place.',
                      style: LbType.caption,
                    ),
                  ),
                ],
              ),
            ],
            if (!_automatic) ...[
              const SizedBox(height: LbSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _useAutomatic,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: const Text('Use automatic tabs'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small heading above a group ("In the tab bar").
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(header: true, child: Text(text, style: LbType.label));
  }
}

/// A tab: its icon, name and, for a page, its address; buttons on the right.
class _Row extends StatelessWidget {
  const _Row({required this.slot, required this.actions, this.detail});

  final TabSlot slot;
  final String? detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final (icon, _) = tabSlotIcons(slot);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: LbSize.compactRow + 8),
      child: Padding(
        padding: const EdgeInsets.only(left: LbSpace.md, right: LbSpace.xxs),
        child: Row(
          children: [
            Icon(icon, size: 20, color: LbColors.textSecondary),
            const SizedBox(width: LbSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    slot.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LbType.bodyMedium,
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LbType.caption,
                    ),
                ],
              ),
            ),
            FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [...actions],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.autofocus = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 22),
      tooltip: tooltip,
      autofocus: autofocus,
      color: color ?? LbColors.textSecondary,
      disabledColor: LbColors.outline,
      // Remote and keyboard focus: a Violet ring on a tinted circle.
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(CircleBorder()),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? BorderSide(
                  color: LbColors.violet,
                  width: AppDevice.isTv ? LbSize.tvFocusRing - 1 : 2,
                )
              : null,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused) ? LbColors.segmentTrack : null,
        ),
      ),
      constraints: const BoxConstraints.tightFor(
        width: LbSize.compactRow,
        height: LbSize.compactRow,
      ),
      onPressed: onPressed,
    );
  }
}
