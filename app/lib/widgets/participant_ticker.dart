import 'package:material_ui/material_ui.dart';
import 'package:fixnum/fixnum.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/session_state.dart';
import '../logic/user_profile.dart';
import '../theme/theme_spec.dart';
import '../gen/copy.dart';
import '../logic/clock.dart';

String participantProfileEmoji(ParticipantStatus participant) {
  return normalizedProfileEmoji(participant.user.profileEmoji);
}

Color participantProfileColor(ParticipantStatus participant) {
  return profileColorFromHex(participant.user.profileColorHex);
}

ParticipantVisualStatus describeParticipantStatus(
  ParticipantStatus participant, {
  required ThemeSpec tokens,
  int? nowMs,
}) {
  nowMs ??= Clock.nowMs();
  final nextSet = participant.hasNextUpSet() ? participant.nextUpSet : null;
  // Their state is the server's snapshot of their workout, the same one
  // their own phone draws.
  final snapshot = participant.hasStateSnapshot()
      ? participant.stateSnapshot
      : null;
  // In the group, no workout started yet: picking one.
  if (!participant.hasActiveWorkout() && snapshot == null && nextSet == null) {
    return ParticipantVisualStatus(
      stateLabel: copy.workout.choosing,
      stateColor: tokens.muted,
    );
  }

  final ended =
      participant.hasActiveWorkout() &&
      participant.activeWorkout.endedAtMs != Int64.ZERO;
  // On this clock, as it would be on their phone.
  final stage = stageOf(snapshot, nowMs);
  final set = stage.state == WorkoutState.WORKOUT_STATE_LIFTING
      ? shownSet(snapshot, nextSet)
      : nextSet;
  return workoutVisualStatus(
    snapshot: snapshot,
    set: ended ? null : set,
    completedSets: participant.completedSets,
    nowMs: nowMs,
    tokens: tokens,
  );
}

/// A workout's stage as its status bar shows it, with [set] the set in
/// hand: all done when there is none left.
ParticipantVisualStatus workoutVisualStatus({
  required WorkoutStateSnapshot? snapshot,
  required ProposedSet? set,
  required Iterable<CompletedSet> completedSets,
  required int nowMs,
  required ThemeSpec tokens,
}) {
  final stage = stageOf(snapshot, nowMs);
  if (set == null || stage.state == WorkoutState.WORKOUT_STATE_ALL_DONE) {
    return ParticipantVisualStatus(
      stateLabel: copy.workout.allDone,
      stateColor: tokens.success,
    );
  }
  return ParticipantVisualStatus(
    stateLabel: stage.label,
    stateColor: stageColor(stage.state, tokens),
    proposedSet: set,
    timerText: stage.timer,
    left: switch (stage.state) {
      WorkoutState.WORKOUT_STATE_RESTING => restLeftFraction(
        completedSets,
        snapshot!.restUntilMs.toInt(),
        nowMs,
      ),
      WorkoutState.WORKOUT_STATE_LIFTING => timedSetLeftFraction(
        snapshot!,
        nowMs,
      ),
      _ => null,
    },
  );
}

class ParticipantVisualStatus {
  final String stateLabel;
  final Color stateColor;
  final ProposedSet? proposedSet;
  final String? timerText;

  /// 0..1 still to go of a rest, or of a timed set being lifted: the
  /// band's colour drains as it runs out.
  final double? left;

  const ParticipantVisualStatus({
    required this.stateLabel,
    required this.stateColor,
    this.proposedSet,
    this.timerText,
    this.left,
  });
}
