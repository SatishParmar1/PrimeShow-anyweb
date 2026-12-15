/// Rules for "Sign in with Google / Apple / Facebook / Microsoft" pages.
///
/// Google refuses to sign anyone in inside an embedded web view: it looks
/// for "; wv" in the user agent and for the X-Requested-With header. Handing
/// the page to Chrome does not help either, because the site never learns the
/// result. So these pages open in the app's own sign-in sheet, which looks like
/// a normal mobile browser, and shares its cookies with the site's page.
class SignIn {
  SignIn._();

  /// A page that starts a sign-in with an account provider.
  static bool isStart(Uri uri) {
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    if (_isGoogleAccounts(host)) return true;
    if (host == 'appleid.apple.com') return true;
    if (host == 'login.microsoftonline.com' || host == 'login.live.com') {
      return true;
    }
    if (_isUnder(host, 'facebook.com') &&
        (path.contains('/dialog/oauth') || path.startsWith('/login'))) {
      return true;
    }
    if (host == 'github.com' && path.startsWith('/login/oauth')) return true;
    if ((_isUnder(host, 'twitter.com') || _isUnder(host, 'x.com')) &&
        (path.startsWith('/i/oauth2') || path.startsWith('/oauth'))) {
      return true;
    }
    return _isFirebaseHandler(host, path);
  }

  /// Still inside the provider's pages (consent, account picker, 2-step
  /// check, Firebase's hand-off page), so the sign-in is not over yet.
  static bool isProviderPage(Uri uri) {
    if (isStart(uri)) return true;
    final host = uri.host.toLowerCase();
    for (final d in _providerFamilies) {
      if (_isUnder(host, d)) return true;
    }
    // google.co.in, google.de, …
    return RegExp(r'(^|\.)google\.[a-z]{2,3}(\.[a-z]{2})?$').hasMatch(host);
  }

  /// The web view's own user agent, made to read as the same Chrome: without
  /// "; wv" and the "Version/4.0" token that only web views send.
  static String browserUserAgent(String webViewAgent) => webViewAgent
      .replaceAll(RegExp(r';\s*wv\)'), ')')
      .replaceAll(RegExp(r'\s*Version/\d+(\.\d+)*'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  /// Added to iOS web views' own agent, which leaves out "Safari".
  static const String iosAgentSuffix = 'Version/17.0 Safari/604.1';

  static const List<String> _providerFamilies = [
    'google.com',
    'youtube.com',
    'gstatic.com',
    'googleusercontent.com',
    'apple.com',
    'icloud.com',
    'facebook.com',
    'fb.com',
    'microsoftonline.com',
    'live.com',
    'microsoft.com',
    'msauth.net',
    'msftauth.net',
  ];

  static bool _isGoogleAccounts(String host) =>
      host == 'accounts.youtube.com' ||
      RegExp(r'^accounts\.google\.[a-z]{2,3}(\.[a-z]{2})?$').hasMatch(host);

  /// Firebase's sign-in hand-off page, used by many sites' Google buttons.
  static bool _isFirebaseHandler(String host, String path) =>
      (host.endsWith('.firebaseapp.com') || host.endsWith('.web.app')) &&
      path.startsWith('/__/auth/');

  static bool _isUnder(String host, String domain) =>
      host == domain || host.endsWith('.$domain');
}
