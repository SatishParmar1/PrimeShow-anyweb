import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/saved_site.dart';

typedef AndroidEntry = ({String type, String value});

/// Queues Android intents until the saved links screen can handle them.
class AndroidEntryPoints extends ChangeNotifier {
  AndroidEntryPoints._();

  static final instance = AndroidEntryPoints._();
  static const _channel = MethodChannel('linkbank/entry_points');
  final _entries = <AndroidEntry>[];

  bool supportsShortcuts = false;
  bool get hasEntries => _entries.isNotEmpty;
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!_isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'entriesAvailable') await _drainNativeEntries();
    });
    await _drainNativeEntries();
    try {
      supportsShortcuts =
          await _channel.invokeMethod<bool>('supportsPinnedShortcuts') ?? false;
    } on PlatformException catch (error) {
      debugPrint('Android shortcuts unavailable: ${error.code}');
    } on MissingPluginException {
      // The Android host may be absent in a widget test.
    }
  }

  Future<void> _drainNativeEntries() async {
    try {
      final batch = await _channel.invokeListMethod<Object?>('drainEntries');
      for (final entry in batch ?? const []) {
        if (entry case {
          'type': final String type,
          'value': final String value,
        }) {
          if (_entries.length == 16) _entries.removeAt(0);
          _entries.add((type: type, value: value));
        }
      }
      if (hasEntries) notifyListeners();
    } on PlatformException catch (error) {
      debugPrint('Android entry points unavailable: ${error.code}');
    } on MissingPluginException {
      // The Android host may be absent in a widget test.
    }
  }

  AndroidEntry? takeNext() => hasEntries ? _entries.removeAt(0) : null;

  Future<bool> pinShortcut(SavedSite site) async {
    if (!supportsShortcuts || site.isUnsaved) return false;
    try {
      return await _channel.invokeMethod<bool>('pinShortcut', {
            'id': site.id,
            'label': site.name,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Share text can include a title as well as the address.
  static String? sharedUrl(String text) {
    if (text.length > 16384) return null;
    for (final match in RegExp(
      r'''https?://[^\s<>"']+''',
      caseSensitive: false,
    ).allMatches(text)) {
      var value = match.group(0)!.replaceFirst(RegExp(r'[.,;!]+$'), '');
      // A shared title can wrap a URL in parentheses. Leave balanced
      // parentheses in paths such as Wikipedia article links.
      final opening = '('.allMatches(value).length;
      final closing = ')'.allMatches(value).length;
      for (
        var excess = closing - opening;
        excess > 0 && value.endsWith(')');
        excess--
      ) {
        value = value.substring(0, value.length - 1);
      }
      if (value.length > 4096) continue;
      final uri = Uri.tryParse(value);
      if (uri != null &&
          uri.host.isNotEmpty &&
          !uri.authority.contains('@') &&
          !uri.host.contains('%') &&
          !value.contains(r'\')) {
        return uri.toString();
      }
    }
    return null;
  }
}
