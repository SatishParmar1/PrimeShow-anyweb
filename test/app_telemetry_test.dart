import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/app_telemetry.dart';
import 'package:prime/services/push/push_store.dart';

class _MemoryStore implements PushKeyValue {
  _MemoryStore([Map<String, String>? values]) : values = {...?values};
  final Map<String, String> values;

  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
  @override
  Future<void> remove(String key) async => values.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('linkbank/telemetry');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late bool configured;
  late bool failing;

  List<MethodCall> sent(String method) =>
      calls.where((c) => c.method == method).toList();

  setUp(() {
    calls = [];
    configured = true;
    failing = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'available') return configured;
      if (failing) throw PlatformException(code: 'telemetry');
      return null;
    });
    final flutterError = FlutterError.onError;
    final platformError = PlatformDispatcher.instance.onError;
    addTearDown(() {
      FlutterError.onError = flutterError;
      PlatformDispatcher.instance.onError = platformError;
      messenger.setMockMethodCallHandler(channel, null);
    });
    // Keeps a reported error from failing the test that reports it.
    FlutterError.onError = (_) {};
  });

  test('collects nothing until it is turned on', () async {
    final telemetry = AppTelemetry.withStore(_MemoryStore());
    await telemetry.init();
    expect(telemetry.available, isTrue);
    expect(sent('analyticsEnabled').single.arguments, false);
    expect(sent('crashEnabled').single.arguments, false);

    telemetry.log(UsageEvent.linkOpened);
    FlutterError.onError!(FlutterErrorDetails(exception: StateError('x')));
    await pumpEventQueue();
    expect(sent('event'), isEmpty);
    expect(sent('dartError'), isEmpty);
  });

  test('is unavailable when the build has no Firebase config', () async {
    configured = false;
    final telemetry = AppTelemetry.withStore(_MemoryStore());
    await telemetry.init();
    expect(telemetry.available, isFalse);
    expect(await telemetry.setAnalytics(true), isFalse);
    expect(calls.map((c) => c.method), ['available']);
  });

  test(
    'each switch is applied, saved and restored on the next start',
    () async {
      final store = _MemoryStore();
      final telemetry = AppTelemetry.withStore(store);
      await telemetry.init();
      expect(await telemetry.setCrashReports(true), isTrue);
      expect(sent('crashEnabled').last.arguments, true);
      expect(telemetry.analyticsEnabled, isFalse);

      calls.clear();
      final restarted = AppTelemetry.withStore(store);
      await restarted.init();
      expect(restarted.crashEnabled, isTrue);
      expect(restarted.analyticsEnabled, isFalse);
      expect(sent('crashEnabled').single.arguments, true);
    },
  );

  test('logs events by name only, and stops when turned off', () async {
    final telemetry = AppTelemetry.withStore(_MemoryStore());
    await telemetry.init();
    await telemetry.setAnalytics(true);
    telemetry.log(UsageEvent.linkSaved);
    await pumpEventQueue();
    expect(sent('event').single.arguments, 'link_saved');

    await telemetry.setAnalytics(false);
    telemetry.log(UsageEvent.linkSaved);
    await pumpEventQueue();
    expect(sent('event'), hasLength(1));
  });

  test('a switch that fails keeps its old value', () async {
    final store = _MemoryStore();
    final telemetry = AppTelemetry.withStore(store);
    await telemetry.init();
    failing = true;
    expect(await telemetry.setAnalytics(true), isFalse);
    expect(telemetry.analyticsEnabled, isFalse);
    expect(telemetry.changing, isFalse);
    expect(store.values['telemetry_analytics'], 'false');
  });

  test('reports Dart errors without the message or private URLs', () async {
    final telemetry = AppTelemetry.withStore(
      _MemoryStore({'telemetry_crashes': 'true'}),
    );
    await telemetry.init();
    final error = StateError('https://private.example.com/secret');
    final stack = StackTrace.fromString(
      '#0      SitesHome.open (package:prime/screens/sites_home.dart:12:3)\n'
      '#1      main (file:///C:/Users/someone/main.dart:4:5)\n',
    );
    FlutterError.onError!(FlutterErrorDetails(exception: error, stack: stack));
    PlatformDispatcher.instance.onError!(error, stack);
    await pumpEventQueue();

    final reports = sent('dartError');
    expect(reports, hasLength(2));
    for (final report in reports) {
      expect(report.arguments['type'], 'StateError');
      expect(report.arguments['frames'], [
        {
          'symbol': 'SitesHome.open',
          'file': 'package:prime/screens/sites_home.dart',
          'line': 12,
        },
      ]);
      expect('${report.arguments}', isNot(contains('private.example.com')));
      expect('${report.arguments}', isNot(contains('someone')));
    }
  });
}
