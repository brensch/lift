/// The alerts for what ends while someone trains: a rest, a timed set, a
/// Time page timer. All of them go this one way, so none behaves unlike
/// the others.
///
/// One of two rings for each, never both. On screen the app gives the cue
/// and nothing is booked. Off screen it is booked with the phone, which
/// rings on time whatever has become of the app, and the app says nothing.
/// Only where the phone may be late with it (no exact alarms) does the app,
/// if it is still running, have the phone show it on time.
library;

import '../logic/clock.dart';
import '../logic/session_state.dart';
import 'notification_service.dart';

/// What to say when it ends, and when that is.
typedef Ending = ({NotificationKind kind, int atMs, String title, String body});

class EndAlerts {
  EndAlerts({
    required this.sound,
    required this.cue,
    required bool onScreen,
    required bool booking,
  }) : _onScreen = onScreen,
       _booking = booking;

  /// The rest sound picked: every one of these rings with it.
  final String Function() sound;

  /// The app's own cue.
  final void Function(NotificationKind kind) cue;

  /// Those still running, by their notification's id.
  final _running = <int, Ending>{};

  /// The booked ones, which may have rung since.
  final _booked = <int>{};

  /// When the last of each id ended, so that a late word of it running
  /// (the core's answer, asked for just before) doesn't start it again.
  final _over = <int, int>{};

  /// The ids this run has said anything about. Before that, one may still be
  /// booked by the last run, which the phone closed.
  final _told = <int>{};

  bool _onScreen;
  int _backAtMs = 0;

  bool _booking;

  /// [id] is running and ends as [ending] says: new, or changed.
  void running(int id, Ending ending) {
    if (_running[id] == ending || _over[id] == ending.atMs) return;
    final last = _running[id];
    _running[id] = ending;
    // One already over may be ringing now, and is left to.
    if (_booking && ending.atMs > Clock.nowMs()) {
      _told.add(id);
      _book(id, ending);
    } else {
      _gone(id, last);
    }
  }

  /// [id] was stopped, or cut short. One that ran out off screen is
  /// ringing now, and is left to.
  void stopped(int id) {
    _gone(id, _running.remove(id));
  }

  /// [last] of [id] is no more: its booking goes, unless it is ringing now.
  void _gone(int id, Ending? last) {
    final first = _told.add(id);
    if (last != null) {
      if (last.atMs > Clock.nowMs()) _takeBack(id);
    } else if (first) {
      NotificationService.takeBackBooked(id);
    }
  }

  /// [id] may have run out. If it has: the cue, if it is the app's to give.
  /// It isn't for one the phone rang, before the app was back on screen, nor
  /// for one found out about long after (the app was asleep).
  void ranOut(int id) {
    final ending = _running[id];
    if (ending == null || ending.atMs > Clock.nowMs()) return;
    _running.remove(id);
    _over[id] = ending.atMs;
    if (!_onScreen) {
      NotificationService.ringLate(id);
      return;
    }
    // The phone rings on the whole second.
    final phoneMs = ending.atMs ~/ 1000 * 1000;
    final late = Clock.nowMs() - ending.atMs;
    if (phoneMs < _backAtMs || late > restEndCueWindowMs) return;
    _takeBack(id);
    cue(ending.kind);
  }

  /// The workout is over, and all of it with it. The phone's are taken back
  /// with the workout's status ([NotificationService.cancelWorkout]).
  void clear() {
    _running.clear();
    _booked.clear();
    _over.clear();
  }

  /// The app came on screen or left it, and whether the phone is to have
  /// them booked: from when it leaves, or on an iPhone a little before.
  void moved({required bool onScreen, required bool booking}) {
    if (onScreen && !_onScreen) _backAtMs = Clock.nowMs();
    _onScreen = onScreen;
    if (booking == _booking) return;
    _booking = booking;
    if (booking) {
      _running.forEach(_book);
    } else {
      // The app has the cue again: they go, rung or not.
      final ids = {..._booked, ..._running.keys};
      ids.forEach(_takeBack);
    }
  }

  void _book(int id, Ending e) {
    _booked.add(id);
    NotificationService.book(
      id: id,
      kind: e.kind,
      atMs: e.atMs,
      title: e.title,
      body: e.body,
      sound: sound(),
    );
  }

  void _takeBack(int id) {
    _booked.remove(id);
    NotificationService.takeBack(id);
  }
}
