import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config/app_config.dart';
import 'design/design.dart';
import 'screens/intro_screen.dart';
import 'screens/sites_home.dart';
import 'services/first_run.dart';
import 'services/privacy_store.dart';
import 'services/site_data.dart';
import 'services/site_icons.dart';
import 'services/site_nav_store.dart';
import 'utils/app_device.dart';
import 'utils/link_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppDevice.init();
  await FirstRun.init();
  await SiteNavStore.init();
  await SiteIcons.instance.init();
  await PrivacyStore.instance.init();
  // "Delete cookies when the app closes": also done here, in case the app
  // was closed without warning last time.
  if (PrivacyStore.instance.clearCookiesOnClose) unawaited(SiteData.clearAll());
  _registerFontLicences();

  // TVs are always landscape – never lock them to portrait.
  await SystemChrome.setPreferredOrientations(
    AppConfig.lockPortrait && !AppDevice.isTv
        ? const [DeviceOrientation.portraitUp]
        : DeviceOrientation.values,
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(LbTheme.pageOverlay);

  runApp(PrimeshowsApp(initialUrl: await _initialDeepLink()));
}

/// The bundled fonts are under the SIL Open Font License, which asks that the
/// licence travels with them: list it in Flutter's licence page.
void _registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in const [
      ('Inter', 'assets/fonts/Inter-OFL.txt'),
      ('Outfit', 'assets/fonts/Outfit-OFL.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        family,
      ], await rootBundle.loadString(file));
    }
  });
}

/// The primeshows.org link the app was opened with, if any.
Future<String?> _initialDeepLink() async {
  final isMobile =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (!isMobile) return null;
  try {
    final uri = await AppLinks().getInitialLink().timeout(
      const Duration(seconds: 2),
    );
    return uri == null ? null : LinkHandler.deepLinkToUrl(uri);
  } catch (_) {
    return null;
  }
}

class PrimeshowsApp extends StatelessWidget {
  const PrimeshowsApp({super.key, this.initialUrl});

  final String? initialUrl;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: LbTheme.pageOverlay,
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.light,
        theme: LbTheme.light(),
        // First start: the intro pages. Opened from a link: straight to it
        // (the intro then waits for the next normal start).
        home: FirstRun.introSeen || initialUrl != null
            ? SitesHome(initialUrl: initialUrl)
            : const IntroScreen(),
      ),
    );
  }
}
