import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../design/design.dart';
import '../models/saved_site.dart';
import '../utils/app_device.dart';
import 'site_card.dart';

enum MoreActionType {
  openPath,
  sites,
  share,
  copyLink,
  openInBrowser,
  reload,
  editTabs,
  clearCache,
  back,
  forward,
  find,
  textSize,
  siteSettings,
  toggleDesktop,
  switchTo,
  addToLinks,
  saveCurrentPage,
  sendToTv,
}

class MoreAction {
  const MoreAction(this.type, [this.path, this.site]);
  final MoreActionType type;
  final String? path;

  /// The link for [MoreActionType.switchTo].
  final SavedSite? site;
}

/// What the shell menu shows about the open page.
class ShellMenuInfo {
  const ShellMenuInfo({
    this.canGoBack = false,
    this.canGoForward = false,
    this.textZoom = 100,
    this.desktopSite = false,
    this.blocksAds = false,
    this.redirectsStopped = 0,
    this.cookieCount,
    this.switchTo = const [],
    this.canAdd = false,
    this.canSendToTv = false,
  });

  final bool canGoBack;
  final bool canGoForward;
  final int textZoom;
  final bool desktopSite;
  final bool blocksAds;
  final int redirectsStopped;
  final int? cookieCount;

  /// Other links to jump to (pinned and recently opened).
  final List<SavedSite> switchTo;

  /// The open link isn't saved (it came from a notification): offer to add it.
  final bool canAdd;
  final bool canSendToTv;
}

