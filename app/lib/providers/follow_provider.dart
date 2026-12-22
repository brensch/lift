/// Doing a session partner's workout with them, and following it.
///
/// From Home, a partner's workout starts as a one-off of yours: their name
/// for it, their lifts in their order, their supersets and each lift's
/// count of working sets, every lift planned by your own programme (its
/// weight and reps are yours). While you follow them, each change they
/// make to its shape (a lift added, removed or moved, a superset made or
/// split, a lift's sets added or dropped) is made to yours, by this
/// phone, with the same writes your own taps make. Their weights, reps
/// and the sets they log never touch yours.
///
/// Whom you follow is this phone's, not the account's: it is about this
/// live session, which the server and your other devices know nothing
/// of. It is kept on the phone, so a reopened app catches up to their
/// shape, and dropped when the workout is no longer theirs and yours.
library;

import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart' show isWorkingSet;
import '../logic/session_state.dart' show participantDisplayName;
import '../logic/workout_shape.dart';
import '../services/error_modal_service.dart';
import '../widgets/dialogs/break_up_dialog.dart';
import 'multiplayer_provider.dart';
import 'workout_provider.dart';

/// The most working sets a lift can be given (the core's
/// MAX_WORKING_SETS).
const _maxWorkingSets = 20;

class FollowProvider extends ChangeNotifier {
  final WorkoutProvider _workout;
  final MultiplayerProvider _session;

  /// Asked before an edit of your own breaks off following [username]:
  /// whether to break up. The break-up dialog, by default.
  final Future<bool> Function(String username) _ask;

  FollowProvider(
    this._workout,
    this._session, {
    Future<bool> Function(String username)? ask,
  }) : _ask = ask ?? _askOnScreen {
    _workout.addListener(_changed);
    _session.addListener(_changed);
    unawaited(_restore());
  }

  static Future<bool> _askOnScreen(String username) async {
    final context = ErrorModalService.rootNavigatorKey.currentContext;
    if (context == null) return true;
    return breakUpDialog(context, username);
  }

  static const _key = 'follow_v1';

  /// Your workout that follows ('' when none does).
  String _mine = '';

  /// Whom it follows, their name, and their workout.
  String _userId = '';
  String _name = '';
  String _theirs = '';

  /// Their shape as last made yours; null until it first is (a start, or
  /// the app reopened), when yours catches up to it.
  WorkoutShape? _seen;

  /// Their workout has been on show since this app opened: once it isn't,
  /// they've left it, or the session.
  bool _heard = false;

  bool _disposed = false;

  bool get isFollowing => _mine.isNotEmpty;

  /// Whom your workout follows: their name, or null.
  String? get followingName => isFollowing ? _name : null;

  /// Who I follow, as the session shows them now; null when I follow no
  /// one or they're off show.
  ParticipantStatus? get followed => isFollowing
      ? _session.participants.where((p) => p.user.id == _userId).firstOrNull
      : null;

  /// The partners on show with a workout under way, each a workout to do
  /// with them.
  List<ParticipantStatus> get partnersTraining => [
    for (final p in _session.participants)
      if (p.activeWorkoutId.isNotEmpty &&
          p.activeWorkout.endedAtMs.isZero &&
          shapeOf(p).lifts.isNotEmpty)
        p,
  ];

  /// [partner]'s workout's shape.
  static WorkoutShape shapeOf(ParticipantStatus partner) => WorkoutShape.of(
    partner.proposedSets,
    WorkoutShape.doneIds(partner.completedSets),
  );

  /// Each partner's workout planned as yours would start: by their lifts.
  final Map<String, (List<String>, TemplatePlan)> _plans = {};
  final Set<String> _planning = {};

  /// [partner]'s workout planned by your programme; null until it is.
  /// Their lifts your programme doesn't have are not in it.
  TemplatePlan? planFor(ParticipantStatus partner) {
    final lifts = shapeOf(partner).lifts;
    final planned = _plans[partner.user.id];
    if (planned != null && listEquals(planned.$1, lifts)) return planned.$2;
    unawaited(_plan(partner.user.id, lifts));
    return planned?.$2;
  }

  Future<void> _plan(String userId, List<String> lifts) async {
    final key = '$userId ${lifts.join(',')}';
    if (!_planning.add(key)) return;
    try {
      final plan = await _workout.planTemplate(lifts);
      if (_disposed) return;
      _plans[userId] = (lifts, plan);
      notifyListeners();
    } catch (_) {
      // Shown without numbers; Start still plans it.
    } finally {
      _planning.remove(key);
    }
  }

