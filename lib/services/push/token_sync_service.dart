import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'push_api.dart';
import 'push_models.dart';
import 'push_platform.dart';
import 'push_store.dart';

/// How a sync attempt ended.
enum SyncResult {
  /// The server stored the registration.
  synced,

  /// Nothing changed since the last sync and the heartbeat isn't due.
  upToDate,

  /// Not attempted (opted out, stopped).
  skipped,

  /// Failed; another attempt is scheduled with backoff.
  retryScheduled,

  /// Failed in a way retrying won't fix; waits for the next trigger
  /// (next launch, token refresh, sign-in).
  failed,
}

/// Keeps this installation's FCM token registered with the endpoint.
///
/// * Sends only when something changed (token, user, permission, app
///   version) or the heartbeat is due, so a normal launch costs no request.
/// * Joins concurrent triggers into one request.
/// * Retries network and server errors with exponential backoff and jitter,
///   and right away when the device comes back online.
/// * Never throws: every failure is caught and logged without the token.
class TokenSyncService {
  TokenSyncService({
    required PushPlatform platform,
    required PushApi api,
    required PushStore store,
    Stream<bool>? onlineChanges,
    DateTime Function()? clock,
    this.heartbeat = const Duration(hours: 24),
    this.heartbeatCheck = const Duration(hours: 1),
    this.retryBase = const Duration(seconds: 5),
    this.retryMax = const Duration(minutes: 30),
    this.maxAttempts = 8,
    Random? random,
    void Function(String message)? log,
  }) : _platform = platform,
       _api = api,
       _store = store,
       _onlineChanges = onlineChanges,
       _clock = clock ?? DateTime.now,
       _random = random ?? Random(),
       _log = log ?? _debugLog;

  final PushPlatform _platform;
  final PushApi _api;
  final PushStore _store;
  final Stream<bool>? _onlineChanges;
  final DateTime Function() _clock;
  final Random _random;
  final void Function(String) _log;

  /// Last Active is refreshed at least this often while the app is used.
  final Duration heartbeat;

  /// How often a running app checks whether the heartbeat is due.
  final Duration heartbeatCheck;
  final Duration retryBase;
  final Duration retryMax;

  /// Failed attempts in a row before waiting for the next trigger.
  final int maxAttempts;

  bool _started = false;
  bool _disposed = false;
  bool _optedOut = false;
  Future<SyncResult>? _inFlight;
  bool _runAgain = false;
  Timer? _retryTimer;
  Timer? _heartbeatTimer;
  int _attempt = 0;
  final List<StreamSubscription<Object?>> _subs = [];

  static void _debugLog(String m) {
    if (kDebugMode) debugPrint('Push: $m');
  }

  bool get optedOut => _optedOut;

  @visibleForTesting
  bool get retryPending => _retryTimer?.isActive ?? false;

  @visibleForTesting
  int get attempt => _attempt;

