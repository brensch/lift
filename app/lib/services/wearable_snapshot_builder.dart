/// The watch's whole world, built from the phone's state. Both watch apps
/// render this snapshot and nothing else, so what goes in here is the
/// contract: READY / LIFTING / RESTING / YAPPING / ALL_DONE, one status
/// card (the set's weight, reps and plates, and what a tap does; or, while
/// the phone asks something, "Open phone!"), the
/// actions each state offers (Start, then Done), and the set just done for
/// the watch's few seconds of taking reps off it.
library;

import 'dart:math';

import 'package:fixnum/fixnum.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/wearable.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';
import '../logic/how_it_went.dart';
import '../logic/pace.dart';
import '../logic/plate_calculator.dart';
import '../logic/session_state.dart';
import '../logic/set_labels.dart';
import '../logic/user_profile.dart';
import '../logic/weight_units.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/workout_provider.dart';
import '../screens/workout/live_set_circle.dart';
import '../screens/workout/section_workout.dart';
import '../screens/workout/set_circle.dart';

class WearableSnapshotBuilder {
  /// What the snapshot's fields mean (`WearWorkoutSnapshot.wire_version`): the
  /// watches show only a snapshot of the version they know, and ask for an
  /// update otherwise. Raise it, and the watches' with it, only for a change
  /// that can't be a new field.
  static const wireVersion = 1;

