import 'dart:async';

import 'package:prime/services/push/push_api.dart';
import 'package:prime/services/push/push_models.dart';
import 'package:prime/services/push/push_platform.dart';

/// A [PushPlatform] with no Firebase: every answer is a field the test sets.
class FakePlatform implements PushPlatform {
  String? token = 'fcm-token-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  String? uid = 'user-1';
  PushPermission permission = PushPermission.granted;
  PushPermission answerToPrompt = PushPermission.granted;
  bool apns = true;
  String version = '1.0.0';
  String build = '7';
  Object? getTokenError;

  int deleteCalls = 0;
  int promptCalls = 0;
  final List<bool> idTokenCalls = [];

  final StreamController<String> refresh = StreamController.broadcast();
  final StreamController<String?> users = StreamController.broadcast();

  @override
  String platformName = 'android';

  @override
  Future<String?> getToken() async {
    final error = getTokenError;
    if (error != null) throw error;
    return token;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Future<void> deleteToken() async {
    // Like Firebase: the next getToken makes a new token.
    deleteCalls++;
    token = 'fcm-token-new-$deleteCalls-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  }

  @override
  Future<PushPermission> permissionStatus() async => permission;

  @override
  Future<PushPermission> requestPermission() async {
    promptCalls++;
    permission = answerToPrompt;
    return answerToPrompt;
  }

  @override
  Future<bool> apnsReady() async => apns;

  @override
  Future<String?> ensureUser() async => uid;

  /// ID tokens name their user and how many were issued, so a test can tell
  /// a refreshed token from the first one.
  @override
  Future<String?> idToken({bool forceRefresh = false}) async {
    idTokenCalls.add(forceRefresh);
    return uid == null ? null : 'id-$uid-${idTokenCalls.length}';
  }

  @override
  Stream<String?> get userChanges => users.stream;

  @override
  Future<({String version, String build})> appVersion() async =>
      (version: version, build: build);

  Future<void> close() async {
    await refresh.close();
    await users.close();
  }
}

/// A [PushApi] that records every request and answers with [handler].
class FakeApi implements PushApi {
  FakeApi([this.handler]);

  /// Answers a request; the default accepts everything.
  FutureOr<TokenSyncResponse> Function(Map<String, Object?> json)? handler;

  final List<Map<String, Object?>> requests = [];

  /// When set, every request waits for it, so a test can hold one open.
  Completer<void>? gate;

  List<String> get actions => [for (final r in requests) r['action'] as String];

  @override
  Future<TokenSyncResponse> send(TokenSyncRequest request) async {
    final json = request.toJson();
    requests.add(json);
    final wait = gate;
    if (wait != null) await wait.future;
    final answer = handler;
    if (answer == null) return ok();
    return answer(json);
  }

  static TokenSyncResponse ok() => const TokenSyncResponse(
    success: true,
    code: 'ok',
    message: 'Token synchronized',
  );

  static TokenSyncResponse refuse(String code, {bool retryable = false}) =>
      TokenSyncResponse(
        success: false,
        code: code,
        message: code,
        retryable: retryable,
      );
}

/// Lets queued microtasks and zero-length timers run.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
