import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import 'package:fixnum/fixnum.dart';

import '../gen/workout/v1/wearable.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/session_state.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../screens/workout/live_set_circle.dart';
import '../screens/workout/section_workout.dart';
import 'app_logger.dart';
import 'wearable_bridge_service.dart';
import 'wearable_snapshot_builder.dart';
import '../logic/clock.dart';

class WearableSyncCoordinator {
  final WorkoutProvider _workoutProvider;
  final MultiplayerProvider _multiplayerProvider;
  // The unit and plate colours every weight on the watch is drawn in.
  final SettingsProvider _settingsProvider;
  final WearableBridgeService _bridgeService;
  final String Function() _myUserId;
  final String Function() _myEmoji;

  StreamSubscription? _intentSub;
  StreamSubscription? _sensorSub;
  AppLifecycleListener? _lifecycle;

  /// Intents that arrived before the account was read.
  final List<WearIntent> _pendingIntents = [];

  /// Heart-rate batches that arrived before the account was read (a cold
  /// start mid-workout), by batch id: the bridge has already acked them, so
  /// the watch will not send them again.
  final Map<String, WearSensorBatch> _pendingSensorBatches = {};

  /// What the watch is told while no workout is under way (nor one just
  /// ended on show): the last workout it was told ended, ended, so a watch
  /// still on it stops (and an Apple Watch keeps it locked as ended); with
  /// none told yet, [noWorkoutId] ended. A watch reads any ended snapshot
  /// (all done, nothing left to end) as the end of the workout it has,
  /// whatever its id, so a watch left in a workout that is over ends it.
  WearWorkoutSnapshot _noWorkout = _ended(noWorkoutId);

  /// The workout id of the ended snapshot sent when no workout this phone
  /// knows of has ended. Not empty: an Apple Watch from before it draws an
  /// empty face for a snapshot with no workout id, not its idle screen.
  @visibleForTesting
  static const noWorkoutId = 'none';

  /// Workouts a watch was heard on (its heart rate) while the phone had
  /// another or none, and so told are over: once each.
  final Set<String> _toldOver = <String>{};

  /// Whether the last thing the watch was sent says no workout is under
  /// way on it: an ended one, or none. Saying it again waits for a reason
  /// (the app opened again, a watch heard on a workout that's over).
  bool _watchToldNone = false;

  /// When a watch was last told a workout is over (unix ms), and how soon it
  /// is told again if it goes on sending heart rate for it.
  int _toldOverAtMs = 0;
  static const _tellAgainMs = 10000;

  /// How long late heart rate is gathered before it is saved.
  @visibleForTesting
  static const lateHeartRateWait = Duration(seconds: 2);
  final Set<String> _handledIntentIds = <String>{};

  /// The latest intent dealt with: each snapshot says so, the watch's answer.
  String _lastIntentId = '';
  Uint8List? _lastPublishedSnapshotKey;
  String? _lastWorkoutId;
  // Workout id we've already told the watch to end, so we send the dedicated end command
  // exactly once when a workout finishes (phone- or watch-initiated).
  String? _endCommandSentForWorkoutId;
  // Suppresses dedupe-skips and unsolicited publishes (e.g. a session update
  // arriving) while an intent is mid-flight. Otherwise a stale unsolicited publish
  // can clear the watch's pending state on pre-mutation data, and a dedupe hit
  // against a previously-published identical snapshot can drop the post-mutation
  // reply entirely — leaving the watch to wait out its safety timeout.
  int _inFlightIntents = 0;

  WearableSyncCoordinator({
    required WorkoutProvider workoutProvider,
    required MultiplayerProvider multiplayerProvider,
    required SettingsProvider settingsProvider,
    required WearableBridgeService bridgeService,
    required String Function() myUserId,
    required String Function() myEmoji,
  }) : _workoutProvider = workoutProvider,
       _multiplayerProvider = multiplayerProvider,
       _settingsProvider = settingsProvider,
       _bridgeService = bridgeService,
       _myUserId = myUserId,
       _myEmoji = myEmoji;