  /// Starts listening and syncs once in the background. Safe to call more
  /// than once; returns quickly and never throws.
  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    try {
      _optedOut = await _store.optedOut();
    } catch (e) {
      _log('could not read opt-out ($e)');
    }
    _listen(_platform.onTokenRefresh, (String token) {
      _log('token refreshed ${redactToken(token)}');
      unawaited(sync(reason: 'token refresh'));
    });
    _listen(_platform.userChanges, (String? uid) {
      if (uid != null) unawaited(sync(reason: 'user changed'));
    });
    final online = _onlineChanges;
    if (online != null) {
      _listen(online, (bool isOnline) {
        if (isOnline && retryPending) {
          _retryTimer?.cancel();
          _retryTimer = null;
          _attempt = 0;
          unawaited(sync(reason: 'back online'));
        }
      });
    }
    _heartbeatTimer = Timer.periodic(
      heartbeatCheck,
      (_) => unawaited(sync(reason: 'heartbeat check')),
    );
    if (_optedOut) {
      if (await _safe(_store.pendingDeactivate, false)) {
        unawaited(_deactivate(deleteToken: false));
      }
      return;
    }
    unawaited(sync(reason: 'start'));
  }

  void _listen<T>(Stream<T> stream, void Function(T) onData) {
    try {
      _subs.add(
        stream.listen(onData, onError: (Object e) => _log('stream error ($e)')),
      );
    } catch (e) {
      _log('could not listen ($e)');
    }
  }

  /// Registers the current token if anything changed or the heartbeat is
  /// due ([force] sends even when nothing changed). Concurrent calls share
  /// one request.
  Future<SyncResult> sync({bool force = false, String reason = ''}) {
    if (_disposed) return Future.value(SyncResult.skipped);
    final running = _inFlight;
    if (running != null) {
      if (force) _runAgain = true;
      return running;
    }
    final future = _guard(() => _syncOnce(force: force, reason: reason));
    _inFlight = future;
    unawaited(
      future.whenComplete(() {
        _inFlight = null;
        if (_runAgain && !_disposed) {
          _runAgain = false;
          unawaited(sync(force: true, reason: 'queued'));
        }
      }),
    );
    return future;
  }

  Future<SyncResult> _guard(Future<SyncResult> Function() body) async {
    try {
      return await body();
    } on PushApiException catch (e) {
      _log('request failed: ${e.message}');
      return e.retryable ? _scheduleRetry(e.message) : SyncResult.failed;
    } catch (e) {
      // Firebase errors (no network for sign-in, SERVICE_NOT_AVAILABLE for
      // getToken, …) are usually temporary.
      _log('sync error (${e.runtimeType})');
      return _scheduleRetry('${e.runtimeType}');
    }
  }

  Future<SyncResult> _syncOnce({
    required bool force,
    required String reason,
    bool conflictRetried = false,
  }) async {
    if (_optedOut || _disposed) return SyncResult.skipped;
    if (!await _platform.apnsReady()) return _scheduleRetry('APNs not ready');

    final uid = await _platform.ensureUser();
    if (uid == null) return _scheduleRetry('no Firebase user');
    final token = await _platform.getToken();
    if (token == null || token.isEmpty) return _scheduleRetry('no FCM token');
    final permission = await _platform.permissionStatus();
    final version = await _platform.appVersion();

    final now = _clock();
    final current = SyncSnapshot(
      fcmToken: token,
      uid: uid,
      permission: permission,
      appVersion: version.version,
      buildNumber: version.build,
      syncedAt: now,
    );
    final last = await _store.lastSync();
    if (!force && last != null && last.sameAs(current)) {
      final age = now.difference(last.syncedAt);
      if (!age.isNegative && age < heartbeat) {
        _resetRetry();
        return SyncResult.upToDate;
      }
    }

    final installationId = await _store.installationId();
    _log(
      'register ($reason) ${redactToken(token)} '
      '${_platform.platformName} $permission',
    );
    final response = await _sendAuthorized(
      (idToken) => TokenSyncRequest(
        action: SyncAction.register,
        idToken: idToken,
        installationId: installationId,
        platform: _platform.platformName,
        fcmToken: token,
        appVersion: version.version,
        buildNumber: version.build,
        permission: permission,
      ),
    );
    if (response == null) return _scheduleRetry('no ID token');

    if (response.success) {
      await _store.saveSync(current);
      // A newer registration replaces any deactivation still waiting.
      await _store.setPendingDeactivate(false);
      _resetRetry();
      return SyncResult.synced;
    }
    _log('server refused: ${response.code} ${response.message}');
    if (response.code == 'installation_conflict' && !conflictRetried) {
      // The ID belongs to another user's row that this device can't prove
      // it owns: start over with a fresh installation ID.
      await _store.resetInstallationId();
      return _syncOnce(force: true, reason: reason, conflictRetried: true);
    }
    if (response.retryable) return _scheduleRetry(response.code ?? 'retry');
    return SyncResult.failed;
  }

  /// Sends a request built with a fresh ID token; when the server says the
  /// token is invalid, refreshes it once and tries again. Null: no token.
  Future<TokenSyncResponse?> _sendAuthorized(
    TokenSyncRequest Function(String idToken) build,
  ) async {
    final idToken = await _platform.idToken();
    if (idToken == null) return null;
    final first = await _api.send(build(idToken));
    if (!first.isUnauthorized) return first;
    final fresh = await _platform.idToken(forceRefresh: true);
    if (fresh == null) return null;
    return _api.send(build(fresh));
  }

  SyncResult _scheduleRetry(String why) {
    if (_disposed) return SyncResult.skipped;
    _attempt++;
    if (_attempt > maxAttempts) {
      _log('giving up after $maxAttempts attempts ($why)');
      _attempt = 0;
      return SyncResult.failed;
    }
    final delay = retryDelay(_attempt);
    _log('retry #$_attempt in ${delay.inSeconds}s ($why)');
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(sync(reason: 'retry'));
    });
    return SyncResult.retryScheduled;
  }

  /// Exponential backoff with jitter: base × 2^(n-1), capped at [retryMax],
  /// then scaled by a random 50–100 %.
  @visibleForTesting
  Duration retryDelay(int attempt) {
    final exp = retryBase.inMilliseconds * pow(2, attempt - 1);
    final capped = min(exp.toDouble(), retryMax.inMilliseconds.toDouble());
    final jittered = capped * (0.5 + _random.nextDouble() * 0.5);
    return Duration(milliseconds: jittered.round());
  }

  void _resetRetry() {
    _attempt = 0;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// The app came back to the foreground: refresh Last Active if due.
  void onResume() => unawaited(sync(reason: 'resume'));

  /// Shows the system permission prompt and reports the answer to the server.
  Future<PushPermission> requestPermission() async {
    final answer = await _safe(
      _platform.requestPermission,
      PushPermission.notDetermined,
    );
    await _safe(_store.markPermissionAsked, null);
    unawaited(sync(force: true, reason: 'permission'));
    return answer;
  }

  /// Turns notifications off ([optOut] true): the server row is marked
  /// inactive and the FCM token deleted. Turning them back on registers a
  /// new token.
  Future<void> setOptOut(bool optOut) async {
    if (_disposed) return;
    _optedOut = optOut;
    await _safe(() => _store.setOptedOut(optOut), null);
    if (optOut) {
      _resetRetry();
      await _deactivate(deleteToken: true);
    } else {
      await _safe(() => _store.setPendingDeactivate(false), null);
      await sync(force: true, reason: 'opt-in');
    }
  }

  /// Signs the current user out: deactivates this installation for them,
  /// deletes the FCM token so their notifications stop, runs [signOut], then
  /// registers again for whoever is signed in next (an anonymous user if
  /// nobody signs in).
  Future<void> signOut(Future<void> Function() signOut) async {
    await _deactivate(deleteToken: true);
    try {
      await signOut();
    } catch (e) {
      _log('sign-out failed (${e.runtimeType})');
    }
    if (!_optedOut) await sync(force: true, reason: 'signed out');
  }

  /// Tells the server this installation is inactive. If that can't be sent
  /// now, it is kept as pending and sent on the next start.
  Future<void> _deactivate({required bool deleteToken}) async {
    final running = _inFlight;
    if (running != null) await running;
    await _safe(() => _store.setPendingDeactivate(true), null);
    var sent = false;
    try {
      final last = await _store.lastSync();
      final installationId = await _store.installationId();
      final response = await _sendAuthorized(
        (idToken) => TokenSyncRequest(
          action: SyncAction.deactivate,
          idToken: idToken,
          installationId: installationId,
          platform: _platform.platformName,
          fcmToken: last?.fcmToken,
        ),
      );
      // not_found: the server never had this installation; nothing to do.
      sent =
          response != null &&
          (response.success || response.code == 'not_found');
      _log('deactivate: ${response?.code ?? 'no ID token'}');
    } catch (e) {
      _log('deactivate failed (${e.runtimeType})');
    }
    if (sent) await _safe(() => _store.setPendingDeactivate(false), null);
    await _safe(_store.clearSync, null);
    if (deleteToken) await _safe(_platform.deleteToken, null);
  }

  Future<T> _safe<T>(Future<T> Function() body, T fallback) async {
    try {
      return await body();
    } catch (e) {
      _log('ignored error (${e.runtimeType})');
      return fallback;
    }
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _heartbeatTimer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
  }
}
