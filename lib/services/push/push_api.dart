import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'push_models.dart';

/// Talks to the token registration endpoint.
abstract class PushApi {
  /// Sends [request]. Throws [PushApiException] when the server can't be
  /// reached or answers with something that isn't the expected JSON.
  Future<TokenSyncResponse> send(TokenSyncRequest request);
}

/// The request didn't get a usable answer (offline, timeout, HTTP error).
class PushApiException implements Exception {
  const PushApiException(this.message, {this.retryable = true});
  final String message;
  final bool retryable;

  @override
  String toString() => 'PushApiException($message)';
}

/// [PushApi] over HTTPS to a Google Apps Script web app.
///
/// Apps Script runs `doPost` on the POST and answers with a 302 to a
/// script.googleusercontent.com URL that serves the result, which has to be
/// fetched with GET. dart:io does not follow redirects of a POST by itself,
/// so they are followed here.
class HttpPushApi implements PushApi {
  HttpPushApi(
    this.endpoint, {
    HttpClient Function()? clientFactory,
    this.timeout = const Duration(seconds: 20),
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  final Uri endpoint;
  final Duration timeout;
  final HttpClient Function() _clientFactory;

  static const int _maxRedirects = 4;

  /// Bodies larger than this are not read (the endpoint's answers are tiny).
  static const int _maxBody = 16 * 1024;

  @override
  Future<TokenSyncResponse> send(TokenSyncRequest request) async {
    final client = _clientFactory()..connectionTimeout = timeout;
    try {
      return await _send(client, request).timeout(timeout);
    } on TimeoutException {
      throw const PushApiException('timeout');
    } on SocketException catch (e) {
      throw PushApiException('network: ${e.osError?.message ?? e.message}');
    } on HandshakeException {
      throw const PushApiException('tls handshake failed');
    } on HttpException catch (e) {
      throw PushApiException('http: ${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  Future<TokenSyncResponse> _send(
    HttpClient client,
    TokenSyncRequest request,
  ) async {
    final body = utf8.encode(jsonEncode(request.toJson()));
    final post = await client.postUrl(endpoint);
    post.followRedirects = false;
    post.headers.contentType = ContentType.json;
    post.contentLength = body.length;
    post.add(body);
    var response = await post.close();

    var hops = 0;
    var current = endpoint;
    while (response.isRedirect || _isRedirectCode(response.statusCode)) {
      await response.drain<void>();
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || ++hops > _maxRedirects) {
        throw const PushApiException('bad redirect');
      }
      final next = current.resolve(location);
      if (next.scheme != 'https') {
        throw const PushApiException('insecure redirect', retryable: false);
      }
      current = next;
      final get = await client.getUrl(next);
      get.followRedirects = false;
      response = await get.close();
    }

    final status = response.statusCode;
    final text = await _readBody(response);
    if (status == 429 || status >= 500) {
      throw PushApiException('http $status');
    }
    if (status != 200) {
      throw PushApiException('http $status', retryable: status == 408);
    }
    Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const PushApiException('response is not JSON');
    }
    return TokenSyncResponse.fromJson(json);
  }

  static bool _isRedirectCode(int code) =>
      code == 301 || code == 302 || code == 303 || code == 307 || code == 308;

  static Future<String> _readBody(HttpClientResponse response) async {
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBody) {
        throw const PushApiException('response too large');
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
}