  static WearWorkoutSnapshot? build({
    required WorkoutProvider workoutProvider,
    required MultiplayerProvider multiplayerProvider,
    required String myUserId,
    // The wearer's profile emoji, for when the next to lift is them.
    String? myEmoji,
  }) {
    final workout = workoutProvider.workout;
    if (workout == null) return null;
    final isEnded = workout.endedAtMs != Int64.ZERO;
    final hasActive = workoutProvider.hasActiveWorkout;
    if (!hasActive && !isEnded) return null;

    final stateSnapshot = workoutProvider.stateSnapshot;
    final now = workoutProvider.now;
    final nowMs = now.millisecondsSinceEpoch;
    final state = isEnded
        ? WorkoutState.WORKOUT_STATE_ALL_DONE
        : stateAt(stateSnapshot, nowMs);
    final allDone = state == WorkoutState.WORKOUT_STATE_ALL_DONE;
    final nextSet = workoutProvider.nextPendingSet;
    final proposedSets = workoutProvider.proposedSets;
    final completedSets = workoutProvider.completedSets;
    final unit = workoutProvider.weightUnit;
    final w = SectionWorkout.mine(workoutProvider, pastHold: true);

    final elapsedSeconds = _elapsedMs(workout, nowMs) ~/ 1000;

    final snapshot = WearWorkoutSnapshot(
      wireVersion: wireVersion,
      workoutId: workout.id,
      emittedAtMs: Int64(nowMs),
      state: isEnded
          ? WorkoutState.WORKOUT_STATE_ALL_DONE
          : (stateSnapshot?.state ?? WorkoutState.WORKOUT_STATE_UNSPECIFIED),
      workoutStartedAtMs: workout.startedAtMs,
      // Set while resting and yapping (the watch's rest-end haptic keys on
      // it), zero while lifting.
      restUntilMs: stateSnapshot?.restUntilMs ?? Int64.ZERO,
      liftingStartedAtMs: stateSnapshot?.liftingStartedAtMs ?? Int64.ZERO,
    );

    final actions = <WearAction>[];

    WearStatusCard card(
      ProposedSet set, {
      String stateLabel = '',
      bool asked = false,
    }) {
      // Until it is started: the phone asks for the weight, or tests you.
      // A set just done that asks how it went is answered on the watch.
      final firstTime = !asked && w.isFirstTime(set);
      final barbell =
          workoutProvider.equipmentOf(set.exercise) ==
          EquipmentKind.EQUIPMENT_KIND_BARBELL;
      final weight = set.targetWeight.toDouble();
      final bar = workoutProvider.barWeight;
      final shown = displayWeightFromPounds(weight, unit);
      final plates = barbell && !firstTime
          ? calcPlatesPerSide(shown, unit, bar: bar)
          : const <double>[];
      final heaviest = standardPlates(unit).first;
      return WearStatusCard(
        stateLabel: stateLabel,
        exerciseName: exerciseName(set.exercise),
        setLine: setLineFor(set, proposedSets),
        setText: setTextFor(set, unit),
        yappingLabel: copy.workout.yapping,
        weightText: firstTime ? '' : formatWeight(weight, unit),
        unitText: weightUnitSuffix(unit),
        repsText: firstTime ? '' : repsLabel(set, set.targetReps),
        firstTime: firstTime,
        // In place of weight × reps: the answer is on the phone.
        firstTimeText: firstTime ? copy.workout.watchFirstTimeStatus : '',
        plates: [
          for (final p in plates)
            WearPlate(
              label: plateLabel(p),
              colorHex: colorHex(workoutProvider.plateColor(p)),
              size: (p / heaviest).clamp(0.0, 1.0),
            ),
        ],
        platesText: !barbell || firstTime
            ? ''
            : isFixedBar(shown, bar: bar)
            ? copy.workout.fixedBar
            : plates.isEmpty
            ? copy.workout.emptyBar
            : '${plates.map(plateLabel).join(' · ')} ${copy.workout.watchEachSide}',
      );
    }

    // The one button logs this set: the next pending one, or on an
    // unanswered rung the set "right" would append ("{done}:0").
    final target = isEnded ? null : workoutProvider.doneTargetSet;
    // The watch shows the same stage as the phone's bar.
    final lifting = state == WorkoutState.WORKOUT_STATE_LIFTING;

    if (target != null && !allDone) {
      snapshot.youCard = card(
        target,
        stateLabel: stageOf(stateSnapshot, nowMs).label,
      );
      // A first time's set is started on the phone, which asks first:
      // nothing on the watch starts it.
      if (lifting) {
        actions.add(
          WearAction(
            type: WearActionType.WEAR_ACTION_TYPE_COMPLETE_SET,
            label: copy.workout.done,
            setId: target.id,
            reps: target.targetReps,
            actualWeight: target.targetWeight,
          ),
        );
      } else if (!w.isFirstTime(target)) {
        actions.add(
          WearAction(
            type: WearActionType.WEAR_ACTION_TYPE_START_SET,
            label: copy.workout.start,
            setId: target.id,
          ),
        );
      }
    } else if (allDone) {
      snapshot.completionSummary = _buildCompletionSummary(
        workoutProvider.summary ?? WorkoutSummary(),
        elapsedSeconds,
        unit,
      );
      if (!isEnded) {
        actions.add(
          WearAction(
            type: WearActionType.WEAR_ACTION_TYPE_END_WORKOUT,
            label: copy.workout.endWorkout,
          ),
        );
      }
    } else {
      return null;
    }

    snapshot.actions.addAll(actions);
    // The set a question asks about is the face until it is answered: its
    // lift, circles and reps, and Easy and Hard where its weight is. It
    // comes before the set up next, which may be a new lift's first,
    // waiting on the phone: that one's "Open phone!" would hide the
    // answers. A ramp's next rung only loads once it's answered, so a
    // workout of one new lift (an Empty one, say) reads all done until
    // then; the face is the asked set's all the same.
    // A rep off a set it asks about closes the question (a miss has none):
    // the set stays for more while the banner holds it, as on the phone.
    final asking = workoutProvider.watchAskingSetId;
    final questionOpen =
        asking.isNotEmpty && asking == workoutProvider.questionSetId;
    final asked = asking.isEmpty || isEnded
        ? null
        : proposedSets.where((p) => p.id == asking).firstOrNull;
    if (asked != null) {
      snapshot.youCard = card(
        asked,
        stateLabel: allDone ? '' : stageOf(stateSnapshot, nowMs).label,
        asked: true,
      )..repsText = '${workoutProvider.askingReps}';
    }
    final shown = asked ?? target;
    if (shown != null) {
      snapshot.circles.addAll(_circles(workoutProvider, w, shown));
    }
    // A timed set being lifted counts down on the watch as on the phone.
    if (lifting &&
        stateSnapshot != null &&
        stateSnapshot.hasDisplaySet() &&
        stateSnapshot.displaySet.measure == Measure.MEASURE_SECONDS) {
      snapshot.liftingTargetSeconds = stateSnapshot.displaySet.targetReps;
    }
    // A paced one counts in, then its reps, there as here.
    final pace = lifting && stateSnapshot != null
        ? paceOf(stateSnapshot)
        : null;
    if (pace != null) {
      snapshot
        ..liftingRepMs = pace.repMs
        ..liftingLeadMs = pace.leadMs
        ..liftingTargetReps = pace.target
        ..liftingOpenEnded = pace.openEnded;
    }
    // A set just done, held as the banner holds it: its reps to tap down,
    // and Easy, Perfect and Hard while it asks how it went.
    if (asking.isNotEmpty && !isEnded) {
      final q = copy.workout;
      snapshot.question = WearQuestion(
        setId: asking,
        title: questionOpen
            ? q.quickQuestion
            : stageOf(stateSnapshot, nowMs).label,
        answers: [
          if (questionOpen) ...[
            WearAnswer(
              answer: QuickAnswer.QUICK_ANSWER_EASY,
              label: q.quickEasy,
            ),
            WearAnswer(
              answer: QuickAnswer.QUICK_ANSWER_PERFECT,
              label: q.quickPerfect,
            ),
            WearAnswer(
              answer: QuickAnswer.QUICK_ANSWER_HARD,
              label: q.quickHard,
            ),
          ],
          WearAnswer(
            answer: QuickAnswer.QUICK_ANSWER_ONE_LESS,
            label: '${workoutProvider.askingReps}',
          ),
        ],
        skipLabel: q.quickSkip,
      );
    }
    final told = isEnded || asking.isNotEmpty ? null : workoutProvider.told;
    final toldUntil = workoutProvider.toldUntil;
    if (told != null && toldUntil != null) {
      final measure =
          workoutProvider.logFor(told.exercise)?.decision.measure ??
          Measure.MEASURE_UNSPECIFIED;
      snapshot.told = WearTold(
        title: '${exerciseName(told.exercise)} ${answerFace(told.answer)}'
            .trimRight(),
        text: nextTimeText(told, unit, measure),
        untilMs: Int64(toldUntil.millisecondsSinceEpoch),
      );
    }
    if (target != null && !allDone && asked == null) {
      final after = _afterTap(workoutProvider, w, target, lifting: lifting);
      if (after != null) snapshot.afterTap = after;
    }
    if (completedSets.isNotEmpty && !isEnded) {
      snapshot.lastSetEndedAtMs = completedSets
          .map((c) => c.endedAtMs)
          .reduce((a, b) => a > b ? a : b);
    }
    // Who lifts next in the session (null solo, or when nobody is).
    final nextId = computeNextToLiftUserId(
      myUserId: myUserId,
      participants: multiplayerProvider.participants,
      nowMs: nowMs,
      state: state,
      restUntilMs: (stateSnapshot?.restUntilMs ?? Int64.ZERO).toInt(),
      nextSet: nextSet,
    );
    snapshot.ambientCopy = WearAmbientCopy(
      minLeft: copy.workout.watchMinLeft,
      underAMin: copy.workout.watchUnderAMin,
      minOver: copy.workout.watchMinOver,
      restUntil: copy.workout.watchRestUntil,
    );
    // The watch says "Next" and whose turn it is, by their emoji.
    if (nextId != null) {
      snapshot.upNextText = copy.workout.watchNext;
      snapshot.upNextEmoji = nextId == myUserId
          ? normalizedProfileEmoji(myEmoji ?? '')
          : normalizedProfileEmoji(
              multiplayerProvider.participants
                      .where((p) => p.user.id == nextId)
                      .map((p) => p.user.profileEmoji)
                      .firstOrNull ??
                  '',
            );
    }

    return snapshot;
  }

