import 'package:flutter/material.dart';

import '../design/design.dart';
import '../models/saved_site.dart';

/// The square icon of a saved site.
class SiteAvatar extends StatelessWidget {
  const SiteAvatar({
    super.key,
    required this.site,
    this.size = LbSize.tileSmall,
    this.elevated = false,
  });

  final SavedSite site;
  final double size;
  final bool elevated;

  @override
  Widget build(BuildContext context) => LbSiteTile(
    name: site.name,
    domain: site.domain,
    isPrimeshows: site.isPrimeshows,
    size: size,
    elevated: elevated,
  );
}

/// `https://example.com/path/` → `example.com/path`.
String displayUrl(String url) {
  var s = url.replaceFirst(RegExp(r'^https?://'), '');
  if (s.endsWith('/')) s = s.substring(0, s.length - 1);
  return s;
}

/// The ⋮ button with Update and Delete.
class _SiteMenuButton extends StatelessWidget {
  const _SiteMenuButton({
    required this.site,
    required this.onEdit,
    required this.onDelete,
  });

  final SavedSite site;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Options for ${site.name}',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'edit') onEdit();
        if (value == 'delete') onDelete();
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined, color: LbColors.text, size: 20),
              const SizedBox(width: LbSpace.sm),
              Text('Update', style: LbType.body),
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
    this.autofocus = false,
  });

  final SavedSite site;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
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
              label: 'Open ${site.name}, ${site.domain}',
              excludeSemantics: true,
              child: InkWell(
                autofocus: autofocus,
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Row(
                    children: [
                      SiteAvatar(site: site),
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
                              displayUrl(site.url),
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
              onDelete: onDelete,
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
    this.autofocus = false,
  });

  final SavedSite site;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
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
                    SiteAvatar(site: site, size: LbSize.tileMedium),
                    const Spacer(),
                    // Reachable with the remote: Right from the tile.
                    _SiteMenuButton(
                      site: site,
                      onEdit: widget.onEdit,
                      onDelete: widget.onDelete,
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
                      displayUrl(site.url),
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
