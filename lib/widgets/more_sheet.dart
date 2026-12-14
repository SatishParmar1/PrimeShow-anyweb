import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../design/design.dart';
import '../models/saved_site.dart';
import 'site_card.dart';

enum MoreActionType {
  openPath,
  sites,
  share,
  copyLink,
  openInBrowser,
  reload,
  clearCache,
}

class MoreAction {
  const MoreAction(this.type, [this.path]);
  final MoreActionType type;
  final String? path;
}

/// Shows the shell menu (a Violet sheet drawn over the website) and returns
/// the chosen action (or null).
///
/// [links] are the site's own pages (shown under "Browse"); pass an empty
/// list for websites without a menu.
Future<MoreAction?> showMoreSheet(
  BuildContext context, {
  required String currentPath,
  required SavedSite site,
  List<MenuLink> links = const [],
}) {
  return showModalBottomSheet<MoreAction>(
    context: context,
    backgroundColor: LbColors.violet,
    isScrollControlled: true,
    // Drawn by the sheet itself in Cream (the theme's handle is for light
    // sheets).
    showDragHandle: false,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(LbRadius.xxl)),
    ),
    builder: (context) =>
        _MoreSheet(currentPath: currentPath, links: links, site: site),
  );
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.currentPath,
    required this.links,
    required this.site,
  });

  final String currentPath;
  final List<MenuLink> links;
  final SavedSite site;

  @override
  Widget build(BuildContext context) {
    void pick(MoreActionType type, [String? path]) =>
        Navigator.pop(context, MoreAction(type, path));

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          LbSpace.md,
          0,
          LbSpace.md,
          LbSpace.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(
                  top: LbSpace.xs,
                  bottom: LbSpace.md,
                ),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: LbColors.onDarkHandle,
                  borderRadius: BorderRadius.circular(LbRadius.pill),
                ),
              ),
            ),
            _SiteHeader(site: site),
            const SizedBox(height: LbSpace.md),
            _ToolGrid(
              children: [
                _ToolTile(
                  Icons.grid_view_rounded,
                  'Lobby',
                  () => pick(MoreActionType.sites),
                  autofocus: links.isEmpty,
                ),
                _ToolTile(
                  Icons.refresh_rounded,
                  'Reload',
                  () => pick(MoreActionType.reload),
                ),
                _ToolTile(
                  Icons.ios_share_rounded,
                  'Share',
                  () => pick(MoreActionType.share),
                ),
                _ToolTile(
                  Icons.link_rounded,
                  'Copy link',
                  () => pick(MoreActionType.copyLink),
                ),
              ],
            ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: LbSpace.lg),
              const _SectionLabel('Browse'),
              const SizedBox(height: LbSpace.sm - 2),
              _ToolGrid(
                children: [
                  for (final (i, link) in links.indexed)
                    _ToolTile(
                      link.icon,
                      link.label,
                      () => pick(MoreActionType.openPath, link.path),
                      // TV remote starts on the first item.
                      autofocus: i == 0,
                      selected: link.matches(currentPath),
                    ),
                ],
              ),
            ],
            const SizedBox(height: LbSpace.md),
            LbGroup(
              onDark: true,
              radius: LbRadius.lg,
              children: [
                _ActionRow(
                  Icons.open_in_new_rounded,
                  'Open in browser',
                  () => pick(MoreActionType.openInBrowser),
                  trailing: Icons.north_east_rounded,
                ),
                _ActionRow(
                  Icons.cleaning_services_outlined,
                  'Clear cache',
                  () => pick(MoreActionType.clearCache),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The open site: icon, name and address with a lock when it's https.
class _SiteHeader extends StatelessWidget {
  const _SiteHeader({required this.site});

  final SavedSite site;

  @override
  Widget build(BuildContext context) {
    final secure = site.uri.scheme == 'https';
    return Row(
      children: [
        SiteAvatar(site: site, size: LbSize.tileMedium),
        const SizedBox(width: LbSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                site.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LbType.bodyStrong.copyWith(
                  fontSize: 17,
                  color: LbColors.cream,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  if (secure) ...[
                    const Icon(
                      Icons.lock_rounded,
                      size: 12,
                      color: LbColors.allowedOnDark,
                    ),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      site.domain,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LbType.caption.copyWith(
                        color: LbColors.onDarkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: LbType.caption.copyWith(color: LbColors.onDarkMuted),
      ),
    );
  }
}

/// Four tiles to a row.
class _ToolGrid extends StatelessWidget {
  const _ToolGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: LbSpace.xs,
      crossAxisSpacing: LbSpace.xs,
      childAspectRatio: 1.1,
      children: children,
    );
  }
}

/// Icon over a short label on a Cream-7 % tile; Plum when it's the current
/// page, Rose ring when focused by keyboard or remote.
class _ToolTile extends StatefulWidget {
  const _ToolTile(
    this.icon,
    this.label,
    this.onTap, {
    this.autofocus = false,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;
  final bool selected;

  @override
  State<_ToolTile> createState() => _ToolTileState();
}

class _ToolTileState extends State<_ToolTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LbRadius.lg),
      side: _focused
          ? const BorderSide(color: LbColors.rose, width: 2)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: true,
      child: Material(
        color: widget.selected ? LbColors.plum : LbColors.onDarkFill,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          autofocus: widget.autofocus,
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          splashColor: LbColors.onDarkFill,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, color: LbColors.cream, size: 20),
                const SizedBox(height: 6),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LbType.tiny.copyWith(color: LbColors.cream),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow(
    this.icon,
    this.label,
    this.onTap, {
    this.trailing = Icons.chevron_right_rounded,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final IconData trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LbSize.compactRow,
      child: InkWell(
        onTap: onTap,
        focusColor: LbColors.onDarkFillStrong,
        splashColor: LbColors.onDarkFill,
        child: Padding(
          padding: const EdgeInsets.only(left: 14, right: LbSpace.sm),
          child: Row(
            children: [
              Icon(icon, color: LbColors.onDarkSecondary, size: 20),
              const SizedBox(width: LbSpace.sm),
              Expanded(
                child: Text(
                  label,
                  style: LbType.body.copyWith(color: LbColors.cream),
                ),
              ),
              Icon(trailing, color: LbColors.onDarkFaint, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
