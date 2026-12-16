import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Ad and tracker servers LinkBank blocks inside websites.
///
/// A short list of the networks most pages load from; it is applied by the
/// WebView itself, so blocked requests never leave the device.
abstract final class AdBlock {
  static const List<String> domains = [
    // Ad networks
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'googletagservices.com',
    'adservice.google.com',
    'amazon-adsystem.com',
    'adnxs.com',
    'criteo.com',
    'criteo.net',
    'taboola.com',
    'outbrain.com',
    'pubmatic.com',
    'rubiconproject.com',
    'openx.net',
    'casalemedia.com',
    'adsrvr.org',
    'smartadserver.com',
    'media.net',
    'mgid.com',
    'revcontent.com',
    'yieldmo.com',
    'bidswitch.net',
    '3lift.com',
    'sharethrough.com',
    'teads.tv',
    'adform.net',
    'zedo.com',
    // Pop-up and redirect networks
    'popads.net',
    'popcash.net',
    'propellerads.com',
    'adsterra.com',
    'exoclick.com',
    'juicyads.com',
    'trafficjunky.net',
    'onclickads.net',
    'hilltopads.net',
    'adcash.com',
    // Trackers
    'google-analytics.com',
    'googletagmanager.com',
    'scorecardresearch.com',
    'quantserve.com',
    'moatads.com',
    'doubleverify.com',
    'hotjar.com',
    'clarity.ms',
    'mc.yandex.ru',
    'ads-twitter.com',
    'analytics.tiktok.com',
  ];

  /// `^https?://[a-z0-9.-]*doubleclick\.net[:/].*` – the whole URL must
  /// match on Android, and WebKit's filter has no alternation, so there is
  /// one rule per domain.
  static String filterFor(String domain) =>
      '^https?://[a-z0-9.-]*${RegExp.escape(domain)}[:/].*';

  static final List<ContentBlocker> blockers = [
    for (final d in domains)
      ContentBlocker(
        trigger: ContentBlockerTrigger(urlFilter: filterFor(d)),
        action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
      ),
  ];
}