  /// What a tap on [target] leads to, for the watch to show at once; null
  /// when the phone can't say before the tap.
  static WearAfterTap? _afterTap(
    WorkoutProvider workoutProvider,
    SectionWorkout w,
    ProposedSet target, {
    required bool lifting,
  }) {
    if (lifting) {
      // What a tap on a paced set comes to turns on when it is: a rep more,
      // or its start taken back. The phone says.
      if (Pace.of(target, w.liftingStartedAtMs) != null) return null;
      final rest = workoutProvider.restIfDoneMs;
      if (rest <= 0) return null;
      return WearAfterTap(
        setId: target.id,
        state: WorkoutState.WORKOUT_STATE_RESTING,
        stateLabel: copy.workout.resting,
        restMs: Int64(rest),
        circleState: WearCircleState.WEAR_CIRCLE_STATE_FULL,
        circleText: repsLabel(target, target.targetReps, done: true),
      );
    }
    // The phone asks first.
    if (w.isFirstTime(target)) return null;
    // As it would be started now: only its rhythm is read.
    final pace = Pace.of(target, 1);
    return WearAfterTap(
      setId: target.id,
      state: WorkoutState.WORKOUT_STATE_LIFTING,
      stateLabel: copy.workout.lifting,
      liftingTargetSeconds: target.measure == Measure.MEASURE_SECONDS
          ? target.targetReps
          : 0,
      liftingRepMs: pace?.repMs ?? 0,
      liftingLeadMs: pace?.leadMs ?? 0,
      liftingTargetReps: pace?.target ?? 0,
      liftingOpenEnded: pace?.openEnded ?? false,
      circleState: WearCircleState.WEAR_CIRCLE_STATE_LIFTING,
      circleText: repsLabel(target, target.targetReps),
    );
  }

