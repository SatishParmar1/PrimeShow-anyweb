import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/push/push_api.dart';
import 'package:prime/services/push/push_models.dart';

/// HttpPushApi against a real local HTTP server.
///
/// The server is plain http, so the https-only redirect hop (Apps Script's
/// 302 to googleusercontent.com) is checked here only for its refusal of
/// plain-http targets; following an https redirect needs the real endpoint.
void main() {
  late HttpServer server;
  late Uri endpoint;
  late Future<void> Function(HttpRequest request) handle;
  final received = <({String method, String? type, String body})>[];

  const request = TokenSyncRequest(
    action: SyncAction.register,
    idToken: 'id-token',
    installationId: '3f1c9a52-1b7e-4c3d-9f8a-2d6e5b4a7c10',
    platform: 'android',
    fcmToken: 'fcm-token',
    appVersion: '1.0.0',
    buildNumber: '7',
    permission: PushPermission.granted,
  );

  setUp(() async {
    received.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    endpoint = Uri.parse('http://127.0.0.1:${server.port}/exec');
    server.listen((r) async {
      received.add((
        method: r.method,
        type: r.headers.contentType?.mimeType,
        body: await utf8.decodeStream(r),
      ));
      await handle(r);
    });
  });

  tearDown(() => server.close(force: true));

  Future<void> reply(HttpRequest r, int status, String body) async {
    r.response.statusCode = status;
    r.response.write(body);
    await r.response.close();
  }

  HttpPushApi api() =>
      HttpPushApi(endpoint, timeout: const Duration(seconds: 5));

  test('POSTs the request as JSON and reads the JSON answer', () async {
    handle = (r) => reply(
      r,
      200,
      '{"success":true,"code":"ok","message":"Token synchronized"}',
    );
    final response = await api().send(request);
    expect(response.success, isTrue);
    expect(response.message, 'Token synchronized');

    expect(received.single.method, 'POST');
    expect(received.single.type, 'application/json');
    expect(jsonDecode(received.single.body), request.toJson());
  });

  test('a refusal comes back as a response, not an exception', () async {
    handle = (r) => reply(
      r,
      200,
      '{"success":false,"code":"rate_limited","message":"Too many requests",'
      '"retryable":true}',
    );
    final response = await api().send(request);
    expect(response.success, isFalse);
    expect(response.retryable, isTrue);
  });

  test('refuses to follow a redirect to plain http', () async {
    handle = (r) async {
      r.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/echo');
      await r.response.close();
    };
    await expectLater(
      api().send(request),
      throwsA(
        isA<PushApiException>()
            .having((e) => e.message, 'message', 'insecure redirect')
            .having((e) => e.retryable, 'retryable', isFalse),
      ),
    );
    expect(received, hasLength(1)); // the hop was not made
  });

  test('a redirect without a Location is an error', () async {
    handle = (r) async {
      r.response.statusCode = HttpStatus.found;
      await r.response.close();
    };
    await expectLater(api().send(request), throwsA(isA<PushApiException>()));
  });

  test('5xx and 429 are retryable; other statuses are not', () async {
    for (final (status, retryable) in [
      (500, true),
      (503, true),
      (429, true),
      (404, false),
      (403, false),
    ]) {
      handle = (r) => reply(r, status, 'nope');
      await expectLater(
        api().send(request),
        throwsA(
          isA<PushApiException>().having(
            (e) => e.retryable,
            'retryable',
            retryable,
          ),
        ),
        reason: '$status',
      );
    }
  });

  test('an HTML page instead of JSON is a retryable error', () async {
    handle = (r) => reply(r, 200, '<html>Service unavailable</html>');
    await expectLater(
      api().send(request),
      throwsA(
        isA<PushApiException>().having((e) => e.retryable, 'retryable', true),
      ),
    );
  });

  test('a huge body is not read', () async {
    handle = (r) => reply(r, 200, 'x' * (64 * 1024));
    await expectLater(
      api().send(request),
      throwsA(
        isA<PushApiException>().having(
          (e) => e.message,
          'message',
          'response too large',
        ),
      ),
    );
  });

  test('no server is a retryable network error', () async {
    await server.close(force: true);
    await expectLater(
      api().send(request),
      throwsA(
        isA<PushApiException>().having((e) => e.retryable, 'retryable', true),
      ),
    );
  });

  test('a server that never answers times out', () async {
    handle = (r) => Completer<void>().future; // never replies
    final slow = HttpPushApi(
      endpoint,
      timeout: const Duration(milliseconds: 300),
    );
    await expectLater(
      slow.send(request),
      throwsA(
        isA<PushApiException>().having((e) => e.message, 'message', 'timeout'),
      ),
    );
  });
}
