import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/push/push_models.dart';
import 'package:prime/services/push/push_notifications.dart';
import 'package:prime/services/push/push_store.dart';

void main() {
  group('TokenSyncResponse', () {
    test('reads the documented success answer', () {
      final r = TokenSyncResponse.fromJson({
        'success': true,
        'code': 'ok',
        'message': 'Token synchronized',
      });
      expect(r.success, isTrue);
      expect(r.message, 'Token synchronized');
      expect(r.retryable, isFalse);
    });

    test('server codes decide what is retried', () {
      for (final code in ['rate_limited', 'busy', 'server_error']) {
        final r = TokenSyncResponse.fromJson({'success': false, 'code': code});
        expect(r.retryable, isTrue, reason: code);
      }
      for (final code in [
        'invalid_request',
        'unauthorized',
        'installation_conflict',
        'too_many_installations',
        'forbidden',
      ]) {
        final r = TokenSyncResponse.fromJson({'success': false, 'code': code});
        expect(r.retryable, isFalse, reason: code);
      }
      expect(
        TokenSyncResponse.fromJson({
          'success': false,
          'code': 'closed',
          'retryable': true,
        }).retryable,
        isTrue,
      );
      expect(
        TokenSyncResponse.fromJson({
          'success': false,
          'code': 'unauthorized',
        }).isUnauthorized,
        isTrue,
      );
    });

    test('anything that is not a JSON object is a retryable bad response', () {
      for (final body in [null, 'oops', 42, <Object>[]]) {
        final r = TokenSyncResponse.fromJson(body);
        expect(r.success, isFalse);
        expect(r.code, 'bad_response');
        expect(r.retryable, isTrue);
      }
    });

    test('wrong field types do not throw', () {
      final r = TokenSyncResponse.fromJson({
        'success': 'yes',
        'code': 5,
        'message': [],
      });
      expect(r.success, isFalse);
      expect(r.code, isNull);
      expect(r.message, '');
    });
  });

  group('TokenSyncRequest', () {
    test('a deactivate request leaves out the fields it does not need', () {
      final json = const TokenSyncRequest(
        action: SyncAction.deactivate,
        idToken: 'id',
        installationId: 'install',
        platform: 'ios',
      ).toJson();
      expect(json, {
        'schemaVersion': 1,
        'action': 'deactivate',
        'idToken': 'id',
        'installationId': 'install',
        'platform': 'ios',
      });
    });
  });

  group('SyncSnapshot', () {
    final snapshot = SyncSnapshot(
      fcmToken: 'token',
      uid: 'u',
      permission: PushPermission.provisional,
      appVersion: '1.0.0',
      buildNumber: '7',
      syncedAt: DateTime.fromMillisecondsSinceEpoch(1765000000000),
    );

    test('round-trips through JSON', () {
      final back = SyncSnapshot.fromJson(snapshot.toJson())!;
      expect(back.sameAs(snapshot), isTrue);
      expect(back.syncedAt, snapshot.syncedAt);
    });

    test('a damaged cache is ignored, not trusted', () {
      expect(SyncSnapshot.fromJson(null), isNull);
      expect(SyncSnapshot.fromJson({'t': 'x'}), isNull);
      expect(
        SyncSnapshot.fromJson({...snapshot.toJson(), 'p': 'maybe'}),
        isNull,
      );
      expect(SyncSnapshot.fromJson({...snapshot.toJson(), 'at': '1'}), isNull);
    });

    test('a corrupt stored value reads as no snapshot', () async {
      final device = MemoryKeyValue()
        ..values['push_last_sync_v1'] = '{not json';
      final store = PushStore(device: device, choices: MemoryKeyValue());
      expect(await store.lastSync(), isNull);
    });
  });

  group('installation ID', () {
    test('is a random UUID v4', () {
      final random = Random(3);
      final ids = {
        for (var i = 0; i < 200; i++) PushStore.newInstallationId(random),
      };
      expect(ids, hasLength(200));
      expect(ids.every(PushStore.isValidInstallationId), isTrue);
    });

    test('a damaged stored ID is replaced', () async {
      final device = MemoryKeyValue()
        ..values['push_installation_id_v1'] = 'not-a-uuid';
      final store = PushStore(device: device, choices: MemoryKeyValue());
      final id = await store.installationId();
      expect(PushStore.isValidInstallationId(id), isTrue);
      expect(device.values['push_installation_id_v1'], id);
    });

    test(
      'lives in device-only storage; the opt-out in backed-up storage',
      () async {
        final device = MemoryKeyValue();
        final choices = MemoryKeyValue();
        final store = PushStore(device: device, choices: choices);
        await store.installationId();
        await store.setOptedOut(true);
        expect(device.values.keys, contains('push_installation_id_v1'));
        expect(choices.values.keys, isNot(contains('push_installation_id_v1')));
        expect(choices.values.keys, contains('push_opt_out_v1'));
      },
    );
  });

  test('redactToken never prints a whole token', () {
    const token = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final shown = redactToken(token);
    expect(shown, isNot(contains('ghijkl')));
    expect(shown, contains('${token.length}'));
    expect(redactToken(null), '<none>');
    expect(redactToken('short'), '<5 chars>');
  });

  group('notification links', () {
    String? link(Object? value) => PushNotifications.linkOf({'link': value});

    test('open the app scheme and any https page', () {
      expect(
        link('https://primeshows.org/movie/123'),
        'https://primeshows.org/movie/123',
      );
      expect(
        link('primeshows://movie/123'),
        'https://primeshows.org/movie/123',
      );
      expect(link('https://cinehub.top'), 'https://cinehub.top');
      expect(link(' https://cinehub.top/x?y=1 '), 'https://cinehub.top/x?y=1');
    });

    test('anything else just opens the app', () {
      for (final bad in [
        'http://cinehub.top',
        'https://user:pass@cinehub.top/',
        'https://cinehub.top:8443/',
        'https:///nohost',
        'cinehub.top',
        'javascript:alert(1)',
        'intent://x#Intent;end',
        'file:///etc/hosts',
        '',
        '   ',
        'https://primeshows.org/${'a' * 2100}',
      ]) {
        expect(link(bad), isNull, reason: bad);
      }
      expect(link(42), isNull);
      expect(PushNotifications.linkOf({}), isNull);
    });
  });
}
