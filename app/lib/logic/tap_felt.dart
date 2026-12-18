import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The feel of a set tap, as the watch's tap is felt: one of the phone's
/// own haptics, picked in Settings → Tap feel and kept on this phone. The
/// phone says which it has (`feel/TapFeel.kt`, `TapFeelPlugin.swift`).
class TapFeel {
  TapFeel._();

  static const _channel = MethodChannel('schlift/tap_feel');
  static const _key = 'schlift-tap-feel';

  /// No feel at all.
  static const none = 'none';

  /// Ours, played the same on every phone: two full taps, as Android's
  /// reject.
  static const _default = 'double_knock';

  /// The one picked.
  static final chosen = ValueNotifier<String>(_default);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    chosen.value = prefs.getString(_key) ?? _default;
  }

  static Future<void> choose(String feel) async {
    chosen.value = feel;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, feel);
  }

  /// The feels this phone has, the page's list; none where it has none.
  static Future<List<String>> available() async {
    try {
      return [...?await _channel.invokeListMethod<String>('available')];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  /// Plays [feel]: the picked one when not given.
  static void play([String? feel]) {
    final f = feel ?? chosen.value;
    if (f == none) return;
    unawaited(
      _channel
          .invokeMethod<bool>('play', {'feel': f})
          .catchError((Object _) => false),
    );
  }
}

/// A set tap, felt.
void tapFelt() => TapFeel.play();