  /// Start [partner]'s workout as yours, and follow it. The new workout's
  /// id, or null when it didn't start.
  Future<String?> start(ParticipantStatus partner) async {
    final id = await _workout.startWorkout(
      partner.activeWorkout.name,
      exercises: shapeOf(partner).lifts,
    );
    if (id == null || _disposed) return id;
    _mine = id;
    _userId = partner.user.id;
    _name = participantDisplayName(partner);
    _theirs = partner.activeWorkoutId;
    _seen = null;
    _heard = false;
    _workout.beforeShapeEdit = _mayEdit;
    notifyListeners();
    unawaited(_save());
    // Their supersets (and anything changed since): the first catch-up.
    _changed();
    return id;
  }

  /// Stop following: your workout carries on as yours.
  void stop() {
    if (!isFollowing) return;
    _mine = _userId = _name = _theirs = '';
    _seen = null;
    if (_workout.beforeShapeEdit == _mayEdit) _workout.beforeShapeEdit = null;
    unawaited(_forget());
    if (!_disposed) notifyListeners();
  }

  Future<bool> _mayEdit() async {
    if (!isFollowing) return true;
    final breakUp = await _ask(_name);
    if (breakUp) stop();
    return breakUp;
  }

  bool _busy = false;
  bool _again = false;

  /// The partners training as Home last heard of them: who, which
  /// workout, and its name and lifts, which is all their chips show.
  String _training = '';

  void _changed() {
    if (_disposed) return;
    final training = [
      for (final p in partnersTraining)
        '${p.user.id} ${p.activeWorkoutId} ${p.activeWorkout.name} '
            '${shapeOf(p).lifts.join(',')}',
    ].join('\n');
    if (training != _training) {
      _training = training;
      notifyListeners();
    }
    if (!isFollowing) return;
    if (_busy) {
      _again = true;
      return;
    }
    unawaited(_run());
  }

  Future<void> _run() async {
    _busy = true;
    try {
      do {
        _again = false;
        await _follow();
      } while (_again && isFollowing && !_disposed);
    } finally {
      _busy = false;
    }
  }

  /// One look at them and at your workout: stop if either is over, else
  /// make a change of theirs yours.
  Future<void> _follow() async {
    final workout = _workout.workout;
    // Not loaded yet: wait for it.
    if (workout == null) return;
    if (workout.id != _mine || !workout.endedAtMs.isZero) return stop();
    final partner = _session.participants
        .where((p) => p.user.id == _userId)
        .firstOrNull;
    if (partner == null) {
      // Gone from the session; or, just reopened, not heard of yet.
      if (_heard) stop();
      return;
    }
    // Just reopened, the session comes before what each is doing in it.
    if (!_heard && partner.activeWorkoutId.isEmpty) return;
    _heard = true;
    if (partner.activeWorkoutId != _theirs ||
        !partner.activeWorkout.endedAtMs.isZero) {
      return stop();
    }
    final theirs = shapeOf(partner);
    if (theirs == _seen) return;
    // Seen before it is made: a change that can't be made is not tried
    // again and again.
    _seen = theirs;
    await _becomes(theirs);
  }

  WorkoutShape get _shape => WorkoutShape.of(
    _workout.proposedSets,
    WorkoutShape.doneIds(_workout.completedSets),
  );

