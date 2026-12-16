import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/push/push_api.dart';
import 'package:prime/services/push/push_models.dart';
import 'package:prime/services/push/push_store.dart';
import 'package:prime/services/push/token_sync_service.dart';

import 'fakes.dart';

void main() {
  late FakePlatform platform;
  late FakeApi api;
  late MemoryKeyValue device;
  late MemoryKeyValue choices;
  late List<String> logs;
  late DateTime now;
  late StreamController<bool> online;
  final services = <TokenSyncService>[];

  PushStore newStore() => PushStore(device: device, choices: choices);

  TokenSyncService newService({PushStore? store, FakeApi? withApi}) {
    final service = TokenSyncService(
      platform: platform,
      api: withApi ?? api,
      store: store ?? newStore(),
      onlineChanges: online.stream,
      clock: () => now,
      // Long delays: no timer fires during a test; tests drive retries.
      retryBase: const Duration(hours: 1),
      retryMax: const Duration(hours: 2),
      maxAttempts: 3,
      random: Random(1),
      log: logs.add,
    );
    services.add(service);
    return service;
  }

  setUp(() {
    platform = FakePlatform();
    api = FakeApi();
    device = MemoryKeyValue();
    choices = MemoryKeyValue();
    logs = [];
    now = DateTime(2026, 12, 15, 10);
    online = StreamController<bool>.broadcast();
  });

  tearDown(() async {
    for (final s in services) {
      s.dispose();
    }
    services.clear();
    await platform.close();
    await online.close();
  });

  group('request format', () {
    test('first sync registers with the exact documented JSON', () async {
      final service = newService();
      expect(await service.sync(), SyncResult.synced);

      final id = await newStore().installationId();
      expect(PushStore.isValidInstallationId(id), isTrue);
      expect(api.requests.single, {
        'schemaVersion': 1,
        'action': 'register',
        'idToken': 'id-user-1-1',
        'installationId': id,
        'platform': 'android',
        'fcmToken': platform.token,
        'appVersion': '1.0.0',
        'buildNumber': '7',
        'notificationPermission': 'granted',
      });
    });

    test('the user ID is never sent as a field', () async {
      await newService().sync();
      final keys = api.requests.single.keys.map((k) => k.toLowerCase());
      expect(keys.where((k) => k.contains('user') || k == 'uid'), isEmpty);
    });

    test('logs never contain a whole FCM token or ID token', () async {
      final service = newService();
      await service.start();
      await service.sync();
      platform.token = 'fcm-token-rotated-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      platform.refresh.add(platform.token!);
      await settle();
      await service.setOptOut(true);

      expect(logs, isNotEmpty);
      for (final line in logs) {
        expect(line, isNot(contains('aaaaaaaaaaaaaaaaaaaa')));
        expect(line, isNot(contains('bbbbbbbbbbbbbbbbbbbb')));
        expect(line, isNot(contains('id-user-1')));
      }
    });
  });

  group('no duplicates', () {
    test('an unchanged token is not sent again until the heartbeat', () async {
      final service = newService();
      expect(await service.sync(), SyncResult.synced);
      expect(await service.sync(), SyncResult.upToDate);
      now = now.add(const Duration(hours: 23));
      expect(await service.sync(), SyncResult.upToDate);
      expect(api.requests, hasLength(1));

      now = now.add(const Duration(hours: 2)); // 25 h after the first sync
      expect(await service.sync(), SyncResult.synced);
      expect(api.requests, hasLength(2));
    });

    test('the cache survives a restart: a relaunch sends nothing', () async {
      await newService().sync();
      final relaunched = newService();
      await relaunched.start();
      expect(await relaunched.sync(), SyncResult.upToDate);
      expect(api.requests, hasLength(1));
    });

    test('the installation ID is made once and kept', () async {
      await newService().sync();
      now = now.add(const Duration(days: 2));
      await newService().sync();
      final ids = {for (final r in api.requests) r['installationId']};
      expect(ids, hasLength(1));
      expect(ids.single, await newStore().installationId());
    });

    test('concurrent triggers share one request', () async {
      final service = newService();
      api.gate = Completer<void>();
      final results = [service.sync(), service.sync(), service.sync()];
      await settle();
      expect(api.requests, hasLength(1));
      api.gate!.complete();
      expect(await Future.wait(results), everyElement(SyncResult.synced));
      await settle();
      expect(api.requests, hasLength(1));
    });

    test('a forced sync during a request runs once more after it', () async {
      final service = newService();
      api.gate = Completer<void>();
      final first = service.sync();
      unawaited(service.sync(force: true));
      unawaited(service.sync(force: true));
      await settle();
      api.gate!.complete();
      await first;
      await settle();
      expect(api.requests, hasLength(2));
    });
  });

  group('changes that send again', () {
    test('a token refresh registers the new token', () async {
      final service = newService();
      await service.start();
      await service.sync();
      platform.token = 'fcm-token-rotated-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      platform.refresh.add(platform.token!);
      await settle();
      expect(api.requests, hasLength(2));
      expect(api.requests.last['fcmToken'], platform.token);
      expect(
        api.requests.last['installationId'],
        api.requests.first['installationId'],
      );
    });

    test('a permission change is reported', () async {
      platform.permission = PushPermission.notDetermined;
      final service = newService();
      await service.sync();
      expect(api.requests.last['notificationPermission'], 'not_determined');

      platform.permission = PushPermission.denied;
      expect(await service.sync(), SyncResult.synced);
      expect(api.requests.last['notificationPermission'], 'denied');
    });

    test('an app update is reported', () async {
      final service = newService();
      await service.sync();
      platform
        ..version = '1.1.0'
        ..build = '8';
      expect(await service.sync(), SyncResult.synced);
      expect(api.requests.last['appVersion'], '1.1.0');
      expect(api.requests.last['buildNumber'], '8');
    });

    test('a new signed-in user triggers a sync', () async {
      final service = newService();
      await service.start();
      await service.sync();
      platform.uid = 'user-2';
      platform.users.add('user-2');
      await settle();
      expect(api.requests, hasLength(2));
      expect(api.requests.last['idToken'], startsWith('id-user-2'));
    });
  });

  group('permissions', () {
    test(
      'requestPermission prompts once, remembers it, and reports the answer',
      () async {
        platform.permission = PushPermission.notDetermined;
        final store = newStore();
        final service = newService(store: store);
        await service.sync();

        platform.answerToPrompt = PushPermission.denied;
        expect(await service.requestPermission(), PushPermission.denied);
        await settle();
        expect(platform.promptCalls, 1);
        expect(await store.permissionAsked(), isTrue);
        expect(api.requests.last['notificationPermission'], 'denied');
      },
    );

    test('provisional (iOS quiet) still counts as allowed', () {
      expect(PushPermission.provisional.allowsAlerts, isTrue);
      expect(PushPermission.granted.allowsAlerts, isTrue);
      expect(PushPermission.denied.allowsAlerts, isFalse);
      expect(PushPermission.notDetermined.allowsAlerts, isFalse);
    });

    test('iOS without an APNs token yet waits and retries', () async {
      platform
        ..platformName = 'ios'
        ..apns = false;
      final service = newService();
      expect(await service.sync(), SyncResult.retryScheduled);
      expect(api.requests, isEmpty);
      expect(service.retryPending, isTrue);
    });
  });

  group('opt-out', () {
    test(
      'turning notifications off deactivates and deletes the token',
      () async {
        final store = newStore();
        final service = newService(store: store);
        await service.sync();
        final sentToken = api.requests.single['fcmToken'];

        await service.setOptOut(true);
        expect(api.actions, ['register', 'deactivate']);
        expect(api.requests.last['fcmToken'], sentToken);
        expect(
          api.requests.last['installationId'],
          api.requests.first['installationId'],
        );
        expect(platform.deleteCalls, 1);
        expect(await store.optedOut(), isTrue);
        expect(await store.lastSync(), isNull);
        expect(await store.pendingDeactivate(), isFalse);

        expect(await service.sync(force: true), SyncResult.skipped);
        expect(api.requests, hasLength(2));
      },
    );

    test('an opted-out install registers nothing after a restart', () async {
      final service = newService();
      await service.sync();
      await service.setOptOut(true);

      final relaunched = newService();
      await relaunched.start();
      await settle();
      expect(relaunched.optedOut, isTrue);
      expect(api.actions, ['register', 'deactivate']);
    });

    test('turning them back on registers a fresh token', () async {
      final service = newService();
      await service.sync();
      await service.setOptOut(true);
      await service.setOptOut(false);
      expect(api.actions, ['register', 'deactivate', 'register']);
      expect(api.requests.last['fcmToken'], platform.token);
      expect(
        api.requests.last['fcmToken'],
        isNot(api.requests.first['fcmToken']),
      );
    });

    test(
      'a deactivation that could not be sent is sent on the next start',
      () async {
        final service = newService();
        await service.sync();
        api.handler = (_) => throw const PushApiException('network: offline');
        await service.setOptOut(true);
        expect(await newStore().pendingDeactivate(), isTrue);

        final laterApi = FakeApi();
        final relaunched = newService(withApi: laterApi);
        await relaunched.start();
        await settle();
        expect(laterApi.actions, ['deactivate']);
        expect(await newStore().pendingDeactivate(), isFalse);
      },
    );

    test('"not_found" from the server counts as deactivated', () async {
      final service = newService();
      await service.sync();
      api.handler = (json) => json['action'] == 'deactivate'
          ? FakeApi.refuse('not_found')
          : FakeApi.ok();
      await service.setOptOut(true);
      expect(await newStore().pendingDeactivate(), isFalse);
    });
  });

  group('logout and account switching', () {
    test(
      'signOut deactivates for the old user, then registers the new one',
      () async {
        final service = newService();
        await service.sync();

        await service.signOut(() async => platform.uid = 'user-2');
        expect(api.actions, ['register', 'deactivate', 'register']);
        expect(api.requests[1]['idToken'], startsWith('id-user-1'));
        expect(api.requests[2]['idToken'], startsWith('id-user-2'));
        // Same device, same installation row; a new token after the deletion.
        expect(
          api.requests[2]['installationId'],
          api.requests[0]['installationId'],
        );
        expect(api.requests[2]['fcmToken'], isNot(api.requests[0]['fcmToken']));
        expect(platform.deleteCalls, 1);
      },
    );

    test('a failing sign-out callback does not break the sync', () async {
      final service = newService();
      await service.sync();
      await service.signOut(() async => throw StateError('auth down'));
      expect(api.actions, ['register', 'deactivate', 'register']);
    });

    test('an opted-out user signing out is not registered again', () async {
      final service = newService();
      await service.sync();
      await service.setOptOut(true);
      await service.signOut(() async => platform.uid = 'user-2');
      expect(api.actions.where((a) => a == 'register'), hasLength(1));
    });

    test(
      'installation_conflict makes a new installation ID and retries once',
      () async {
        var calls = 0;
        api.handler = (_) => calls++ == 0
            ? FakeApi.refuse('installation_conflict')
            : FakeApi.ok();
        final service = newService();
        expect(await service.sync(), SyncResult.synced);
        expect(api.requests, hasLength(2));
        final first = api.requests[0]['installationId'] as String;
        final second = api.requests[1]['installationId'] as String;
        expect(second, isNot(first));
        expect(PushStore.isValidInstallationId(second), isTrue);
        expect(await newStore().installationId(), second);
      },
    );

    test('a repeated conflict stops instead of looping', () async {
      api.handler = (_) => FakeApi.refuse('installation_conflict');
      expect(await newService().sync(), SyncResult.failed);
      expect(api.requests, hasLength(2));
    });
  });

  group('auth', () {
    test('an expired ID token is refreshed once', () async {
      var calls = 0;
      api.handler = (_) =>
          calls++ == 0 ? FakeApi.refuse('unauthorized') : FakeApi.ok();
      expect(await newService().sync(), SyncResult.synced);
      expect(platform.idTokenCalls, [false, true]);
      expect(api.requests[1]['idToken'], isNot(api.requests[0]['idToken']));
    });

    test('a token refused twice is not retried in a loop', () async {
      api.handler = (_) => FakeApi.refuse('unauthorized');
      expect(await newService().sync(), SyncResult.failed);
      expect(api.requests, hasLength(2));
    });

    test('no Firebase user yet means a retry later, not a crash', () async {
      platform.uid = null;
      final service = newService();
      expect(await service.sync(), SyncResult.retryScheduled);
      expect(api.requests, isEmpty);
    });
  });

  group('offline and errors', () {
    test(
      'a network error retries with backoff; coming online retries now',
      () async {
        api.handler = (_) => throw const PushApiException('network: offline');
        final service = newService();
        await service.start();
        expect(await service.sync(), SyncResult.retryScheduled);
        expect(service.retryPending, isTrue);
        expect(service.attempt, 1);

        api.handler = null;
        online.add(true);
        await settle();
        expect(api.requests, hasLength(2));
        expect(service.retryPending, isFalse);
        expect(service.attempt, 0);
        expect(await newStore().lastSync(), isNotNull);
      },
    );

    test('busy and rate_limited answers are retried later', () async {
      api.handler = (_) => FakeApi.refuse('busy', retryable: true);
      final service = newService();
      expect(await service.sync(), SyncResult.retryScheduled);
      expect(service.retryPending, isTrue);
    });

    test('a refusal retrying cannot fix waits for the next trigger', () async {
      api.handler = (_) => FakeApi.refuse('invalid_request');
      final service = newService();
      expect(await service.sync(), SyncResult.failed);
      expect(service.retryPending, isFalse);
      expect(await newStore().lastSync(), isNull);
    });

    test(
      'Firebase errors never escape and give up after maxAttempts',
      () async {
        platform.getTokenError = StateError('SERVICE_NOT_AVAILABLE');
        final service = newService();
        expect(await service.sync(), SyncResult.retryScheduled);
        expect(await service.sync(), SyncResult.retryScheduled);
        expect(await service.sync(), SyncResult.retryScheduled);
        expect(await service.sync(), SyncResult.failed);
        expect(service.attempt, 0);
        expect(api.requests, isEmpty);
      },
    );

    test('backoff doubles, is capped and jittered between 50 and 100 %', () {
      final service = TokenSyncService(
        platform: platform,
        api: api,
        store: newStore(),
        retryBase: const Duration(seconds: 5),
        retryMax: const Duration(minutes: 30),
        random: Random(7),
        log: logs.add,
      );
      services.add(service);
      for (var attempt = 1; attempt <= 12; attempt++) {
        final full = min(5000 * pow(2, attempt - 1), 30 * 60 * 1000);
        final ms = service.retryDelay(attempt).inMilliseconds;
        expect(ms, inInclusiveRange((full * 0.5).floor(), full.ceil()));
      }
    });

    test('a disposed service does nothing', () async {
      final service = newService()..dispose();
      expect(await service.sync(force: true), SyncResult.skipped);
      expect(api.requests, isEmpty);
    });
  });
}
