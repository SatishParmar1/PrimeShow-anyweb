import 'package:flutter/material.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/site_store.dart';
import 'site_card.dart';

/// Tablets: a Midnight rail beside the open site with the Lobby and the
/// other links (pinned, then recently opened, then the rest). The open link
/// has a ring.
class LinkRail extends StatelessWidget {
  const LinkRail({
    super.key,
    required this.current,
    required this.onLobby,
    required this.onSelect,
    this.groupSiteIds,
  });

  final SavedSite current;
  final VoidCallback onLobby;
  final ValueChanged<SavedSite> onSelect;
  final List<String>? groupSiteIds;

  static const double width = 76;

  List<SavedSite> _ordered(SiteStore store) {
    final group = groupSiteIds;
    if (group != null) {
      return [
        for (final id in group)
          if (id == current.id)
            current
          else if (store.byId(id) case final site?)
            site,
      ];
    }
    final out = <SavedSite>[];
    void add(SavedSite s) {
      if (!out.any((o) => o.id == s.id)) out.add(s);
    }

    store.pinned.forEach(add);
    store.recent(limit: 50).forEach(add);
    store.sites.forEach(add);
    if (!out.any((s) => s.id == current.id)) out.insert(0, current);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final store = SiteStore.instance;
    return Container(
      width: width,
      color: LbColors.midnight,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final sites = _ordered(store);
          return Column(
            children: [
              const SizedBox(height: LbSpace.sm),
              _RailButton(
                label: 'Lobby',
                onTap: onLobby,
                child: Container(
                  width: LbSize.tileMedium,
                  height: LbSize.tileMedium,
                  decoration: BoxDecoration(
                    color: LbColors.onDarkFill,
                    borderRadius: BorderRadius.circular(LbRadius.lg),
                  ),
                  child: const Icon(
                    Icons.grid_view_rounded,
                    color: LbColors.cream,
                    size: 22,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: LbSpace.md,
                  vertical: LbSpace.xs,
                ),
                child: Divider(height: 1, color: LbColors.onDarkFill),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: LbSpace.md),
                  children: [
                    for (final s in sites)
                      _RailButton(
                        label: s.name,
                        selected: s.id == current.id,
                        onTap: s.id == current.id ? null : () => onSelect(s),
                        child: SiteAvatar(site: s, size: LbSize.tileMedium),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RailButton extends StatefulWidget {
  const _RailButton({
    required this.label,
    required this.child,
    required this.onTap,
    this.selected = false,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;

  @override
  State<_RailButton> createState() => _RailButtonState();
}

class _RailButtonState extends State<_RailButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ring = widget.selected
        ? LbColors.rose
        : (_focused ? LbColors.cream : Colors.transparent);
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.selected ? '${widget.label}, open now' : widget.label,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.label,
        preferBelow: false,
        child: InkWell(
          onTap: widget.onTap ?? () {},
          onFocusChange: (f) => setState(() => _focused = f),
          focusColor: Colors.transparent,
          splashColor: LbColors.onDarkFill,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: LbSpace.xxs + 2),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: LbMotion.focus,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(LbRadius.lg + 3),
                    border: Border.all(color: ring, width: 2),
                  ),
                  child: widget.child,
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxs),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LbType.tiny.copyWith(
                      color: widget.selected
                          ? LbColors.cream
                          : LbColors.onDarkMuted,
                      fontSize: 10,
                    ),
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
