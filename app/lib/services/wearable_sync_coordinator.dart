import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import 'package:fixnum/fixnum.dart';

import '../gen/workout/v1/wearable.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../screens/workout/live_set_circle.dart';
import '../screens/workout/section_workout.dart';
import 'wearable_bridge_service.dart';
import 'wearable_snapshot_builder.dart';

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

  /// Intents that arrived before the workout was loaded.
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
  final Set<String> _handledIntentIds = <String>{};
  bool _workoutEverLoaded = false;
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
    _intentSub = _bridgeService.intentStream.listen((intent) async {
      await _handleIntent(intent);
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

  /// Heart rate for the workout under way is kept. For any other (one that
  /// is over, or another than this phone's), the watch is still tracking
  /// a workout that isn't: it is told what is under way, so it stops.
  void _takeSensorBatch(WearSensorBatch batch) {
    final workout = _workoutProvider.workout;
    if (workout != null && batch.workoutId == workout.id) {
      if (_workoutProvider.hasActiveWorkout) {
        _workoutProvider.ingestWearHeartRateBatch(batch);
      }
      return;
    }
    if (batch.workoutId.isEmpty ||
        batch.workoutId == _endCommandSentForWorkoutId ||
        !_toldOver.add(batch.workoutId)) {
      return;
    }
    if (workout != null) {
      // Another workout is on show: the watch moves on to it.
      _publishSnapshot(force: true);
    } else {
      unawaited(_tellWatchEnded(batch.workoutId));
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
    if (!_workoutEverLoaded && _workoutProvider.hasActiveWorkout) {
      _workoutEverLoaded = true;
      unawaited(_replayPendingIntents());
    }
    // When the workout becomes ended, tell the watch to stop its HK session (exactly once).
    // The phone cannot end the watch's session directly — this dedicated, guaranteed-delivery
    // command is the reliable way to stop it, independent of the snapshot pipeline.
    if (_workoutProvider.isWorkoutEnded &&
        workoutId != null &&
        _endCommandSentForWorkoutId != workoutId) {
      _endCommandSentForWorkoutId = workoutId;
      _noWorkout = _ended(workoutId);
      unawaited(_bridgeService.endWatchWorkout(workoutId));
    }
    _publishSnapshot();
  }

  Future<void> _handleIntent(WearIntent intent) async {
    if (!_workoutProvider.hasActiveWorkout) {
      // Workout not loaded yet — queue for replay.
      _pendingIntents.add(intent);
      return;
    }
    await _executeIntent(intent);
  }

  /// One at a time, in the order the watch sent them: a set's start must
  /// land before its completion.
  Future<void> _replayPendingIntents() async {
    final intents = List<WearIntent>.from(_pendingIntents);
    _pendingIntents.clear();
    for (final intent in intents) {
      await _executeIntent(intent);
    }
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
  /// the watch estimates it); null, so the provider takes now, when unset or
  /// further from now than a tap's delivery takes. A watch whose estimate is
  /// off would otherwise move a set by as much: a rest started minutes ago.
  static int? _tapMs(Int64 atMs, {int? nowMs}) {
    final at = atMs.toInt();
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (at <= 0 || at < now - tapDeliveryMs || at > now + 1000) return null;
    return at;
  }

  /// The longest a tap's intent takes to reach the phone: sent as it
  /// happens, never queued.
  static const tapDeliveryMs = 10000;

  @visibleForTesting
  static int? tapMs(Int64 atMs, {required int nowMs}) =>
      _tapMs(atMs, nowMs: nowMs);

  Future<void> _executeIntent(WearIntent intent) async {
    final workoutId = _workoutProvider.workout?.id;
    if (workoutId == null) return;
    if (intent.intentId.isEmpty) return;
    if (!_handledIntentIds.add(intent.intentId)) return;

    _inFlightIntents++;
    try {
      if (intent.hasStartSet() && intent.startSet.workoutId == workoutId) {
        await _workoutProvider.startSet(
          intent.startSet.setId,
          startedAtMs: _tapMs(intent.startSet.startedAtMs),
        );
      } else if (intent.hasCompleteSet() &&
          intent.completeSet.workoutId == workoutId) {
        await _workoutProvider.completeSet(
          intent.completeSet.setId,
          intent.completeSet.reps,
          intent.completeSet.actualWeight,
          completedAtMs: _tapMs(intent.completeSet.completedAtMs),
        );
      } else if (intent.hasTapSet() && intent.tapSet.workoutId == workoutId) {
        // A circle tapped on the watch: what a tap on the phone's does.
        final set = _workoutProvider.proposedSets
            .where((s) => s.id == intent.tapSet.setId)
            .firstOrNull;
        if (set != null) {
          await LiveSetCircle.tapSet(
            _workoutProvider,
            SectionWorkout.mine(_workoutProvider),
            set,
            atMs: _tapMs(intent.tapSet.atMs),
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
    final ended = _noWorkout.deepCopy()
      ..emittedAtMs = Int64(DateTime.now().millisecondsSinceEpoch);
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
      );
    } else if (_accountRead) {
      // No workout under way, in the account itself: a watch still in one
      // ends it, and asking again is answered the same.
      if (!force && _watchToldNone) return;
      snapshot = _noWorkout.deepCopy()
        ..emittedAtMs = Int64(DateTime.now().millisecondsSinceEpoch);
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
