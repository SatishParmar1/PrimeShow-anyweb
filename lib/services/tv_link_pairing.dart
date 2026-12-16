import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Receives one URL from a phone on the same network. The short-lived token
/// stays in the QR's fragment until the phone explicitly submits a URL.
final class TvLinkPairing {
  TvLinkPairing._(this._server, this._token, Duration lifetime) {
    _server.listen(_handleRequest);
    _expiry = Timer(lifetime, () => unawaited(close()));
  }

  static const _maxLinkBytes = 4096;
  final HttpServer _server;
  final String _token;
  final _result = Completer<String?>();
  late final Timer _expiry;
  Future<void>? _closing;
  bool _accepted = false;

  Future<String?> get result => _result.future;

  Uri get address => Uri(
    scheme: 'http',
    host: _server.address.address,
    port: _server.port,
    fragment: _token,
  );

  /// Binds to the chosen interface only. The listener is absent until the
  /// user opens the pairing dialog on the TV.
  static Future<TvLinkPairing> start({
    InternetAddress? address,
    Duration lifetime = const Duration(minutes: 5),
  }) async {
    final localAddress = address ?? await _findLanAddress();
    final random = Random.secure();
    final token = base64Url
        .encode(List<int>.generate(24, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    final server = await HttpServer.bind(localAddress, 0);
    server.idleTimeout = const Duration(seconds: 10);
    return TvLinkPairing._(server, token, lifetime);
  }

  static Future<InternetAddress> _findLanAddress() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        if (_isPrivateIpv4(address)) {
          return address;
        }
      }
    }
    throw const SocketException('No local IPv4 network is available');
  }

  static bool _isPrivateIpv4(InternetAddress address) {
    if (address.type != InternetAddressType.IPv4) return false;
    final bytes = address.rawAddress;
    return bytes[0] == 10 ||
        (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) ||
        (bytes[0] == 192 && bytes[1] == 168);
  }

  /// The TV QR must point to a private address and carry a one-time token.
  static Uri? parsePairingCode(String value) {
    if (value.length > 256) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'http' ||
        uri.authority.contains('@') ||
        !uri.hasPort ||
        uri.port < 1024 ||
        uri.port > 65535 ||
        uri.hasQuery ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        !RegExp(r'^[A-Za-z0-9_-]{32}$').hasMatch(uri.fragment)) {
      return null;
    }
    final address = InternetAddress.tryParse(uri.host);
    return address != null &&
            address.address == uri.host &&
            _isPrivateIpv4(address)
        ? uri
        : null;
  }

  static Future<void> send(String pairingCode, String website) async {
    final receiver = parsePairingCode(pairingCode);
    final page = parseWebsite(website);
    if (receiver == null || page == null) {
      throw const FormatException('Invalid TV code or page address.');
    }
    final target = Uri(
      scheme: 'http',
      host: receiver.host,
      port: receiver.port,
      path: '/send',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..findProxy = (_) => 'DIRECT';
    try {
      final request = await client
          .postUrl(target)
          .timeout(const Duration(seconds: 5));
      final bytes = utf8.encode(page.toString());
      request
        ..followRedirects = false
        ..contentLength = bytes.length;
      request.headers
        ..contentType = ContentType.text
        ..set('origin', target.origin)
        ..set('x-linkbank-pairing', receiver.fragment);
      request.add(bytes);
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      if (response.statusCode != HttpStatus.noContent) {
        throw const HttpException('The TV did not accept this pairing code.');
      }
    } finally {
      client.close(force: true);
    }
  }

  static Uri? parseWebsite(String value) {
    final input = value.trim();
    if (input.isEmpty ||
        utf8.encode(input).length > _maxLinkBytes ||
        RegExp(r'[\x00-\x20\x7f\\]').hasMatch(input)) {
      return null;
    }
    final uri = Uri.tryParse(input);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.authority.contains('@')) {
      return null;
    }
    return uri;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    response.persistentConnection = false;
    response.headers
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set('referrer-policy', 'no-referrer')
      ..set('x-content-type-options', 'nosniff')
      ..set('x-frame-options', 'DENY');

    try {
      final host = '${_server.address.address}:${_server.port}';
      if (request.headers.value(HttpHeaders.hostHeader) != host) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      if (request.method == 'GET' && request.uri.path == '/') {
        response
          ..headers.contentType = ContentType.html
          ..headers.set(
            'content-security-policy',
            "default-src 'none'; script-src 'unsafe-inline'; "
                "style-src 'unsafe-inline'; connect-src 'self'; "
                "frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
          )
          ..write(_phonePage);
        return;
      }
      if (request.method != 'POST' || request.uri.path != '/send') {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      if (request.headers.value('x-linkbank-pairing') != _token ||
          request.headers.value('origin') != 'http://$host') {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      if (_accepted || _closing != null) {
        response.statusCode = HttpStatus.gone;
        return;
      }
      if (request.contentLength < 0 || request.contentLength > _maxLinkBytes) {
        response.statusCode = HttpStatus.requestEntityTooLarge;
        return;
      }
      final body = await utf8.decoder
          .bind(request)
          .join()
          .timeout(const Duration(seconds: 5));
      final url = parseWebsite(body);
      if (url == null) {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      if (_accepted || _closing != null) {
        response.statusCode = HttpStatus.gone;
        return;
      }
      _accepted = true;
      response.statusCode = HttpStatus.noContent;
      await response.close();
      if (!_result.isCompleted) _result.complete(url.toString());
      unawaited(close());
      return;
    } on TimeoutException {
      response.statusCode = HttpStatus.requestTimeout;
    } on FormatException {
      response.statusCode = HttpStatus.badRequest;
    } on IOException {
      // The phone may disconnect or the TV may close the listener first.
    } finally {
      try {
        await response.close();
      } on IOException {
        // There is no client left to notify.
      }
    }
  }

  Future<void> close() {
    _expiry.cancel();
    if (!_result.isCompleted) _result.complete(null);
    return _closing ??= _server.close(force: true).then<void>((_) {});
  }

  static const _phonePage = r'''
<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Send to LinkBank</title>
<style>
  body {font: 1rem system-ui; max-width: 28rem; margin: 3rem auto; padding: 0 1rem; color: #26162d}
  input, button {box-sizing: border-box; display: block; width: 100%; font: inherit;
    padding: .75rem; margin: .5rem 0 1rem; border-radius: .5rem}
  input {border: 1px solid #736477}
  button {border: 0; background: #451e55; color: white}
  button:disabled {opacity: .55}
</style>
<main>
  <h1>Send a link to LinkBank</h1>
  <p>Use this on a Wi-Fi network you trust. Confirm the link on your TV.</p>
  <form id="send">
    <label for="website">Website address</label>
    <input id="website" type="url" required placeholder="https://example.com" maxlength="4096"
      autocomplete="off" autocapitalize="none">
    <button id="submit">Send to TV</button>
  </form>
  <p role="status" id="status"></p>
</main>
<script>
  const token = location.hash.slice(1);
  history.replaceState(null, '', '/');
  const form = document.querySelector('#send');
  const button = document.querySelector('#submit');
  const status = document.querySelector('#status');
  if (!/^[A-Za-z0-9_-]{32}$/.test(token)) {
    button.disabled = true;
    status.textContent = 'Scan a fresh QR code from LinkBank to connect.';
  }
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    button.disabled = true;
    try {
      const response = await fetch('/send', {
        method: 'POST',
        headers: {'X-LinkBank-Pairing': token},
        body: document.querySelector('#website').value.trim(),
      });
      if (!response.ok) {
        status.textContent = response.status === 400
          ? 'Enter a valid HTTP or HTTPS address.'
          : 'This pairing is no longer available. Scan a fresh code.';
        button.disabled = response.status !== 400;
        return;
      }
      form.hidden = true;
      status.textContent = 'Link sent. Check your TV to open it.';
    } catch (_) {
      status.textContent = 'Could not reach LinkBank. Check that the TV and phone are on the same network.';
      button.disabled = false;
    }
  });
</script>
</html>
''';
}
