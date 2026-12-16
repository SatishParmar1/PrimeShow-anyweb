import 'package:flutter_test/flutter_test.dart';
import 'package:prime/utils/sign_in.dart';

void main() {
  group('SignIn.isStart', () {
    bool start(String url) => SignIn.isStart(Uri.parse(url));

    test(
      'Google, Apple, Microsoft, Facebook, Firebase pages start a sign-in',
      () {
        expect(
          start('https://accounts.google.com/o/oauth2/v2/auth?client_id=x'),
          isTrue,
        );
        expect(
          start('https://accounts.google.com/gsi/select?client_id=x'),
          isTrue,
        );
        expect(start('https://accounts.google.co.in/ServiceLogin'), isTrue);
        expect(start('https://appleid.apple.com/auth/authorize'), isTrue);
        expect(
          start('https://login.microsoftonline.com/common/oauth2'),
          isTrue,
        );
        expect(
          start('https://www.facebook.com/v18.0/dialog/oauth?x=1'),
          isTrue,
        );
        expect(
          start('https://my-app.firebaseapp.com/__/auth/handler?apiKey=x'),
          isTrue,
        );
      },
    );

    test('ordinary pages do not', () {
      expect(start('https://net11.cc/login'), isFalse);
      expect(start('https://www.google.com/search?q=x'), isFalse);
      expect(start('https://www.facebook.com/somepage'), isFalse);
      expect(start('https://my-app.firebaseapp.com/'), isFalse);
      expect(start('https://googlesyndication.com/ad'), isFalse);
      expect(start('intent://accounts.google.com#Intent;end'), isFalse);
    });
  });

  test('provider pages keep the sheet open; the site ends it', () {
    bool provider(String url) => SignIn.isProviderPage(Uri.parse(url));
    expect(provider('https://accounts.youtube.com/accounts/SetSID'), isTrue);
    expect(provider('https://myaccount.google.com/'), isTrue);
    expect(provider('https://www.google.co.in/'), isTrue);
    expect(provider('https://ssl.gstatic.com/x.js'), isTrue);
    expect(provider('https://net11.cc/auth/google/callback?code=1'), isFalse);
    expect(provider('https://api.net11.cc/'), isFalse);
  });

  test('the browser agent drops what marks a web view', () {
    const webView =
        'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A.230805.001; wv) '
        'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
        'Chrome/120.0.6099.230 Mobile Safari/537.36';
    expect(
      SignIn.browserUserAgent(webView),
      'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A.230805.001) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/120.0.6099.230 Mobile Safari/537.36',
    );
  });
}
