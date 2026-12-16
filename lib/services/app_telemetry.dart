import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'push/push_store.dart';

enum UsageEvent {
  linkOpened('link_opened'),
  linkSaved('link_saved'),
  settingsOpened('settings_opened');

  const UsageEvent(this.eventName);
  final String eventName;
}

/// App-wide telemetry. The native SDK defaults are off until explicitly enabled.
class AppTelemetry extends ChangeNotifier {
  AppTelemetry._() : _prefs = PrefsKeyValue.deviceOnly();

  @visibleForTesting
  AppTelemetry.withStore(this._prefs);

  static final instance = AppTelemetry._();
  static const _channel = MethodChannel('linkbank/telemetry');
  static const _analyticsKey = 'telemetry_analytics';
  static const _crashKey = 'telemetry_crashes';
  final PushKeyValue _prefs;
  bool _analyticsEnabled = false;
  bool _crashEnabled = false;
  bool available = false;
  bool changing = false;

  bool get analyticsEnabled => _analyticsEnabled;
  bool get crashEnabled => _crashEnabled;

  Future<void> init() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      if (await _channel.invokeMethod<bool>('available') != true) return;
      final analytics = await _prefs.getString(_analyticsKey) == 'true';
      final crash = await _prefs.getString(_crashKey) == 'true';
      await _channel.invokeMethod<void>('analyticsEnabled', analytics);
      await _channel.invokeMethod<void>('crashEnabled', crash);
      _analyticsEnabled = analytics;
      _crashEnabled = crash;
      available = true;
      final previousFlutterError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (_crashEnabled) {
          unawaited(_record(details.exception, details.stack));
        }
        previousFlutterError?.call(details);
      };
      final previousPlatformError = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (error, stack) {
        if (_crashEnabled) unawaited(_record(error, stack));
        return previousPlatformError?.call(error, stack) ?? false;
      };
      notifyListeners();
    } catch (error) {
      debugPrint('Telemetry unavailable (${error.runtimeType})');
    }
  }

  Future<bool> setAnalytics(bool enabled) =>
      _setCollection(_analyticsKey, 'analyticsEnabled', enabled);

  Future<bool> setCrashReports(bool enabled) =>
      _setCollection(_crashKey, 'crashEnabled', enabled);

  Future<bool> _setCollection(String key, String method, bool enabled) async {
    if (!available || changing) return false;
    final previous = key == _analyticsKey ? _analyticsEnabled : _crashEnabled;
    changing = true;
    notifyListeners();
    try {
      await _prefs.setString(key, '$enabled');
      await _channel.invokeMethod<void>(method, enabled);
      if (key == _analyticsKey) {
        _analyticsEnabled = enabled;
      } else {
        _crashEnabled = enabled;
      }
      return true;
    } catch (error) {
      try {
        await _prefs.setString(key, '$previous');
      } catch (_) {}
      debugPrint('Could not update telemetry (${error.runtimeType})');
      return false;
    } finally {
      changing = false;
      notifyListeners();
    }
  }

  void log(UsageEvent event) {
    if (_analyticsEnabled) unawaited(_send('event', event.eventName));
  }

  static final _frame = RegExp(
    r'^#\d+\s+([\w.$<> -]+?)\s+\(((?:package:|dart:)[\w./-]+):(\d+)(?::\d+)?\)$',
  );

  Future<void> _record(Object error, StackTrace? stack) async {
    // Exception messages and external paths can contain user-entered URLs.
    // Only send the error type and Dart package/SDK stack frames.
    final frames = <Map<String, Object>>[];
    for (final line in (stack?.toString() ?? '').split('\n').take(40)) {
      final match = _frame.firstMatch(line.trim());
      if (match == null) continue;
      frames.add({
        'symbol': match.group(1)!,
        'file': match.group(2)!,
        'line': int.tryParse(match.group(3)!) ?? 0,
      });
    }
    await _send('dartError', {
      'type': error.runtimeType.toString().replaceAll(RegExp(r'[^\w.]'), ''),
      'frames': frames,
    });
  }

  Future<void> _send(String method, Object payload) async {
    try {
      await _channel.invokeMethod<void>(method, payload);
    } catch (error) {
      debugPrint('Could not send telemetry (${error.runtimeType})');
    }
  }
}