  /// Your workout made [theirs]'s shape, as far as your lifts go.
  Future<void> _becomes(WorkoutShape theirs) async {
    var mine = _shape;
    // Taken out by them: what you've left of it.
    for (final lift in mine.lifts) {
      if (!theirs.lifts.contains(lift) && mine.pending.contains(lift)) {
        await _workout.removeExercise(lift, mirrored: true);
      }
    }
    mine = _shape;
    // Put in by them, those your programme has.
    final missing = [
      for (final lift in theirs.lifts)
        if (!mine.lifts.contains(lift)) lift,
    ];
    if (missing.isNotEmpty) {
      final known = {
        for (final p in (await _workout.planTemplate(missing)).plans)
          p.decision.exercise,
      };
      final adding = [
        for (final lift in missing)
          if (known.contains(lift)) lift,
      ];
      if (adding.isNotEmpty && isFollowing) {
        await _workout.addPrescribedExercises(adding, mirrored: true);
      }
    }
    if (!isFollowing) return;
    mine = _shape;
    // In their order.
    final order = [
      for (final lift in theirs.lifts)
        if (mine.lifts.contains(lift)) lift,
    ];
    final now = [
      for (final lift in mine.lifts)
        if (order.contains(lift)) lift,
    ];
    if (!listEquals(order, now)) {
      await _workout.reorderExercises([
        ...order,
        for (final lift in mine.lifts)
          if (!order.contains(lift)) lift,
      ], mirrored: true);
    }
    if (!isFollowing) return;
    // Their supersets, of your lifts with sets to do.
    mine = _shape;
    final want = [
      for (final g in theirs.groups)
        [
          for (final lift in g)
            if (mine.pending.contains(lift)) lift,
        ],
    ].where((g) => g.length >= 2).toList();
    bool among(List<List<String>> groups, List<String> g) =>
        groups.any((other) => listEquals(other, g));
    final have = [
      for (final g in mine.groups)
        [
          for (final lift in g)
            if (mine.pending.contains(lift)) lift,
        ],
    ].where((g) => g.isNotEmpty).toList();
    final split = [
      for (final g in have)
        if (!among(want, g)) ...g,
    ];
    if (split.isNotEmpty) {
      await _workout.ungroupExercises(split, mirrored: true);
    }
    for (final g in want) {
      if (!isFollowing) return;
      if (!among(have, g) || split.any(g.contains)) {
        await _workout.groupExercises(g, mirrored: true);
      }
    }
    await _countsBecome(theirs);
  }

  /// Each lift's working sets made as many as theirs: those you've done
  /// stay, so never fewer than that. Its weight and reps stay yours.
  Future<void> _countsBecome(WorkoutShape theirs) async {
    final mine = _shape;
    for (final lift in mine.lifts) {
      if (!isFollowing) return;
      final want = theirs.sets[lift] ?? 0;
      final have = mine.sets[lift] ?? 0;
      // Either of you still ramping: no working sets to count yet.
      if (want <= 0 || have <= 0) continue;
      final target = max(
        want.clamp(1, _maxWorkingSets),
        mine.doneSets[lift] ?? 0,
      );
      if (target == have) continue;
      if (target < have) {
        // The last of those to do go; the rest are left as you have them.
        final toDo = _toDo(lift);
        await _workout.planSets([
          for (final set in toDo.skip(max(0, toDo.length - (have - target))))
            SetPlan(proposedSetId: set.id, cancelled: true),
        ]);
        continue;
      }
      final weight = _workingWeight(lift);
      if (weight == null) continue;
      await _workout.adjustExerciseWeight(
        lift,
        weight,
        sets: target,
        mirrored: true,
      );
    }
  }

  /// [lift]'s working sets in your workout, in order.
  List<ProposedSet> _working(String lift) =>
      _workout.proposedSets
          .where((s) => s.exercise == lift && !s.cancelled && isWorkingSet(s))
          .toList()
        ..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));

  /// Those of them still to do.
  List<ProposedSet> _toDo(String lift) {
    final done = WorkoutShape.doneIds(_workout.completedSets);
    return [
      for (final set in _working(lift))
        if (!done.contains(set.id)) set,
    ];
  }

  /// [lift]'s working weight in your workout, as its sets to do have it
  /// (what you've changed it to since the ones done), or its last done
  /// with none left: the weight a plain working set has (a back-off's,
  /// over its share).
  double? _workingWeight(String lift) {
    final toDo = _toDo(lift);
    final working = toDo.isNotEmpty ? toDo : _working(lift).reversed.toList();
    if (working.isEmpty) return null;
    final plain = working.where((s) => s.fraction <= 0 || s.fraction == 1);
    final set = plain.isNotEmpty ? plain.first : working.first;
    final share = set.fraction > 0 ? set.fraction : 1.0;
    return set.targetWeight / share;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [_mine, _userId, _name, _theirs]);
  }

  Future<void> _forget() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Following from before the app was closed: caught up once both your
  /// workout and they are back.
  Future<void> _restore() async {
    final kept = (await SharedPreferences.getInstance()).getStringList(_key);
    if (kept == null || kept.length != 4 || _disposed || isFollowing) return;
    _mine = kept[0];
    _userId = kept[1];
    _name = kept[2];
    _theirs = kept[3];
    _workout.beforeShapeEdit = _mayEdit;
    notifyListeners();
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _workout.removeListener(_changed);
    _session.removeListener(_changed);
    if (_workout.beforeShapeEdit == _mayEdit) _workout.beforeShapeEdit = null;
    super.dispose();
  }
}