  Future<void> init() async {
    _intentSub = _bridgeService.intentStream.listen((intent) {
      _handleIntent(intent);
    });

    _sensorSub = _bridgeService.sensorBatchStream.listen((batch) {
      if (!_accountRead) {
        _pendingSensorBatches[batch.batchId] = batch;
        return;
      }
      _takeSensorBatch(batch);
    });

    _workoutProvider.addListener(_onWorkoutChanged);
    _multiplayerProvider.addListener(_publishSnapshot);
    _settingsProvider.addListener(_publishSnapshot);
    // Opened again: the watch may have gone on with a workout this phone
    // ended, or never heard of (the app killed before it told the watch).
    // It hears what the account has under way, or that nothing is.
    _lifecycle = AppLifecycleListener(
      onResume: () => _publishSnapshot(force: true),
    );
    _publishSnapshot();
  }

  /// Whether the account has been read: until then, no workout under way
  /// means nothing yet, not that there is none.
  bool get _accountRead => _workoutProvider.home != null;

  /// Heart rate for the workout under way is kept, and joins its workout if
  /// that is over: the watch sends its last as it hears of the end, or all it
  /// kept while out of reach. It may also still be tracking it, so it is told
  /// what is under way, and stops.
  void _takeSensorBatch(WearSensorBatch batch) {
    final workout = _workoutProvider.workout;
    final shown = workout != null && batch.workoutId == workout.id;
    if (shown && _workoutProvider.hasActiveWorkout) {
      _workoutProvider.ingestWearHeartRateBatch(batch);
      return;
    }
    if (batch.workoutId.isEmpty) return;
    _keepLate(batch);
    if (shown ||
        batch.workoutId == _endCommandSentForWorkoutId ||
        !_toldOver.add(batch.workoutId)) {
      // Told before, but perhaps out of reach then.
      if (Clock.nowMs() - _toldOverAtMs >= _tellAgainMs) {
        _toldOverAtMs = Clock.nowMs();
        _publishSnapshot(force: true);
      }
      return;
    }
    _toldOverAtMs = Clock.nowMs();
    if (workout != null) {
      // Another workout is on show: the watch moves on to it.
      _publishSnapshot(force: true);
    } else {
      unawaited(_tellWatchEnded(batch.workoutId));
    }
  }

  /// Readings for workouts that are over, by workout, until [_lateTimer]:
  /// each save records the workout's heart rate whole, so a backlog that
  /// comes as many batches is saved as one.
  final Map<String, List<WorkoutHeartRatePoint>> _late = {};
  Timer? _lateTimer;

  void _keepLate(WearSensorBatch batch) {
    (_late[batch.workoutId] ??= []).addAll(batch.heartRate);
    _lateTimer ??= Timer(lateHeartRateWait, _saveLate);
  }

  void _saveLate() {
    _lateTimer = null;
    final late = Map.of(_late);
    _late.clear();
    for (final MapEntry(key: workoutId, value: samples) in late.entries) {
      unawaited(_workoutProvider.saveLateHeartRate(workoutId, samples));
    }
  }

  void _onWorkoutChanged() {
    final workoutId = _workoutProvider.workout?.id;
    final previousId = _lastWorkoutId;
    if (previousId != workoutId) {
      _handledIntentIds.clear();
      _lastWorkoutId = workoutId;
    }
    // The workout on show went away unfinished (discarded here, or ended or
    // discarded on another device): the watch is still tracking it. A
    // workout that ended while on show was already told (below).
    if (previousId != null &&
        workoutId == null &&
        _endCommandSentForWorkoutId != previousId) {
      unawaited(_tellWatchEnded(previousId));
    }
    if (_accountRead) _replayPendingSensorBatches();
    if (_accountRead || _workoutProvider.hasActiveWorkout) {
      _replayPendingIntents();
    }
    // When the workout becomes ended, tell the watch to stop its HK session (exactly once).
    // The phone cannot end the watch's session directly — this dedicated, guaranteed-delivery
    // command is the reliable way to stop it, independent of the snapshot pipeline.
    if (_workoutProvider.isWorkoutEnded &&
        workoutId != null &&
        _endCommandSentForWorkoutId != workoutId) {
      _endCommandSentForWorkoutId = workoutId;
      _toldOverAtMs = Clock.nowMs();
      _noWorkout = _ended(workoutId);
      unawaited(_bridgeService.endWatchWorkout(workoutId));
    }
    _publishSnapshot();
  }

