import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/android_entry_points.dart';
import '../services/privacy_store.dart';
import '../services/site_icons.dart';

Future<void> _requestHomeShortcut(BuildContext context, SavedSite site) async {
  final requested = await AndroidEntryPoints.instance.pinShortcut(site);
  if (!context.mounted || requested) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Could not request a shortcut')));
}

/// The square icon of a saved site.
class SiteAvatar extends StatelessWidget {
  const SiteAvatar({
    super.key,
    required this.site,
    this.size = LbSize.tileSmall,
    this.elevated = false,
    this.badge,
  });

  final SavedSite site;
  final double size;
  final bool elevated;

  /// A small Midnight badge at the bottom right (private session).
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final b = badge;
    if (b == null) return _avatar();
    final d = (size * 0.36).clamp(16.0, 24.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _avatar(),
          Positioned(
            right: -d * 0.2,
            bottom: -d * 0.2,
            child: Container(
              width: d,
              height: d,
              decoration: BoxDecoration(
                color: LbColors.midnight,
                shape: BoxShape.circle,
                border: Border.all(color: LbColors.page, width: 2),
              ),
              child: Icon(b, size: d * 0.55, color: LbColors.cream),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar() => ListenableBuilder(
    listenable: SiteIcons.instance,
    builder: (context, _) {
      final icons = SiteIcons.instance;
      final logo = icons.of(site);
      // While the logo is read for the first time: a shimmering skeleton
      // tile at the final size (still under reduced motion).
      if (logo == null && icons.isLoading(site)) {
        return ExcludeSemantics(
          child: Shimmer.fromColors(
            baseColor: LbColors.segmentTrack,
            highlightColor: LbColors.card,
            enabled: !MediaQuery.disableAnimationsOf(context),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: LbColors.segmentTrack,
                borderRadius: BorderRadius.circular(LbRadius.tile(size)),
              ),
            ),
          ),
        );
      }
      return LbSiteTile(
        name: site.name,
        domain: site.domain,
        isPrimeshows: site.isPrimeshows,
        size: size,
        elevated: elevated,
        logo: logo,
      );
    },
  );
}

/// `https://example.com/path/` → `example.com/path`.
String displayUrl(String url) {
  var s = url.replaceFirst(RegExp(r'^https?://'), '');
  if (s.endsWith('/')) s = s.substring(0, s.length - 1);
  return s;
}

/// The ⋮ button with Pin, Update and Delete.
class _SiteMenuButton extends StatelessWidget {
  const _SiteMenuButton({
    required this.site,
    required this.onEdit,
    required this.onDelete,
    this.onTogglePin,
    this.onCopy,
    this.onOpen,
  });

  final SavedSite site;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onTogglePin;
  final VoidCallback? onCopy;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Options for ${site.name}',
      position: PopupMenuPosition.under,
      onSelected: (value) async {
        if (value == 'open') onOpen?.call();
        if (value == 'copy') onCopy?.call();
        if (value == 'pin') onTogglePin?.call();
        if (value == 'edit') onEdit();
        if (value == 'delete') onDelete();
        if (value == 'shortcut') {
          await _requestHomeShortcut(context, site);
        }
      },
      itemBuilder: (context) => [
        if (onCopy != null) ...[
          const PopupMenuItem(value: 'open', child: Text('Open')),
          const PopupMenuItem(value: 'copy', child: Text('Copy URL')),
        ],
        if (onTogglePin != null)
          PopupMenuItem(
            value: 'pin',
            child: Row(
              children: [
                Icon(
                  site.pinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  color: LbColors.text,
                  size: 20,
                ),
                const SizedBox(width: LbSpace.sm),
                Text(site.pinned ? 'Unpin' : 'Pin', style: LbType.body),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined, color: LbColors.text, size: 20),
              const SizedBox(width: LbSpace.sm),
              Text(onCopy != null ? 'Edit' : 'Update', style: LbType.body),
            ],
          ),
        ),
        if (AndroidEntryPoints.instance.supportsShortcuts && !site.isUnsaved)
          PopupMenuItem(
            value: 'shortcut',
            child: Row(
              children: [
                const Icon(
                  Icons.add_to_home_screen,
                  color: LbColors.text,
                  size: 20,
                ),
                const SizedBox(width: LbSpace.sm),
                Text('Add to Home screen', style: LbType.body),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(
                Icons.delete_outline_rounded,
                color: LbColors.danger,
                size: 20,
              ),
              const SizedBox(width: LbSpace.sm),
              Text(
                'Delete',
                style: LbType.body.copyWith(color: LbColors.danger),
              ),
            ],
          ),
        ),
      ],
      child: const SizedBox(
        width: LbSize.touch,
        height: LbSize.touch,
        child: Icon(Icons.more_vert_rounded, color: LbColors.textMuted),
      ),
    );
  }
}

