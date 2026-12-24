/// Whether an account has been shown a walkthrough on this device, one flag
/// per account for each.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// The walkthroughs: of home, and of the workout page.
enum Tutorial {
  home('tutorial_seen_v1'),
  workout('workout_tutorial_seen_v1');

  const Tutorial(this._key);

  final String _key;
}

class TutorialSeen {
  static String _keyOf(Tutorial tutorial, String userId) =>
      '${tutorial._key}.$userId';

  /// Marks [userId] as seen and reports whether they already were — one step,
  /// so two screens racing cannot both decide to show it.
  static Future<bool> checkAndMark(
    String userId, {
    Tutorial tutorial = Tutorial.home,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool(_keyOf(tutorial, userId)) ?? false;
    if (!seen) await prefs.setBool(_keyOf(tutorial, userId), true);
    return seen;
  }
}
