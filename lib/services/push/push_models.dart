/// Data sent to and received from the token registration endpoint
/// (google_apps_script/, `doPost`). Only these fields leave the device:
/// installation ID, FCM token, platform, app version, build number and
/// notification permission, plus the Firebase ID token that proves who is
/// asking. The user ID is never sent as a field: the server reads it from the
/// verified ID token.
library;

/// Notification permission as the server stores it.
enum PushPermission {
  granted('granted'),
  denied('denied'),
  notDetermined('not_determined'),
  provisional('provisional');

  const PushPermission(this.wire);

  /// The value written to the sheet.
  final String wire;

  bool get allowsAlerts =>
      this == PushPermission.granted || this == PushPermission.provisional;
}

/// What a request asks the endpoint to do.
enum SyncAction {
  /// Create or update this installation's row (also refreshes Last Active).
  register('register'),

  /// Mark this installation's row inactive (opt-out, sign-out).
  deactivate('deactivate');

  const SyncAction(this.wire);
  final String wire;
}

/// One request to the endpoint. Bump [schemaVersion] when fields change.
class TokenSyncRequest {
  const TokenSyncRequest({
    required this.action,
    required this.idToken,
    required this.installationId,
    required this.platform,
    this.fcmToken,
    this.appVersion,
    this.buildNumber,
    this.permission,
  });

  static const int schemaVersion = 1;

  final SyncAction action;

  /// Firebase ID token of the signed-in (or anonymous) user.
  final String idToken;
  final String installationId;

  /// `android` or `ios`.
  final String platform;
  final String? fcmToken;
  final String? appVersion;
  final String? buildNumber;
  final PushPermission? permission;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'action': action.wire,
    'idToken': idToken,
    'installationId': installationId,
    'platform': platform,
    if (fcmToken != null) 'fcmToken': fcmToken,
    if (appVersion != null) 'appVersion': appVersion,
    if (buildNumber != null) 'buildNumber': buildNumber,
    if (permission != null) 'notificationPermission': permission!.wire,
  };
}

/// The endpoint's answer, e.g. `{"success":true,"message":"Token synchronized"}`.
class TokenSyncResponse {
  const TokenSyncResponse({
    required this.success,
    required this.message,
    this.code,
    this.retryable = false,
  });

  /// Reads the JSON body; anything unexpected becomes a retryable failure
  /// (Apps Script answers with an HTML page when it is overloaded).
  factory TokenSyncResponse.fromJson(Object? json) {
    if (json is! Map) {
      return const TokenSyncResponse(
        success: false,
        message: 'Unexpected response',
        code: 'bad_response',
        retryable: true,
      );
    }
    final success = json['success'] == true;
    final code = json['code'] is String ? json['code'] as String : null;
    return TokenSyncResponse(
      success: success,
      message: json['message'] is String ? json['message'] as String : '',
      code: code,
      retryable:
          !success && (json['retryable'] == true || _retryCodes.contains(code)),
    );
  }

  /// Server codes worth trying again later.
  static const Set<String> _retryCodes = {
    'rate_limited',
    'busy',
    'server_error',
  };

  final bool success;
  final String message;

  /// Machine-readable reason: `ok`, `invalid_request`, `unauthorized`,
  /// `installation_conflict`, `rate_limited`, `busy`, `server_error`, …
  final String? code;
  final bool retryable;

  /// The ID token was rejected (expired or revoked): refresh it once.
  bool get isUnauthorized => code == 'unauthorized';
}

/// What the device last told the server, so an unchanged token is not sent
/// again on every launch.
class SyncSnapshot {
  const SyncSnapshot({
    required this.fcmToken,
    required this.uid,
    required this.permission,
    required this.appVersion,
    required this.buildNumber,
    required this.syncedAt,
  });

  final String fcmToken;
  final String uid;
  final PushPermission permission;
  final String appVersion;
  final String buildNumber;
  final DateTime syncedAt;

  /// Same registration as [other], ignoring when it was sent.
  bool sameAs(SyncSnapshot other) =>
      fcmToken == other.fcmToken &&
      uid == other.uid &&
      permission == other.permission &&
      appVersion == other.appVersion &&
      buildNumber == other.buildNumber;

  Map<String, Object?> toJson() => {
    't': fcmToken,
    'u': uid,
    'p': permission.wire,
    'v': appVersion,
    'b': buildNumber,
    'at': syncedAt.millisecondsSinceEpoch,
  };

  static SyncSnapshot? fromJson(Object? json) {
    if (json is! Map) return null;
    final t = json['t'], u = json['u'], p = json['p'];
    final v = json['v'], b = json['b'], at = json['at'];
    if (t is! String || u is! String || p is! String) return null;
    if (v is! String || b is! String || at is! int) return null;
    final permission = PushPermission.values.where((e) => e.wire == p);
    if (permission.isEmpty) return null;
    return SyncSnapshot(
      fcmToken: t,
      uid: u,
      permission: permission.first,
      appVersion: v,
      buildNumber: b,
      syncedAt: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Shortens a token for logs: never print a whole FCM or ID token.
String redactToken(String? token) {
  if (token == null || token.isEmpty) return '<none>';
  if (token.length <= 8) return '<${token.length} chars>';
  return '${token.substring(0, 6)}…<${token.length} chars>';
}
