import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_android/shared_preferences_android.dart';

import 'push_models.dart';

/// A small string key-value store, so tests can swap in memory.
abstract class PushKeyValue {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
  Future<void> remove(String key);
}

/// In-memory [PushKeyValue] for tests.
class MemoryKeyValue implements PushKeyValue {
  MemoryKeyValue([Map<String, String>? initial]) : values = {...?initial};
  final Map<String, String> values;

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}

/// [PushKeyValue] over SharedPreferencesAsync.
class PrefsKeyValue implements PushKeyValue {
  PrefsKeyValue(this._prefs);

  /// Kept out of Android backup: the installation ID must belong to this one
  /// install, or a backup restored on a second phone would claim the first
  /// phone's row. Android backs up only FlutterSharedPreferences.xml (see
  /// res/xml/backup_rules.xml), and this file has another name.
  factory PrefsKeyValue.deviceOnly() => PrefsKeyValue(
    SharedPreferencesAsync(
      options: const SharedPreferencesAsyncAndroidOptions(
        backend: SharedPreferencesAndroidBackendLibrary.SharedPreferences,
        originalSharedPreferencesOptions: AndroidSharedPreferencesStoreOptions(
          fileName: 'primeshows_push',
        ),
      ),
    ),
  );

  /// The app's main preferences file, which Android backs up: used for the
  /// user's choices (opt-out), which should survive a reinstall.
  factory PrefsKeyValue.backedUp() => PrefsKeyValue(
    SharedPreferencesAsync(
      options: const SharedPreferencesAsyncAndroidOptions(
        backend: SharedPreferencesAndroidBackendLibrary.SharedPreferences,
        // Without a name Android would use the default preferences file,
        // which is not in the backup rules.
        originalSharedPreferencesOptions: AndroidSharedPreferencesStoreOptions(
          fileName: 'FlutterSharedPreferences',
        ),
      ),
    ),
  );

  final SharedPreferencesAsync _prefs;

  @override
  Future<String?> getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// What the push service keeps on the device.
class PushStore {
  PushStore({required PushKeyValue device, required PushKeyValue choices})
    : _device = device,
      _choices = choices;

  final PushKeyValue _device;
  final PushKeyValue _choices;

  static const String _installationKey = 'push_installation_id_v1';
  static const String _snapshotKey = 'push_last_sync_v1';
  static const String _optOutKey = 'push_opt_out_v1';
  static const String _askedKey = 'push_permission_asked_v1';
  static const String _pendingDeactivateKey = 'push_pending_deactivate_v1';

  String? _installationId;

  /// A random ID for this install, made once. It is not derived from the
  /// device (no IMEI, Android ID or advertising ID).
  Future<String> installationId() async {
    final cached = _installationId;
    if (cached != null) return cached;
    final stored = await _device.getString(_installationKey);
    if (stored != null && isValidInstallationId(stored)) {
      return _installationId = stored;
    }
    final fresh = newInstallationId();
    await _device.setString(_installationKey, fresh);
    return _installationId = fresh;
  }

  Future<SyncSnapshot?> lastSync() async {
    final raw = await _device.getString(_snapshotKey);
    if (raw == null) return null;
    try {
      return SyncSnapshot.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  Future<void> saveSync(SyncSnapshot snapshot) =>
      _device.setString(_snapshotKey, jsonEncode(snapshot.toJson()));

  Future<void> clearSync() => _device.remove(_snapshotKey);

  /// A new installation ID, after the server refused the old one.
  Future<String> resetInstallationId() async {
    final fresh = newInstallationId();
    await _device.setString(_installationKey, fresh);
    await clearSync();
    return _installationId = fresh;
  }

  /// A deactivation that couldn't reach the server yet.
  Future<bool> pendingDeactivate() async =>
      await _device.getString(_pendingDeactivateKey) == '1';

  Future<void> setPendingDeactivate(bool value) => value
      ? _device.setString(_pendingDeactivateKey, '1')
      : _device.remove(_pendingDeactivateKey);

  Future<bool> optedOut() async => await _choices.getString(_optOutKey) == '1';

  Future<void> setOptedOut(bool value) =>
      value ? _choices.setString(_optOutKey, '1') : _choices.remove(_optOutKey);

  Future<bool> permissionAsked() async =>
      await _choices.getString(_askedKey) == '1';

  Future<void> markPermissionAsked() => _choices.setString(_askedKey, '1');

  /// A random version 4 UUID from a secure random source.
  @visibleForTesting
  static String newInstallationId([Random? random]) {
    final r = random ?? Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Same rule as the server (TokenManager.gs).
  static bool isValidInstallationId(String id) => _uuid.hasMatch(id);
}