/// A saved website as a row in the Lobby's white card: icon, name, address
/// and a ⋮ menu. Tap opens the site.
class SiteRow extends StatelessWidget {
  const SiteRow({
    super.key,
    required this.site,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    this.onTogglePin,
    this.onCopy,
    this.subtitle,
    this.autofocus = false,
  });

  final SavedSite site;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onTogglePin;
  final VoidCallback? onCopy;

  /// Replaces the address line ("daybook.example.com · 2 min ago").
  final String? subtitle;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LbSize.row,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Open ${site.name}, ${subtitle ?? site.domain}',
              excludeSemantics: true,
              child: InkWell(
                autofocus: autofocus,
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Row(
                    children: [
                      SiteAvatar(site: site, badge: privateBadgeOf(site)),
                      const SizedBox(width: LbSpace.sm),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              site.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LbType.bodyMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle ?? displayUrl(site.url),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LbType.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: LbSpace.xxs),
            child: _SiteMenuButton(
              site: site,
              onEdit: onEdit,
              onOpen: onOpen,
              onCopy: onCopy,
              onDelete: onDelete,
              onTogglePin: onTogglePin,
            ),
          ),
        ],
      ),
    );
  }
}

/// A saved website as a TV tile: white card, big icon, name and address.
/// OK opens it; the menu key (or long-press OK) opens Update / Delete.
class SiteTvTile extends StatefulWidget {
  const SiteTvTile({
    super.key,
    required this.site,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
    this.onTogglePin,
    this.subtitle,
    this.autofocus = false,
  });

  final SavedSite site;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onTogglePin;

  /// Replaces the address line ("Private session", "Desktop site").
  final String? subtitle;
  final bool autofocus;

  @override
  State<SiteTvTile> createState() => _SiteTvTileState();
}

