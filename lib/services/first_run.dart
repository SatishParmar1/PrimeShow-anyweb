import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a user has already seen: the intro pages and each showcase tour.
///
/// Stored in the same SharedPreferences file as the saved links, so Android
/// backup restores it with them: someone who reinstalls is not shown the
/// intro again.
class FirstRun {
  FirstRun._();

  static const String _introKey = 'intro_seen_v1';

  /// Tours, each shown once.
  static const String lobbyEmptyTour = 'tour_lobby_empty_v1';
  static const String lobbyTour = 'tour_lobby_v1';
  static const String shellTour = 'tour_shell_v1';

  static SharedPreferences? _prefs;

  /// Call once before the app starts.
  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('FirstRun: storage unavailable ($e)');
    }
  }

  /// When storage can't be read, treat everything as seen rather than show
  /// the intro on every start.
  static bool get introSeen => _prefs?.getBool(_introKey) ?? _prefs == null;

  static Future<void> markIntroSeen() async => _prefs?.setBool(_introKey, true);

  static bool tourSeen(String tour) => _prefs?.getBool(tour) ?? _prefs == null;

  static Future<void> markTourSeen(String tour) async =>
      _prefs?.setBool(tour, true);
}