  /// Whether [set]'s circle is still as the watch showed it when it was
  /// tapped: not started yet, being lifted, or done with the same reps. A
  /// tap on any other would do something else than the watch offered.
  static bool stillAsSeen(SectionWorkout w, ProposedSet set, TapSetIntent tap) {
    if (tap.seenState == WearCircleState.WEAR_CIRCLE_STATE_UNSPECIFIED) {
      return true;
    }
    final now = _wearState(LiveSetCircle.setCircleState(w, set));
    const undone = {
      WearCircleState.WEAR_CIRCLE_STATE_PENDING,
      WearCircleState.WEAR_CIRCLE_STATE_NEXT,
      WearCircleState.WEAR_CIRCLE_STATE_SKIPPED,
    };
    if (undone.contains(now)) return undone.contains(tap.seenState);
    if (now == WearCircleState.WEAR_CIRCLE_STATE_LIFTING) {
      return tap.seenState == now;
    }
    return tap.seenState == now && tap.seenText == _circleText(w, set);
  }

  /// The exercise in hand's sets as the phone's circles draw them, warmups
  /// first; a tap on one is a TapSetIntent.
  static List<WearSetCircle> _circles(
    WorkoutProvider workoutProvider,
    SectionWorkout w,
    ProposedSet target,
  ) {
    final block = workoutProvider.exerciseBlocks
        .where((b) => b.exercise == target.exercise)
        .firstOrNull;
    if (block == null) return const [];
    return [
      for (final set in block.sets)
        if (!set.cancelled)
          WearSetCircle(
            setId: set.id,
            text: _circleText(w, set),
            state: _wearState(LiveSetCircle.setCircleState(w, set)),
            warmup: set.warmup,
            countsUp: isAmrap(set),
          ),
    ];
  }

  static String _circleText(SectionWorkout w, ProposedSet set) {
    final done = w.doneFor(set.id);
    if (done != null) return repsLabel(set, done.actualReps, done: true);
    if (LiveSetCircle.setCircleState(w, set) == SetCircleState.skipped) {
      return '–';
    }
    if (w.isFirstTime(set)) return '?';
    return repsLabel(set, set.targetReps);
  }

  static WearCircleState _wearState(SetCircleState state) => switch (state) {
    SetCircleState.pending => WearCircleState.WEAR_CIRCLE_STATE_PENDING,
    SetCircleState.next => WearCircleState.WEAR_CIRCLE_STATE_NEXT,
    SetCircleState.lifting => WearCircleState.WEAR_CIRCLE_STATE_LIFTING,
    SetCircleState.full => WearCircleState.WEAR_CIRCLE_STATE_FULL,
    SetCircleState.short => WearCircleState.WEAR_CIRCLE_STATE_SHORT,
    SetCircleState.zero => WearCircleState.WEAR_CIRCLE_STATE_ZERO,
    SetCircleState.skipped => WearCircleState.WEAR_CIRCLE_STATE_SKIPPED,
  };

  /// The core's summary of the workout, rendered for the watch, over
  /// [elapsedSeconds] (still counting until the workout is ended).
  static WearCompletionSummary _buildCompletionSummary(
    WorkoutSummary summary,
    int elapsedSeconds,
    WeightUnit unit,
  ) {
    final volume = summary.totalVolume.toDouble();
    // The watch prints volume_text as sent; it never formats a weight.
    return WearCompletionSummary(
      durationText: formatDurationShort(elapsedSeconds),
      completedWorkingSets: summary.workingSets,
      volumeText: formatWeight(volume, unit, includeUnit: true),
    );
  }
}

/// How long the workout has run, in ms: to its end once ended.
int _elapsedMs(Workout workout, int nowMs) {
  final start = workout.startedAtMs.toInt();
  if (start <= 0) return 0;
  final end = workout.endedAtMs.toInt() > 0 ? workout.endedAtMs.toInt() : nowMs;
  return max(0, end - start);
}
