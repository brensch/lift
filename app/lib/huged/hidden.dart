/// Whether an account has put a year's band away from Home on this device. The
/// year stays on their own page.
library;

import 'package:shared_preferences/shared_preferences.dart';

abstract final class HugedHidden {
  static String _key(int year, String? userId) =>
      'huged_put_away.$year.${userId ?? ''}';

  static Future<bool> has(int year, String? userId) async =>
      (await SharedPreferences.getInstance()).getBool(_key(year, userId)) ??
      false;

  static Future<void> hide(int year, String? userId) async =>
      (await SharedPreferences.getInstance()).setBool(_key(year, userId), true);
}
