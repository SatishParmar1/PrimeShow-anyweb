import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../design/design.dart';
import '../models/saved_site.dart';
import 'site_card.dart';

/// Loading overlay shown over a site until its first page is ready. Fades out
/// when [visible] becomes false.
///
/// Primeshows keeps its own branded splash (the site's dark look); every
/// other site gets a blush page with its icon and name.
class SplashOverlay extends StatelessWidget {
  const SplashOverlay({super.key, required this.visible, required this.site});

  final bool visible;
  final SavedSite site;

  /// Background of the Primeshows splash image (the site's own colour).
  static const Color _primeshowsBackground = Color(0xFF00040A);

  @override
  Widget build(BuildContext context) {
    final primeshows = site.isPrimeshows;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: LbMotion.slow,
        curve: Curves.easeOut,
        child: Container(
          color: primeshows ? _primeshowsBackground : LbColors.page,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (primeshows)
                Image.asset(
                  'assets/icon/splash.png',
                  width: 230,
                  height: 230,
                  semanticLabel: AppConfig.appName,
                  errorBuilder: (_, _, _) => Text(
                    AppConfig.appName,
                    style: LbType.title.copyWith(color: LbColors.cream),
                  ),
                )
              else ...[
                SiteAvatar(site: site, size: LbSize.tileLarge, elevated: true),
                const SizedBox(height: LbSpace.lg),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxl),
                  child: Text(
                    site.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: LbType.stateTitle,
                  ),
                ),
              ],
              const SizedBox(height: LbSpace.xl + 4),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: primeshows ? LbColors.rose : LbColors.mauve,
                  semanticsLabel: 'Loading ${site.name}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
