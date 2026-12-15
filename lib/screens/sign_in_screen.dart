import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../design/design.dart';
import '../utils/app_device.dart';
import '../utils/sign_in.dart';

/// Runs a "Sign in with Google" (or Apple, Facebook, Microsoft) page inside
/// the app, in a web view the provider accepts.
///
/// * Started by a redirect ([windowId] is null): when the provider sends the
///   viewer back to the site, the sheet closes and returns that address, for
///   the site's page to open. Cookies are shared, so the site sees the sign-in.
/// * Started as a pop-up ([windowId] set): the site's page talks to this window
///   itself and closes it when the sign-in is done.
class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    this.url,
    this.windowId,
    required this.ownsHost,
  });

  final Uri? url;
  final int? windowId;

  /// Whether a host belongs to the site that asked for the sign-in.
  final bool Function(String host) ownsHost;

  /// The web view's agent without the parts Google refuses; read once.
  static String? _browserAgent;
  static Future<String?>? _loading;

  /// Reads the agent ahead of time, so the sheet opens without a wait.
  static Future<String?> prepareAgent() {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return Future.value(null);
    }
    if (_browserAgent != null) return Future.value(_browserAgent);
    return _loading ??= _readAgent().whenComplete(() => _loading = null);
  }

  /// Never waits long: without the agent the sheet still opens, with the
  /// web view's own.
  static Future<String?> _readAgent() async {
    try {
      final agent = await InAppWebViewController.getDefaultUserAgent().timeout(
        const Duration(seconds: 3),
      );
      return _browserAgent = SignIn.browserUserAgent(agent);
    } catch (_) {
      return null;
    }
  }

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  InAppWebViewController? _controller;
  bool _ready = false;
  int _progress = 0;
  Uri? _current;

  /// The provider's pages have been reached. Before that, a pop-up that goes
  /// anywhere but the site or a provider is an advert and is closed.
  bool _reachedProvider = false;

  /// The provider answered the site with a form (Apple does): let the site's
  /// page take it here, then hand the page it lands on to the site's view.
  bool _handOffOnStop = false;

  bool _closed = false;

  bool get _isPopup => widget.windowId != null;
  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;
  bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _current = widget.url;
    final url = widget.url;
    _reachedProvider = url != null && SignIn.isProviderPage(url);
    if (_isAndroid && SignInScreen._browserAgent == null) {
      SignInScreen.prepareAgent().whenComplete(() {
        if (mounted) setState(() => _ready = true);
      });
    } else {
      _ready = true;
    }
  }

  void _close([String? handOff]) {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop(handOff);
  }

  InAppWebViewSettings get _settings => InAppWebViewSettings(
    isInspectable: kDebugMode,
    javaScriptEnabled: true,
    javaScriptCanOpenWindowsAutomatically: true,
    supportMultipleWindows: true,
    domStorageEnabled: true,
    databaseEnabled: true,
    thirdPartyCookiesEnabled: true,
    sharedCookiesEnabled: true,
    useShouldOverrideUrlLoading: true,
    userAgent: _isAndroid ? SignInScreen._browserAgent : null,
    applicationNameForUserAgent: _isIOS ? SignIn.iosAgentSuffix : null,
    // Android web views name the app in a header; Google refuses those.
    requestedWithHeaderOriginAllowList: _isAndroid ? <String>{} : null,
    safeBrowsingEnabled: true,
    transparentBackground: false,
  );

  bool _isOwnOrProvider(Uri uri) =>
      SignIn.isProviderPage(uri) || widget.ownsHost(uri.host);

  Future<NavigationActionPolicy> _shouldOverride(
    NavigationAction action,
  ) async {
    final uri = action.request.url;
    if (uri == null || !action.isForMainFrame) {
      return NavigationActionPolicy.ALLOW;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      // about:blank and friends load; app links (intent:, market:) do not.
      return const {'about', 'data', 'blob', 'javascript'}.contains(uri.scheme)
          ? NavigationActionPolicy.ALLOW
          : NavigationActionPolicy.CANCEL;
    }

    if (SignIn.isProviderPage(uri)) {
      _reachedProvider = true;
      return NavigationActionPolicy.ALLOW;
    }

    if (_isPopup) {
      if (!_reachedProvider && !widget.ownsHost(uri.host)) {
        _close(); // a pop-up advert, not a sign-in
        return NavigationActionPolicy.CANCEL;
      }
      return NavigationActionPolicy.ALLOW;
    }

    // Back at the site (or its own sign-in server).
    if (!_reachedProvider) return NavigationActionPolicy.ALLOW;
    if ((action.request.method ?? 'GET').toUpperCase() == 'POST') {
      _handOffOnStop = true;
      return NavigationActionPolicy.ALLOW;
    }
    _close(uri.toString());
    return NavigationActionPolicy.CANCEL;
  }

  void _onLoadStop(WebUri? url) {
    if (url == null || _isPopup || !_handOffOnStop) return;
    if (!SignIn.isProviderPage(url)) _close(url.toString());
  }

  void _onLoadStart(WebUri? url) {
    if (url == null) return;
    setState(() => _current = url);
    // A pop-up opened blank, then sent somewhere: the first real page decides.
    if (_isPopup &&
        !_reachedProvider &&
        (url.scheme == 'http' || url.scheme == 'https')) {
      if (SignIn.isProviderPage(url)) {
        _reachedProvider = true;
      } else if (!_isOwnOrProvider(url)) {
        _close();
      }
    }
  }

  Future<void> _back() async {
    final c = _controller;
    if (c != null && await c.canGoBack()) {
      await c.goBack();
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    final pad = tv ? LbSpace.tvPage : LbSpace.page;
    final host = _current?.host ?? '';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back());
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: tv ? 72 : 56,
          automaticallyImplyLeading: false,
          titleSpacing: pad - LbSpace.xs,
          title: Row(
            children: [
              IconButton(
                tooltip: 'Cancel sign-in',
                onPressed: _close,
                icon: Icon(Icons.close_rounded, size: tv ? 30 : 24),
                color: LbColors.textSecondary,
              ),
              const SizedBox(width: LbSpace.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Sign in',
                        style: tv
                            ? LbType.bodyStrong.copyWith(fontSize: 24)
                            : LbType.bodyStrong,
                      ),
                    ),
                    if (host.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            _current?.scheme == 'https'
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            size: tv ? 18 : 13,
                            color: LbColors.textMuted,
                          ),
                          const SizedBox(width: LbSpace.xxs),
                          Flexible(
                            child: Text(
                              host,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tv
                                  ? LbType.caption.copyWith(fontSize: 20)
                                  : LbType.caption,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(2),
            child: _progress > 0 && _progress < 100
                ? LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 2,
                    color: LbColors.plum,
                    backgroundColor: Colors.transparent,
                  )
                : const SizedBox(height: 2),
          ),
        ),
        body: SafeArea(
          top: false,
          child: !_ready
              ? const Center(child: CircularProgressIndicator())
              : InAppWebView(
                  windowId: widget.windowId,
                  initialUrlRequest:
                      widget.windowId == null && widget.url != null
                      ? URLRequest(url: WebUri.uri(widget.url!))
                      : null,
                  initialSettings: _settings,
                  onWebViewCreated: (c) => _controller = c,
                  shouldOverrideUrlLoading: (c, action) =>
                      _shouldOverride(action),
                  onLoadStart: (c, url) => _onLoadStart(url),
                  onLoadStop: (c, url) => _onLoadStop(url),
                  onProgressChanged: (c, p) {
                    if (mounted) setState(() => _progress = p);
                  },
                  // The provider's own pop-ups open in this same sheet.
                  onCreateWindow: (c, action) async {
                    final u = action.request.url;
                    if (u != null) {
                      await c.loadUrl(urlRequest: URLRequest(url: u));
                    }
                    return false;
                  },
                  onCloseWindow: (c) => _close(),
                ),
        ),
      ),
    );
  }
}