/// Shows a sheet over the website and returns
/// the chosen action (or null).
///
/// [links] are the site's own pages (shown under "Browse"); pass an empty
/// list for websites without a menu.
Future<MoreAction?> showMoreSheet(
  BuildContext context, {
  required String currentPath,
  required SavedSite site,
  List<MenuLink> links = const [],
  bool canEditTabs = false,
  ShellMenuInfo info = const ShellMenuInfo(),
}) {
  return showModalBottomSheet<MoreAction>(
    context: context,
    backgroundColor: LbColors.page,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxWidth: 620,
      maxHeight: MediaQuery.sizeOf(context).height * 0.88,
    ),
    sheetAnimationStyle: linkBankSheetMotion(context),
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(LbRadius.xxl)),
    ),
    builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: LbTheme.pageOverlay,
      child: _MoreSheet(
        currentPath: currentPath,
        links: links,
        site: site,
        canEditTabs: canEditTabs,
        info: info,
      ),
    ),
  );
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.currentPath,
    required this.links,
    required this.site,
    required this.info,
    this.canEditTabs = false,
  });

  final String currentPath;
  final List<MenuLink> links;
  final SavedSite site;
  final bool canEditTabs;
  final ShellMenuInfo info;

  @override
  Widget build(BuildContext context) {
    void pick(MoreActionType type, [String? path, SavedSite? other]) =>
        Navigator.pop(context, MoreAction(type, path, other));
    final cookies = info.cookieCount;
    final status = [
      if (info.blocksAds) 'Ad blocking on',
      if (info.redirectsStopped > 0)
        '${info.redirectsStopped} '
            '${info.redirectsStopped == 1 ? 'redirect' : 'redirects'} stopped',
      if (cookies != null) '$cookies ${cookies == 1 ? 'cookie' : 'cookies'}',
    ];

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
            _SiteHeader(site: site),
            const SizedBox(height: LbSpace.sm),
            const Divider(height: 1),
            _ToolGrid(
              children: [
                _ToolTile(
                  Icons.chevron_left_rounded,
                  'Back',
                  info.canGoBack ? () => pick(MoreActionType.back) : null,
                  autofocus: AppDevice.isTv && links.isEmpty && info.canGoBack,
                ),
                _ToolTile(
                  Icons.chevron_right_rounded,
                  'Forward',
                  info.canGoForward ? () => pick(MoreActionType.forward) : null,
                ),
                _ToolTile(
                  Icons.refresh_rounded,
                  'Reload',
                  () => pick(MoreActionType.reload),
                  autofocus: AppDevice.isTv && links.isEmpty && !info.canGoBack,
                ),
                _ToolTile(
                  Icons.grid_view_rounded,
                  'My links',
                  () => pick(MoreActionType.sites),
                ),
              ],
            ),
            const Divider(height: 1),
            const SizedBox(height: LbSpace.sm),
            _ToolGrid(
              children: [
                _ToolTile(
                  Icons.search_rounded,
                  'Find',
                  () => pick(MoreActionType.find),
                ),
                _ToolTile(
                  Icons.format_size_rounded,
                  'Text ${info.textZoom}%',
                  () => pick(MoreActionType.textSize),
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
            if (info.switchTo.isNotEmpty) ...[
              const SizedBox(height: LbSpace.md),
              const _SectionLabel('Switch to'),
              const SizedBox(height: LbSpace.xs),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(16) + 64,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final other in info.switchTo)
                      _SwitchTile(
                        site: other,
                        onTap: () => pick(MoreActionType.switchTo, null, other),
                      ),
                  ],
                ),
              ),
            ],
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
                      autofocus: AppDevice.isTv && i == 0,
                      selected: link.matches(currentPath),
                    ),
                ],
              ),
            ],
            const SizedBox(height: LbSpace.md),
            LbGroup(
              radius: LbRadius.lg,
              children: [
                if (info.canAdd)
                  LbRow(
                    icon: Icons.add_rounded,
                    title: 'Add to LinkBank',
                    onTap: () => pick(MoreActionType.addToLinks),
                  ),
                LbRow(
                  icon: Icons.bookmark_add_outlined,
                  title: 'Save current page',
                  onTap: () => pick(MoreActionType.saveCurrentPage),
                ),
                if (info.canSendToTv)
                  LbRow(
                    icon: Icons.connected_tv_outlined,
                    title: 'Send to TV',
                    onTap: () => pick(MoreActionType.sendToTv),
                  ),
                LbRow(
                  icon: Icons.settings_outlined,
                  title: 'Site settings',
                  subtitle: status.isEmpty ? null : status.join(' · '),
                  onTap: () => pick(MoreActionType.siteSettings),
                ),
                LbSwitchRow(
                  icon: Icons.desktop_windows_outlined,
                  title: 'Request desktop site',
                  value: info.desktopSite,
                  onChanged: (_) => pick(MoreActionType.toggleDesktop),
                ),
                if (canEditTabs)
                  LbRow(
                    icon: Icons.tune_rounded,
                    title: 'Edit tabs',
                    onTap: () => pick(MoreActionType.editTabs),
                  ),
                LbRow(
                  icon: Icons.open_in_new_rounded,
                  title: 'Open in browser',
                  onTap: () => pick(MoreActionType.openInBrowser),
                  trailing: LbRowTrailing.external,
                ),
                LbRow(
                  icon: Icons.cleaning_services_outlined,
                  title: 'Clear cache',
                  onTap: () => pick(MoreActionType.clearCache),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The saved site's icon, name and host.
class _SiteHeader extends StatelessWidget {
  const _SiteHeader({required this.site});

  final SavedSite site;

  @override
  Widget build(BuildContext context) {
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
                  color: LbColors.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                site.host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LbType.caption.copyWith(color: LbColors.textMuted),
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
        style: LbType.caption.copyWith(color: LbColors.textMuted),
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
    // As tall as a phone's tile (icon, gap, one line of label, room around
    // them) on any width, so a wide sheet does not grow giant tiles.
    final style = LbType.tiny;
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        (style.height ?? 1.3);
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: LbSpace.xs,
        crossAxisSpacing: LbSpace.xs,
        mainAxisExtent: 20 + 4 + line * 2 + 2 * LbSpace.xxs,
      ),
      children: children,
    );
  }
}

/// Icon and label on an unfilled button; tinted when it is the current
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

  /// Null shows the tile dimmed (Forward with no next page).
  final VoidCallback? onTap;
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
          ? const BorderSide(color: LbColors.plum, width: 2)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: widget.onTap == null ? 0.38 : 1,
        child: Material(
          color: widget.selected ? LbColors.segmentTrack : Colors.transparent,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            autofocus: widget.autofocus,
            onTap: widget.onTap,
            onFocusChange: (f) => setState(() => _focused = f),
            focusColor: Colors.transparent,
            splashColor: LbColors.segmentTrack,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxs),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, color: LbColors.text, size: 20),
                  const SizedBox(height: 6),
                  Text(
                    widget.label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: LbType.tiny.copyWith(color: LbColors.text),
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

/// Another link to jump to: its tile and name.
class _SwitchTile extends StatefulWidget {
  const _SwitchTile({required this.site, required this.onTap});

  final SavedSite site;
  final VoidCallback onTap;

  @override
  State<_SwitchTile> createState() => _SwitchTileState();
}

class _SwitchTileState extends State<_SwitchTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Switch to ${widget.site.name}',
      onTap: widget.onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (f) => setState(() => _focused = f),
        focusColor: Colors.transparent,
        borderRadius: BorderRadius.circular(LbRadius.lg),
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              const SizedBox(height: LbSpace.xxs),
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : LbMotion.focus,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(LbRadius.lg),
                  border: Border.all(
                    color: _focused ? LbColors.plum : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: SiteAvatar(site: widget.site, size: LbSize.tileMedium),
              ),
              const SizedBox(height: LbSpace.xxs),
              Text(
                widget.site.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LbType.tiny.copyWith(color: LbColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
