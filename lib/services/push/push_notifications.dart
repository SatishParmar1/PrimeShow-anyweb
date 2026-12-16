import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../firebase_options.dart';
import '../../utils/app_device.dart';
import '../../utils/link_handler.dart';
import 'notification_inbox.dart';
import 'push_api.dart';
import 'push_platform.dart';
import 'push_store.dart';
import 'token_sync_service.dart';

/// Push notifications for the app: starts Firebase, keeps the device token
/// registered ([TokenSyncService]) and opens notification links through the
/// app's normal deep-link path.
///
/// Push turns itself off, and the app works as before, when:
/// * [AppConfig.pushRegistrationUrl] is empty, or
/// * the Firebase config files are missing (google-services.json,
///   GoogleService-Info.plist), so Firebase can't start.
/// Keeps a notification that arrives while the app is in the background or
/// closed (Android runs this in a separate isolate). Must stay top-level.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    await PushNotifications.record(
      NotificationInbox(PrefsKeyValue.deviceOnly()),
      message,
    );
  } catch (_) {
    // Never crash the background isolate over the inbox.
  }
}

class PushNotifications extends ChangeNotifier with WidgetsBindingObserver {
  PushNotifications._();

  static final PushNotifications instance = PushNotifications._();

  /// Shows notifications that arrive while the app is open.
  final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>(debugLabel: 'app messenger');

  /// Notifications received on this device, for the Notifications page.
  /// Opened on first use, so nothing touches storage until it is needed.
  late final NotificationInbox inbox = NotificationInbox(
    PrefsKeyValue.deviceOnly(),
  );

  TokenSyncService? _service;
  PushStore? _store;
  PushPlatform? _platform;
  bool _initStarted = false;

  void Function(String url)? _opener;
  String? _pendingLink;

  /// Push is set up on this build and Firebase started.
  bool get isAvailable => _service != null;

  /// The user hasn't turned notifications off.
  bool get enabled => !(_service?.optedOut ?? false);

  static bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static void _log(String m) {
    if (kDebugMode) debugPrint('Push: $m');
  }