  /// The intents taken so far, done: the next waits for it.
  Future<void> _intentsDone = Future.value();

  void _handleIntent(WearIntent intent) {
    if (!_workoutProvider.hasActiveWorkout && !_accountRead) {
      // Not read yet whether one is under way: kept until it is.
      _pendingIntents.add(intent);
      return;
    }
    // Those kept come first: taps are taken in order.
    _replayPendingIntents();
    _enqueueIntent(intent);
  }

  /// One at a time, in the order the watch sent them: a set's start must
  /// land before its completion, and what a tap on a circle does is read
  /// from what the one before it left. An Apple Watch that couldn't reach
  /// the phone sends all it kept at once.
  void _enqueueIntent(WearIntent intent) {
    _intentsDone = _intentsDone.then((_) => _executeIntent(intent)).catchError((
      Object e,
    ) {
      AppLogger.instance.error('Wear', 'a watch intent failed', {
        'error': e.toString(),
      });
    });
  }

  void _replayPendingIntents() {
    if (_pendingIntents.isEmpty) return;
    final intents = List<WearIntent>.from(_pendingIntents);
    _pendingIntents.clear();
    intents.forEach(_enqueueIntent);
  }

  void _replayPendingSensorBatches() {
    if (_pendingSensorBatches.isEmpty) return;
    final batches = _pendingSensorBatches.values.toList();
    _pendingSensorBatches.clear();
    for (final batch in batches) {
      _takeSensorBatch(batch);
    }
  }

  /// The tap's moment an intent carries (unix ms on the phone's clock, as
  /// the watch estimates it), however late it arrives: an Apple Watch keeps
  /// a tap until it can reach the phone. Null, so the provider takes now,
  /// when unset (an older watch), ahead of now, or before [sinceMs], which
  /// it can't have been: the watch's estimate is off.
  @visibleForTesting
  static int? tapMs(Int64 atMs, {required int sinceMs, required int nowMs}) {
    final at = atMs.toInt();
    if (at <= 0 || at < sinceMs || at > nowMs + 1000) return null;
    return at;
  }

  /// [tapMs] for the workout under way: not before it began or, with
  /// [setId] the set being lifted, before that set did.
  int? _tapMs(Int64 atMs, {String? setId}) {
    final workout = _workoutProvider.workout;
    if (workout == null) return null;
    final lifting = setId != null && workout.liftingSetId == setId;
    return tapMs(
      atMs,
      sinceMs: (lifting ? workout.liftingStartedAtMs : workout.startedAtMs)
          .toInt(),
      nowMs: Clock.nowMs(),
    );
  }

