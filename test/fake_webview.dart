// A stand-in web view, so the site page can run in widget tests.
//
// It hands the page a controller, as the real one does, and reports the page
// as loaded at once. What the page asks of it is kept in [FakeWeb].
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// What the site page asked of the stand-in web view.
class FakeWeb {
  static final List<String> loaded = [];
  static final List<String> scripts = [];
  static final List<String> userScriptGroups = [];
  static int reloads = 0;
  static bool canGoBack = false;
  static bool canGoForward = false;

  /// What `evaluateJavascript` answers; null by default.
  static dynamic Function(String source)? answer;

  static void reset() {
    loaded.clear();
    scripts.clear();
    userScriptGroups.clear();
    reloads = 0;
    canGoBack = false;
    canGoForward = false;
    answer = null;
  }
}

class FakeWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) => _FakeWidget(params);

  @override
  PlatformInAppWebViewController createPlatformInAppWebViewController(
    PlatformInAppWebViewControllerCreationParams params,
  ) => _FakeController(params);

  @override
  PlatformFindInteractionController createPlatformFindInteractionController(
    PlatformFindInteractionControllerCreationParams params,
  ) => _FakeFind(params);

  @override
  PlatformPullToRefreshController createPlatformPullToRefreshController(
    PlatformPullToRefreshControllerCreationParams params,
  ) => _FakePull(params);

  @override
  PlatformCookieManager createPlatformCookieManager(
    PlatformCookieManagerCreationParams params,
  ) => _FakeCookies(params);

  @override
  PlatformWebStorageManager createPlatformWebStorageManager(
    PlatformWebStorageManagerCreationParams params,
  ) => _FakeStorage(params);
}

class _FakeWidget extends PlatformInAppWebViewWidget {
  _FakeWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => _FakePage(params: params);

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      params.controllerFromPlatform!(controller) as T;

  @override
  void dispose() {}
}

class _FakePage extends StatefulWidget {
  const _FakePage({required this.params});
  final PlatformInAppWebViewWidgetCreationParams params;

  @override
  State<_FakePage> createState() => _FakePageState();
}

class _FakePageState extends State<_FakePage> {
  late final _FakeController _platform;
  late final dynamic _controller;

  @override
  void initState() {
    super.initState();
    final p = widget.params;
    _platform = _FakeController(
      const PlatformInAppWebViewControllerCreationParams(id: 'fake'),
    );
    _platform.url = p.initialUrlRequest?.url;
    _controller = p.controllerFromPlatform?.call(_platform) ?? _platform;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dynamic params = p;
      params.onWebViewCreated?.call(_controller);
      final url = _platform.url;
      if (url == null) return;
      params.onLoadStart?.call(_controller, url);
      params.onProgressChanged?.call(_controller, 100);
      params.onLoadStop?.call(_controller, url);
    });
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Colors.white,
    child: Center(child: Text('web page')),
  );
}

class _FakeController extends PlatformInAppWebViewController {
  _FakeController(super.params) : super.implementation();

  WebUri? url;

  @override
  Future<WebUri?> getUrl() async => url;
  @override
  Future<String?> getTitle() async => 'Page';
  @override
  Future<bool> canGoBack() async => FakeWeb.canGoBack;
  @override
  Future<bool> canGoForward() async => FakeWeb.canGoForward;
  @override
  Future<void> goBack() async {}
  @override
  Future<void> goForward() async {}
  @override
  Future<void> reload() async => FakeWeb.reloads++;
  @override
  Future<void> stopLoading() async {}
  @override
  Future<WebHistory?> getCopyBackForwardList() async => null;
  @override
  Future<void> loadUrl({
    required URLRequest urlRequest,
    Uri? iosAllowingReadAccessTo,
    WebUri? allowingReadAccessTo,
  }) async {
    url = urlRequest.url;
    FakeWeb.loaded.add(urlRequest.url.toString());
  }

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async {
    FakeWeb.scripts.add(source);
    return FakeWeb.answer?.call(source);
  }

  @override
  Future<CallAsyncJavaScriptResult?> callAsyncJavaScript({
    required String functionBody,
    Map<String, dynamic> arguments = const <String, dynamic>{},
    ContentWorld? contentWorld,
  }) async => null;

  @override
  Future<void> setSettings({required InAppWebViewSettings settings}) async {}
  @override
  Future<void> addUserScript({required UserScript userScript}) async {
    FakeWeb.userScriptGroups.add(userScript.groupName ?? '');
  }

  @override
  Future<void> removeUserScriptsByGroupName({required String groupName}) async {
    FakeWeb.userScriptGroups.remove(groupName);
  }

  @override
  void addJavaScriptHandler({
    required String handlerName,
    required JavaScriptHandlerCallback callback,
  }) {}

  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Future<void> pauseTimers() async {}
  @override
  Future<void> resumeTimers() async {}
  @override
  void dispose({bool isKeepAlive = false}) {}
}

// The platform classes define every method as "not implemented", so each one
// the app calls is answered here.
class _FakeFind extends PlatformFindInteractionController {
  _FakeFind(super.params) : super.implementation();
  static final List<String> searches = [];
  @override
  Future<void> findAll({String? find}) async => searches.add(find ?? '');
  @override
  Future<void> findNext({bool forward = true}) async {}
  @override
  Future<void> clearMatches() async {}
  @override
  Future<void> setSearchText(String? searchText) async {}
  @override
  Future<FindSession?> getActiveFindSession() async => null;
  @override
  void dispose({bool isKeepAlive = false}) {}
}

class _FakePull extends PlatformPullToRefreshController {
  _FakePull(super.params) : super.implementation();
  @override
  Future<void> setEnabled(bool enabled) async {}
  @override
  Future<bool> isEnabled() async => true;
  @override
  Future<void> beginRefreshing() async {}
  @override
  Future<void> endRefreshing() async {}
  @override
  Future<bool> isRefreshing() async => false;
  @override
  void dispose({bool isKeepAlive = false}) {}
}

class _FakeCookies extends PlatformCookieManager {
  _FakeCookies(super.params) : super.implementation();
  @override
  dynamic noSuchMethod(Invocation i) => Future<dynamic>.value(<dynamic>[]);
}

class _FakeStorage extends PlatformWebStorageManager {
  _FakeStorage(super.params) : super.implementation();
  @override
  dynamic noSuchMethod(Invocation i) => Future<dynamic>.value(null);
}