  /// Starts push in the background. Never throws and never delays the
  /// first frame: call it without awaiting.
  Future<void> init() async {
    if (_initStarted || !_isMobile) return;
    _initStarted = true;
    final endpoint = Uri.tryParse(AppConfig.pushRegistrationUrl.trim());
    if (endpoint == null ||
        endpoint.scheme != 'https' ||
        endpoint.host.isEmpty) {
      _log('off: no registration URL (AppConfig.pushRegistrationUrl)');
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (e) {
      _log('off: Firebase is not configured (${e.runtimeType})');
      return;
    }
    try {
      final messaging = FirebaseMessaging.instance;
      final store = PushStore(
        device: PrefsKeyValue.deviceOnly(),
        choices: PrefsKeyValue.backedUp(),
      );
      final platform = FirebasePushPlatform(messaging: messaging);
      final service = TokenSyncService(
        platform: platform,
        api: HttpPushApi(endpoint),
        store: store,
        onlineChanges: Connectivity().onConnectivityChanged.map(
          (r) => r.any((c) => c != ConnectivityResult.none),
        ),
        heartbeat: AppConfig.pushHeartbeat,
      );
      _store = store;
      _platform = platform;
      _service = service;

      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      unawaited(inbox.load());
      FirebaseMessaging.onMessage.listen((m) {
        unawaited(record(inbox, m));
        _showInApp(m);
      }, onError: (Object e) => _log('onMessage error ($e)'));
      FirebaseMessaging.onMessageOpenedApp.listen(
        _openFrom,
        onError: (Object e) => _log('onMessageOpenedApp error ($e)'),
      );
      // Opened from a notification while the app was not running.
      final initial = await messaging.getInitialMessage();
      if (initial != null) _openFrom(initial);

      await service.start();
      // FCM's auto-init is off in the manifest / Info.plist, so no token is
      // made for someone who turned notifications off.
      await messaging.setAutoInitEnabled(!service.optedOut);
      WidgetsBinding.instance.addObserver(this);
      notifyListeners();
    } catch (e) {
      _log('could not start (${e.runtimeType})');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _service?.onResume();
      // The background handler may have added notifications meanwhile.
      unawaited(inbox.load());
    }
  }

  // ---------------------------------------------------------------------------
  // Opening links
  // ---------------------------------------------------------------------------

  /// The screen that opens links (the Lobby) registers here. A link that
  /// arrived before it was ready is delivered now.
  void attachOpener(void Function(String url) open) {
    _opener = open;
    final pending = _pendingLink;
    if (pending != null) {
      _pendingLink = null;
      open(pending);
    }
  }

  void detachOpener(void Function(String url) open) {
    if (_opener == open) _opener = null;
  }

  void _deliver(String url) {
    final open = _opener;
    if (open != null) {
      open(url);
    } else {
      _pendingLink = url;
    }
  }

  void _openFrom(RemoteMessage message) {
    unawaited(record(inbox, message, read: true));
    final url = linkOf(message.data);
    if (url != null) _deliver(url);
  }

  /// Opens a notification's link the way a tapped notification does.
  void openLink(String url) => _deliver(url);

  /// Keeps [message] in [inbox] (no-op without a title or text).
  static Future<void> record(
    NotificationInbox inbox,
    RemoteMessage message, {
    bool read = false,
  }) {
    final n = message.notification;
    final title = n?.title ?? message.data['title'];
    final body = n?.body ?? message.data['body'];
    final sent = message.sentTime ?? DateTime.now();
    final id =
        message.messageId ??
        message.data['notificationId']?.toString() ??
        '${sent.millisecondsSinceEpoch}';
    return inbox.add(
      id: id,
      title: title is String ? title : '',
      body: body is String ? body : '',
      link: linkOf(message.data),
      receivedAt: message.sentTime,
      read: read,
    );
  }

  /// The page a notification opens: a primeshows:// deep link, or any
  /// https:// page (the Lobby opens a saved site's page inside the app and
  /// any other site in the browser). Anything else just opens the app.
  static String? linkOf(Map<String, dynamic> data) {
    final raw = data['link'];
    if (raw is! String) return null;
    final text = raw.trim();
    if (text.isEmpty || text.length > 2048) return null;
    final uri = Uri.tryParse(text);
    if (uri == null) return null;
    final deep = LinkHandler.deepLinkToUrl(uri);
    if (deep != null) return deep;
    final ok =
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        !uri.hasPort &&
        uri.userInfo.isEmpty;
    return ok ? uri.toString() : null;
  }

  /// Android shows no notification while the app is open, so show it here.
  void _showInApp(RemoteMessage message) {
    final n = message.notification;
    final title = n?.title ?? message.data['title'] as String?;
    final body = n?.body ?? message.data['body'] as String?;
    if ((title ?? '').isEmpty && (body ?? '').isEmpty) return;
    final url = linkOf(message.data);
    final text = [
      if ((title ?? '').isNotEmpty) title!,
      if ((body ?? '').isNotEmpty) body!,
    ].join('\n');
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 4, overflow: TextOverflow.ellipsis),
          duration: const Duration(seconds: 6),
          action: url == null
              ? null
              : SnackBarAction(label: 'Open', onPressed: () => _deliver(url)),
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // Permission and opt-out
  // ---------------------------------------------------------------------------

  /// Asks for notification permission once, after the user has used the app
  /// (not at first launch, not on TV, not after they turned it off).
  Future<void> maybeAskPermission() async {
    final service = _service, store = _store, platform = _platform;
    if (service == null || store == null || platform == null) return;
    if (service.optedOut || AppDevice.isTv) return;
    try {
      if (await store.permissionAsked()) return;
      if ((await platform.permissionStatus()).allowsAlerts) {
        await store.markPermissionAsked();
        return;
      }
      await service.requestPermission();
    } catch (e) {
      _log('permission prompt failed (${e.runtimeType})');
    }
  }

  /// The "Notifications" switch.
  Future<void> setEnabled(bool value) async {
    final service = _service;
    if (service == null) return;
    await service.setOptOut(!value);
    notifyListeners();
    try {
      await FirebaseMessaging.instance.setAutoInitEnabled(value);
    } catch (_) {}
    if (value && !AppDevice.isTv) {
      final status = await _platform?.permissionStatus();
      if (status != null && !status.allowsAlerts) {
        await service.requestPermission();
      }
    }
  }

  /// For a future account sign-out: deactivates this installation for the
  /// current user before [signOut] runs. See [TokenSyncService.signOut].
  Future<void> signOut(Future<void> Function() signOut) async {
    final service = _service;
    if (service == null) return signOut();
    return service.signOut(signOut);
  }
}