  Future<void> _executeIntent(WearIntent intent) async {
    if (intent.intentId.isEmpty) return;
    final workoutId = _workoutProvider.workout?.id;
    if (workoutId == null || !_workoutProvider.hasActiveWorkout) {
      // No workout to take it: the watch is a workout behind, and is told.
      if (intent.hasCueing()) return;
      _lastIntentId = intent.intentId;
      _publishSnapshot(force: true);
      return;
    }
    if (!_handledIntentIds.add(intent.intentId)) return;
    if (intent.hasCueing()) {
      // Said every few seconds of a paced set: it changes nothing on the
      // watch, so there is nothing to answer.
      if (intent.cueing.workoutId == workoutId) {
        _workoutProvider.watchCueing(
          intent.cueing.setId,
          intent.cueing.startedAtMs.toInt(),
        );
      }
      return;
    }

    _inFlightIntents++;
    final took = Stopwatch()..start();
    try {
      if (intent.hasStartSet() && intent.startSet.workoutId == workoutId) {
        await _workoutProvider.startSet(
          intent.startSet.setId,
          startedAtMs: _tapMs(intent.startSet.startedAtMs),
        );
      } else if (intent.hasCompleteSet() &&
          intent.completeSet.workoutId == workoutId) {
        final done = intent.completeSet;
        final workout = _workoutProvider.workout;
        final at = _tapMs(done.completedAtMs, setId: done.setId);
        // The watch sends a timed or paced set's target: it is done with
        // what it came to, as on the phone, or, with no rep of a paced one
        // done, its start is taken back.
        final timed = workout?.liftingSetId != done.setId
            ? null
            : _workoutProvider.proposedSets
                  .where(
                    (s) =>
                        s.id == done.setId &&
                        (s.measure == Measure.MEASURE_SECONDS || s.repMs > 0),
                  )
                  .firstOrNull;
        final startedAtMs = workout?.liftingStartedAtMs.toInt() ?? 0;
        final atMs = at ?? Clock.nowMs();
        if (timed != null &&
            !tappedTooSoon(timed, startedAtMs: startedAtMs, atMs: atMs) &&
            takesStartBack(timed, startedAtMs: startedAtMs, atMs: atMs)) {
          await _workoutProvider.takeStartBack(
            timed.id,
            startedAtMs: startedAtMs,
          );
        } else if (timed == null ||
            !tappedTooSoon(timed, startedAtMs: startedAtMs, atMs: atMs)) {
          await _workoutProvider.completeSet(
            done.setId,
            timed == null
                ? done.reps
                : repsGot(timed, startedAtMs: startedAtMs, atMs: atMs),
            done.actualWeight,
            completedAtMs: at,
          );
        }
      } else if (intent.hasTapSet() && intent.tapSet.workoutId == workoutId) {
        // A circle tapped on the watch: what a tap on the phone's does.
        final set = _workoutProvider.proposedSets
            .where((s) => s.id == intent.tapSet.setId)
            .firstOrNull;
        final mine = SectionWorkout.mine(_workoutProvider);
        // One that has moved on since the watch drew it is left alone: the
        // answer shows the watch how it is.
        if (set != null &&
            WearableSnapshotBuilder.stillAsSeen(mine, set, intent.tapSet)) {
          await LiveSetCircle.tapSet(
            _workoutProvider,
            mine,
            set,
            atMs: _tapMs(intent.tapSet.atMs, setId: set.id),
          );
        }
      } else if (intent.hasAnswerQuestion() &&
          intent.answerQuestion.workoutId == workoutId) {
        // The banner's question answered on the watch.
        await _workoutProvider.answerQuick(
          intent.answerQuestion.setId,
          intent.answerQuestion.answer,
        );
      } else if (intent.hasEndWorkout() &&
          intent.endWorkout.workoutId == workoutId) {
        await _workoutProvider.endWorkout(
          endedAtMs: _tapMs(intent.endWorkout.endedAtMs),
        );
      }
    } finally {
      _inFlightIntents--;
      _lastIntentId = intent.intentId;
      AppLogger.instance.info('Wear', 'a watch tap taken', {
        'tap': intent.whichIntent().name,
        'ms': took.elapsedMilliseconds,
      });
      // Force-publish the post-mutation snapshot as the reply, bypassing the
      // content-dedupe guard. This is the watch's "ack" — it MUST land even if
      // the serialized content happens to equal a previously-published snapshot.
      _publishSnapshot(force: true);
    }
  }

  /// Signing out ends what the watch is tracking: the workout belongs to the
  /// account that is leaving. Call before the workout is cleared.
  Future<void> signOut() async {
    final workoutId = _workoutProvider.workout?.id;
    _pendingIntents.clear();
    _pendingSensorBatches.clear();
    _lateTimer?.cancel();
    _lateTimer = null;
    _late.clear();
    // Tell the watch the workout ended first (this sets the once-only guard
    // synchronously, before any await, so a concurrent provider.clear() can't
    // end it a second time), then forget the held snapshot so a watch can't be
    // answered with this account's workout after sign-out.
    if (workoutId != null) {
      await _tellWatchEnded(workoutId);
    }
    // The next account tells the watch of its own, not of this one's.
    _noWorkout = _ended(noWorkoutId);
    _toldOver.clear();
    _lastPublishedSnapshotKey = null;
    await _bridgeService.clearSnapshot();
  }

