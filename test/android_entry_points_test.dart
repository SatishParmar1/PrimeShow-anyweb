import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/models/saved_site.dart';
import 'package:prime/services/android_entry_points.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('handles cold and warm Android events exactly once', () async {
    const channel = MethodChannel('linkbank/entry_points');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final entries = AndroidEntryPoints.instance;
    var payload = [
      {'type': 'share', 'value': 'https://example.com/cold'},
    ];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
      channel.setMethodCallHandler(null);
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'supportsPinnedShortcuts') return true;
      if (call.method == 'drainEntries') {
        final batch = payload;
        payload = [];
        return batch;
      }
      return null;
    });

    await entries.init();
    expect(entries.takeNext(), (
      type: 'share',
      value: 'https://example.com/cold',
    ));
    expect(entries.takeNext(), isNull);

    payload = [
      {'type': 'shortcut', 'value': 'saved-123'},
    ];
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('entriesAvailable'),
      ),
      null,
    );
    expect(entries.takeNext(), (type: 'shortcut', value: 'saved-123'));
    expect(entries.takeNext(), isNull);
  });

  group('Android share', () {
    test('extracts a link from a title and address', () {
      expect(
        AndroidEntryPoints.sharedUrl(
          'Project board\nhttps://example.com/board',
        ),
        'https://example.com/board',
      );
    });

    test('ignores unsupported and credential-bearing addresses', () {
      expect(
        AndroidEntryPoints.sharedUrl('intent://example.com/board'),
        isNull,
      );
      expect(
        AndroidEntryPoints.sharedUrl('https://user:pass@example.com'),
        isNull,
      );
    });

    test('ignores surrounding punctuation and preserves path parentheses', () {
      expect(
        AndroidEntryPoints.sharedUrl(
          'Read (https://example.com/Article_(history)).',
        ),
        'https://example.com/Article_(history)',
      );
    });
  });

  group('site start page', () {
    const site = SavedSite(
      id: 'site',
      name: 'Example',
      url: 'https://example.com/',
    );

    test('keeps a same-site address and rejects unrelated hosts', () {
      expect(
        site.validStartPage(' https://work.example.com/tasks?q=mine#open '),
        'https://work.example.com/tasks?q=mine#open',
      );
      expect(site.validStartPage('https://example.com.other.test/'), isNull);
      expect(site.validStartPage('https://user@example.com/'), isNull);
    });

    test('round-trips and reads older records without a start page', () {
      const page = 'https://example.com/dashboard';
      final configured = site.copyWith(startPage: page);
      expect(SavedSite.fromJson(configured.toJson()), configured);
      expect(SavedSite.fromJson(site.toJson())?.startPage, isNull);
      final invalid = {
        ...site.toJson(),
        'startPage': 'https://elsewhere.test/',
      };
      expect(SavedSite.fromJson(invalid)?.startPage, isNull);
    });
  });
}
