/// Light or dark: as the phone is, or as picked in Settings → Personalise.
/// Kept on this phone.
library;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class DarkMode {
  static const _key = 'schlift-dark-mode';

  static final chosen = ValueNotifier(ThemeMode.system);

  /// Read before the first frame, so the app never opens in the other.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    chosen.value =
        ThemeMode.values.asNameMap()[prefs.getString(_key)] ?? ThemeMode.system;
  }

  static Future<void> choose(ThemeMode mode) async {
    chosen.value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}
