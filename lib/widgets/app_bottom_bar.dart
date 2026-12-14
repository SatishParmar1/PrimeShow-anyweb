import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../design/design.dart';

/// Native bottom navigation bar.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
    this.wrapItem,
  });

  final List<AppTab> tabs;

  /// Wraps the tab at an index, e.g. to make it a step of a tour.
  final Widget Function(int index, Widget item)? wrapItem;

  /// Index into [tabs], or -1 when no tab matches the current page.
  final int currentIndex;
  final ValueChanged<int> onTap;

  Widget _wrap(int i, Widget item) => wrapItem?.call(i, item) ?? item;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: LbColors.midnight,
        border: Border(top: BorderSide(color: LbColors.onDarkFill)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: LbSize.tabBar,
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: _wrap(
                  i,
                  _TabItem(
                    tab: tabs[i],
                    selected: i == currentIndex,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(i);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? LbColors.cream : LbColors.onDarkMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        splashColor: LbColors.onDarkFill,
        highlightColor: Colors.transparent,
        focusColor: LbColors.onDarkFillStrong,
        highlightShape: BoxShape.rectangle,
        containedInkWell: true,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: LbMotion.base,
              curve: LbMotion.ease,
              width: selected ? 56 : 40,
              height: 30,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(LbRadius.pill),
                color: selected ? LbColors.plum : Colors.transparent,
              ),
              child: Icon(
                selected ? tab.activeIcon : tab.icon,
                size: 22,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tab.label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: LbType.tiny.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
