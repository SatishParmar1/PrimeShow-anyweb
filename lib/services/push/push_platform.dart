// firebase_messaging 17 deprecates the token calls in favour of its new
// Firebase Installation ID (FID) "direct-send" registration. The token API
// still works and is what the HTTP v1 `message.token` target takes, which the
// Apps Script sends to. Moving to FID targets is a separate change.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'push_models.dart';

/// Everything the token sync needs from Firebase and the OS, behind one
/// interface so the sync logic can be tested without plugins.
abstract class PushPlatform {
  /// `android` or `ios`.
  String get platformName;

  /// The FCM registration token, or null when it isn't available yet.
  Future<String?> getToken();

  Stream<String> get onTokenRefresh;

  /// Invalidates the current FCM token (opt-out, sign-out).
  Future<void> deleteToken();

  Future<PushPermission> permissionStatus();

  /// Shows the system prompt where the OS has one (Android 13+, iOS).
  Future<PushPermission> requestPermission();

  /// iOS needs the APNs token before FCM calls work. Always true elsewhere.
  Future<bool> apnsReady();

  /// The Firebase user ID, signing in anonymously first when no one is
  /// signed in. Null when no user could be signed in.
  Future<String?> ensureUser();

  /// A Firebase ID token for the current user.
  Future<String?> idToken({bool forceRefresh = false});

  /// Emits the user ID whenever the signed-in user changes (null: signed out).
  Stream<String?> get userChanges;

  Future<({String version, String build})> appVersion();
}

/// [PushPlatform] backed by firebase_messaging, firebase_auth and
/// package_info_plus. Call only after Firebase.initializeApp succeeded.
class FirebasePushPlatform implements PushPlatform {
  FirebasePushPlatform({FirebaseMessaging? messaging, FirebaseAuth? auth})
    : _messaging = messaging ?? FirebaseMessaging.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseMessaging _messaging;
  final FirebaseAuth _auth;

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  String get platformName => _isIos ? 'ios' : 'android';

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Future<PushPermission> permissionStatus() async =>
      _map((await _messaging.getNotificationSettings()).authorizationStatus);

  @override
  Future<PushPermission> requestPermission() async =>
      _map((await _messaging.requestPermission()).authorizationStatus);

  static PushPermission _map(AuthorizationStatus s) => switch (s) {
    AuthorizationStatus.authorized => PushPermission.granted,
    AuthorizationStatus.provisional => PushPermission.provisional,
    AuthorizationStatus.denied ||
    AuthorizationStatus.deniedPermanently => PushPermission.denied,
    AuthorizationStatus.notDetermined => PushPermission.notDetermined,
  };

  @override
  Future<bool> apnsReady() async {
    if (!_isIos) return true;
    return (await _messaging.getAPNSToken()) != null;
  }

  @override
  Future<String?> ensureUser() async {
    final current = _auth.currentUser;
    if (current != null) return current.uid;
    final cred = await _auth.signInAnonymously();
    return cred.user?.uid;
  }

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);

  @override
  Stream<String?> get userChanges =>
      _auth.authStateChanges().map((u) => u?.uid).distinct();

  @override
  Future<({String version, String build})> appVersion() async {
    final info = await PackageInfo.fromPlatform();
    return (version: info.version, build: info.buildNumber);
  }
}