class _SiteTvTileState extends State<SiteTvTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final site = widget.site;
    return LbFocusFrame(
      focused: _focused,
      radius: LbRadius.xxl,
      child: Material(
        color: LbColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LbRadius.xxl),
          side: BorderSide(
            color: _focused ? Colors.transparent : LbColors.tileOutline,
          ),
        ),
        child: InkWell(
          autofocus: widget.autofocus,
          onTap: widget.onOpen,
          onLongPress: widget.onEdit,
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(LbSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SiteAvatar(
                      site: site,
                      size: LbSize.tileMedium,
                      badge: privateBadgeOf(site),
                    ),
                    const Spacer(),
                    // Reachable with the remote: Right from the tile.
                    _SiteMenuButton(
                      site: site,
                      onEdit: widget.onEdit,
                      onDelete: widget.onDelete,
                      onTogglePin: widget.onTogglePin,
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      site.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LbType.bodyStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle ?? displayUrl(site.url),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LbType.caption.copyWith(
                        color: _focused
                            ? LbColors.textSecondary
                            : LbColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The private-session badge, or null.
IconData? privateBadgeOf(SavedSite site) =>
    PrivacyStore.instance.settingsFor(site).keepSignedIn
    ? null
    : Icons.visibility_off_rounded;

/// A pinned link in the Lobby's grid: its tile and name. Long-press for
/// Unpin, Update and Delete.
class PinnedTile extends StatelessWidget {
  const PinnedTile({
    super.key,
    required this.site,
    required this.onOpen,
    required this.onOptions,
    this.autofocus = false,
  });

  final SavedSite site;
  final VoidCallback onOpen;
  final VoidCallback onOptions;
  final bool autofocus;

  /// The icon's side; the Lobby sizes its grid rows from it.
  static const double iconSize = 56;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open ${site.name}',
      hint: 'Long-press for options',
      excludeSemantics: true,
      child: InkWell(
        autofocus: autofocus,
        onTap: onOpen,
        onLongPress: onOptions,
        borderRadius: BorderRadius.circular(LbRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LbSpace.xxs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SiteAvatar(
                site: site,
                size: iconSize,
                elevated: true,
                badge: privateBadgeOf(site),
              ),
              const SizedBox(height: 6),
              Text(
                site.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: LbType.caption.copyWith(color: LbColors.textStrong),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unpin / Update / Delete for a pinned tile, as a sheet.
Future<void> showLinkOptions(
  BuildContext context, {
  required SavedSite site,
  required VoidCallback onTogglePin,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // Scrolls on a short screen (a phone on its side) instead of clipping.
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (sheet) {
      void run(VoidCallback action) {
        Navigator.pop(sheet);
        action();
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LbSpace.page,
              0,
              LbSpace.page,
              LbSpace.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SiteAvatar(site: site, size: LbSize.tileMedium),
                    const SizedBox(width: LbSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(site.name, style: LbType.bodyStrong),
                          Text(site.domain, style: LbType.caption),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LbSpace.md),
                LbGroup(
                  children: [
                    LbRow(
                      icon: site.pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      title: site.pinned ? 'Unpin' : 'Pin',
                      trailing: LbRowTrailing.none,
                      onTap: () => run(onTogglePin),
                    ),
                    LbRow(
                      icon: Icons.edit_outlined,
                      title: 'Update',
                      trailing: LbRowTrailing.none,
                      onTap: () => run(onEdit),
                    ),
                    if (AndroidEntryPoints.instance.supportsShortcuts)
                      LbRow(
                        icon: Icons.add_to_home_screen,
                        title: 'Add to Home screen',
                        trailing: LbRowTrailing.none,
                        onTap: () =>
                            run(() => _requestHomeShortcut(context, site)),
                      ),
                    LbRow(
                      icon: Icons.delete_outline_rounded,
                      title: 'Delete',
                      danger: true,
                      trailing: LbRowTrailing.none,
                      onTap: () => run(onDelete),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// "Add a link" tile on TV (no floating button there): Midnight card with a
/// Violet plus.
class AddSiteCard extends StatefulWidget {
  const AddSiteCard({super.key, required this.onTap, this.autofocus = false});

  final VoidCallback onTap;
  final bool autofocus;

  @override
  State<AddSiteCard> createState() => _AddSiteCardState();
}

class _AddSiteCardState extends State<AddSiteCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return LbFocusFrame(
      focused: _focused,
      radius: LbRadius.xxl,
      child: Material(
        color: LbColors.midnight,
        borderRadius: BorderRadius.circular(LbRadius.xxl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: widget.autofocus,
          onTap: widget.onTap,
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(LbSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: LbSize.tileMedium,
                  height: LbSize.tileMedium,
                  decoration: BoxDecoration(
                    color: LbColors.violet,
                    borderRadius: BorderRadius.circular(
                      LbRadius.tile(LbSize.tileMedium),
                    ),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: LbColors.cream,
                    size: 26,
                  ),
                ),
                Text(
                  'Add link',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LbType.section.copyWith(color: LbColors.cream),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
