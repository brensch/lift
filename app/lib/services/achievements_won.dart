/// Achievements as they are won: by a workout, for its summary, and by what
/// is done in the app outside one, said over whatever page is open.
library;

import '../gen/workout/v1/group.pb.dart';
import '../logic/clock.dart';
import '../widgets/gym_bro/achievement_won.dart';
import 'account_sync.dart';
import 'app_logger.dart';
import 'multiplayer_service.dart';

class AchievementsWon {
  final MultiplayerServiceWrapper _service;
  final AccountSync _sync;

  /// Done and not told to the server yet: it wasn't connected.
  final _untold = <AppMoment>[];

  /// The account last said to have opened this release of the app.
  String? _openedAs;
  bool _telling = false;

  AchievementsWon(this._service, this._sync) {
    _sync.addListener(_heard);
  }

  void dispose() => _sync.removeListener(_heard);

  static int get _offset => Clock.now().timeZoneOffset.inSeconds;

  /// The person just did [moment]: the server counts it, now or once it is
  /// connected, and what that wins is shown.
  void did(AppMoment moment) {
    _untold.add(moment);
    _tell();
  }

  void _heard() {
    if (!_sync.connected) return;
    if (_sync.userId case final user? when user != _openedAs) {
      // What the account before did is never another's.
      if (_openedAs != null) _untold.clear();
      _openedAs = user;
      _untold.add(AppMoment.APP_MOMENT_OPENED);
    }
    _tell();
  }

  Future<void> _tell() async {
    if (_telling) return;
    _telling = true;
    try {
      while (_untold.isNotEmpty && _sync.connected) {
        final won = await _service.getAchievementsWon(
          _offset,
          moment: _untold.first,
        );
        _untold.removeAt(0);
        won.forEach(showAchievementWon);
      }
    } catch (e) {
      // Told when the connection is next heard from.
      AppLogger.instance.warn('AchievementsWon', 'moment', {
        'error': e.toString(),
      });
    } finally {
      _telling = false;
    }
  }

  /// What [workoutId] won, by all the server knows, once it has the
  /// workout; null when it can't be asked.
  Future<List<Achievement>?> by(String workoutId) async {
    if (!await _sync.allSent()) return null;
    return _service.getAchievementsWon(_offset, workoutId: workoutId);
  }
}
