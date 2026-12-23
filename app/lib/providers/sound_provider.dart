import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/audio.dart';
import '../services/notification_kinds.dart';

class SoundProvider extends ChangeNotifier {
  String _currentPreset = defaultSoundPreset;
  final SoundPlayer _player = SoundPlayer();

  String get currentPreset => _currentPreset;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // An id the app no longer offers falls back to the default.
    _currentPreset = knownSoundPreset(prefs.getString('schlift-rest-sound'));
    notifyListeners();
  }

  Future<void> setPreset(String preset) async {
    _currentPreset = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('schlift-rest-sound', preset);
    await NotificationKinds.sync();
    notifyListeners();
  }

  Future<void> reset() async {
    _currentPreset = defaultSoundPreset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('schlift-rest-sound');
    notifyListeners();
  }

  Future<void> playCurrentSound() async {
    await _player.play(_currentPreset);
  }

  /// A paced set's tick, made ready, and played.
  Future<void> prepareTick() => _player.prepareTick();
  Future<void> playTick() => _player.tick();

  Future<void> playPreview(String preset) async {
    await _player.play(preset);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}
