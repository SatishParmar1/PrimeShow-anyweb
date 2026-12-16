import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../utils/app_device.dart';
import 'site_card.dart';

/// Covers the WebView during its first load without delaying a ready page.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({
    super.key,
    required this.visible,
    required this.site,
    this.progress = 0,
  });

  final bool visible;
  final SavedSite site;
  final int progress;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay> {
  Timer? _slowTimer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _resetTimer();
  }

  @override
  void didUpdateWidget(SplashOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible ||
        oldWidget.site.id != widget.site.id) {
      _resetTimer();
    }
  }

  void _resetTimer() {
    _slowTimer?.cancel();
    _slow = false;
    if (widget.visible) {
      _slowTimer = Timer(const Duration(seconds: 8), () {
        setState(() => _slow = true);
      });
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tv = AppDevice.isTv;
    final dark = widget.site.isPrimeshows;
    final progress = widget.progress.clamp(0, 100) / 100;
    final status = _slow
        ? 'Taking longer than usual'
        : progress == 0
        ? 'Connecting…'
        : 'Loading page…';
    final secondary = dark ? LbColors.onDarkSecondary : LbColors.textSecondary;
    return IgnorePointer(
      ignoring: !widget.visible,
      child: ExcludeSemantics(
        excluding: !widget.visible,
        child: AnimatedOpacity(
          opacity: widget.visible ? 1 : 0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: Material(
            color: dark ? LbColors.midnight : LbColors.page,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LbSpace.page),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: tv ? 430 : 310),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SiteAvatar(site: widget.site, size: tv ? 64 : 48),
                          const SizedBox(height: LbSpace.md),
                          Text(
                            widget.site.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: (tv ? LbType.title : LbType.stateTitle)
                                .copyWith(
                                  color: dark ? LbColors.cream : LbColors.text,
                                ),
                          ),
                          Text(
                            widget.site.host,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LbType.body.copyWith(color: secondary),
                          ),
                          const SizedBox(height: LbSpace.lg),
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: progress),
                            duration: reduceMotion || !widget.visible
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            builder: (context, value, child) =>
                                LinearProgressIndicator(
                                  value: value,
                                  minHeight: 3,
                                  borderRadius: BorderRadius.circular(2),
                                  backgroundColor: dark
                                      ? LbColors.onDarkFill
                                      : LbColors.outline,
                                  color: dark ? LbColors.rose : LbColors.plum,
                                  semanticsLabel: 'Page loading progress',
                                ),
                          ),
                          const SizedBox(height: LbSpace.xs),
                          Semantics(
                            liveRegion: true,
                            label: status,
                            excludeSemantics: true,
                            child: AnimatedSwitcher(
                              duration: reduceMotion || !widget.visible
                                  ? Duration.zero
                                  : const Duration(milliseconds: 150),
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previous,
                                  if (current != null) current,
                                ],
                              ),
                              transitionBuilder: (child, animation) =>
                                  FadeScaleTransition(
                                    animation: animation,
                                    child: child,
                                  ),
                              child: Text(
                                status,
                                key: ValueKey(status),
                                style: LbType.caption.copyWith(
                                  color: secondary,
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
        ),
      ),
    );
  }
}