  /// An ALL_DONE snapshot with no End action is what both watches read as
  /// ended; iOS also gets its dedicated end command for the HealthKit
  /// session. Recorded first, so it is sent once per workout.
  Future<void> _tellWatchEnded(String workoutId) async {
    _endCommandSentForWorkoutId = workoutId;
    _noWorkout = _ended(workoutId);
    final ended = _noWorkout.deepCopy()..emittedAtMs = Int64(Clock.nowMs());
    _lastPublishedSnapshotKey = _snapshotPublishKey(ended);
    _watchToldNone = true;
    await _bridgeService.publishSnapshot(ended);
    await _bridgeService.endWatchWorkout(workoutId);
  }

  static WearWorkoutSnapshot _ended(String workoutId) => WearWorkoutSnapshot(
    wireVersion: WearableSnapshotBuilder.wireVersion,
    workoutId: workoutId,
    state: WorkoutState.WORKOUT_STATE_ALL_DONE,
  );

  /// Whether [snapshot] leaves a watch with no workout under way: an ended
  /// one (all done, nothing left to end).
  static bool _saysNone(WearWorkoutSnapshot snapshot) =>
      snapshot.state == WorkoutState.WORKOUT_STATE_ALL_DONE &&
      !snapshot.actions.any(
        (a) => a.type == WearActionType.WEAR_ACTION_TYPE_END_WORKOUT,
      );

  Future<void> dispose() async {
    _lifecycle?.dispose();
    _lateTimer?.cancel();
    _workoutProvider.removeListener(_onWorkoutChanged);
    _multiplayerProvider.removeListener(_publishSnapshot);
    _settingsProvider.removeListener(_publishSnapshot);
    await _intentSub?.cancel();
    await _sensorSub?.cancel();
  }

  void _publishSnapshot({bool force = false}) {
    // Suppress unsolicited (non-forced) publishes while an intent is mid-flight.
    // Otherwise a session update that lands between "intent received"
    // and "mutation committed" would publish a pre-mutation snapshot, which the
    // watch would treat as the reply and clear its pending state on stale data.
    if (!force && _inFlightIntents > 0) return;

    final userId = _myUserId();
    if (userId.isEmpty) return;

    final WearWorkoutSnapshot? snapshot;
    if (_workoutProvider.hasActiveWorkout || _workoutProvider.isWorkoutEnded) {
      snapshot = WearableSnapshotBuilder.build(
        workoutProvider: _workoutProvider,
        multiplayerProvider: _multiplayerProvider,
        myUserId: userId,
        myEmoji: _myEmoji(),
      )?..lastIntentId = _lastIntentId;
    } else if (_accountRead) {
      // No workout under way, in the account itself: a watch still in one
      // ends it, and asking again is answered the same.
      if (!force && _watchToldNone) return;
      snapshot = _noWorkout.deepCopy()
        ..emittedAtMs = Int64(Clock.nowMs())
        ..lastIntentId = _lastIntentId;
    } else {
      return;
    }

    if (snapshot == null) return;
    final snapshotKey = _snapshotPublishKey(snapshot);
    final last = _lastPublishedSnapshotKey;
    if (!force && last != null && listEquals(last, snapshotKey)) return;
    _lastPublishedSnapshotKey = snapshotKey;
    _watchToldNone = _saysNone(snapshot);
    unawaited(_bridgeService.publishSnapshot(snapshot));
  }

  /// The snapshot's bytes without what changes every second: compared as
  /// they are, not made into a string first.
  Uint8List _snapshotPublishKey(WearWorkoutSnapshot snapshot) {
    final normalized = snapshot.deepCopy()..emittedAtMs = Int64.ZERO;
    return normalized.writeToBuffer();
  }
}
