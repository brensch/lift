/// Pure session/workout-state logic: a snapshot's state on this clock,
/// participant ordering, and the client-side "who lifts next" derivation.
/// No Flutter imports.
library;

import 'package:material_ui/material_ui.dart' show Color;
import '../theme/theme_spec.dart';
import 'dart:math';

import 'package:fixnum/fixnum.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/group.pb.dart';
import 'pace.dart';
import 'set_labels.dart' show isAmrap;

/// Whole seconds counted up over a span of [ms]: a second shows once it
/// has passed.
int secondsUp(int ms) => max(0, ms) ~/ 1000;

/// Whole seconds counted down over [ms] still to go: the last second shows
/// until it has run out.
int secondsDown(int ms) => (max(0, ms) + 999) ~/ 1000;

/// How long from [nowMs] until a clock counting up from, or down to, any of
/// [origins] (unix ms) shows another second: each clock turns over on its
/// own origin's second, not the time of day's. Null with no origin.
int? msToNextSecond(int nowMs, Iterable<int> origins) {
  int? soonest;
  for (final origin in origins) {
    final wait = 1000 - (nowMs - origin) % 1000;
    if (soonest == null || wait < soonest) soonest = wait;
  }
  return soonest;
}

/// The moments a workout's stage clock counts from ([stageOf]): the set's
/// start (lifting, and a timed set's end, whole seconds after it) and the
/// rest end (resting down to it, yapping up from it).
List<int> stageOrigins(WorkoutStateSnapshot? snapshot) => [
  if (snapshot != null && snapshot.liftingStartedAtMs != Int64.ZERO)
    snapshot.liftingStartedAtMs.toInt(),
  if (snapshot != null && snapshot.restUntilMs != Int64.ZERO)
    snapshot.restUntilMs.toInt(),
];

String formatRestClock(int seconds) {
  final m = seconds.abs() ~/ 60;
  final s = seconds.abs() % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatElapsedClock(int totalSeconds) {
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// A duration in hours and minutes: "1h 5m", "45m".
String formatDurationShort(int totalSeconds) {
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

/// A workout's time, or a part of it, to the second while it is short:
/// "48s", "2m 48s"; from ten minutes on as [formatDurationShort] has it.
/// A short session's lifting and rest never read "0m".
String formatDurationSummary(int totalSeconds) {
  if (totalSeconds >= 600) return formatDurationShort(totalSeconds);
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  if (minutes == 0) return '${seconds}s';
  return seconds == 0 ? '${minutes}m' : '${minutes}m ${seconds}s';
}

/// A long total as hours and minutes, compact: "385:53h".
String formatHoursMinutes(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;
  return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}h';
}

/// A snapshot's state on this clock. The snapshot is from the last change,
/// so a rest it says is running may have run out since: that is yapping.
WorkoutState stateAt(WorkoutStateSnapshot? snapshot, int nowMs) {
  final state = snapshot?.state ?? WorkoutState.WORKOUT_STATE_UNSPECIFIED;
  if (state == WorkoutState.WORKOUT_STATE_RESTING &&
      snapshot!.restUntilMs.toInt() <= nowMs) {
    return WorkoutState.WORKOUT_STATE_YAPPING;
  }
  return state;
}

/// How long after a rest's end the in-app cue still plays. Later than this
/// (the app was suspended through it) the OS notification already rang.
const restEndCueWindowMs = 2000;

/// Whether a rest that has run out ended just now, so the in-app sound and
/// haptic are for it, not for one that ended while the app was away.
bool restEndedJustNow(WorkoutStateSnapshot snapshot, int nowMs) =>
    nowMs - snapshot.restUntilMs.toInt() <= restEndCueWindowMs;

/// Whether the seconds of the timed set being lifted ran out just now, as
/// [restEndedJustNow] for a rest.
bool timedSetEndedJustNow(WorkoutStateSnapshot snapshot, int nowMs) {
  final end = timedSetEndMs(snapshot);
  return end != null && nowMs >= end && nowMs - end <= restEndCueWindowMs;
}

/// A workout's stage as every status line says it (your bar, a partner's
/// bar, the watch): its state on this clock ([stateAt]), the label, and the
/// clock. Lifting counts up from Start (a timed set counts down from its
/// seconds instead), resting down to the rest end, yapping up from it;
/// ready and all done have no clock.
({WorkoutState state, String label, String? timer}) stageOf(
  WorkoutStateSnapshot? snapshot,
  int nowMs,
) {
  final state = stateAt(snapshot, nowMs);
  final restEnd = snapshot?.restUntilMs.toInt() ?? 0;
  return switch (state) {
    WorkoutState.WORKOUT_STATE_LIFTING => (
      state: state,
      label: paceOf(snapshot!)?.countingIn(nowMs) ?? false
          ? copy.workout.getReady
          : copy.workout.lifting,
      timer: formatRestClock(
        timedSetLeft(snapshot, nowMs) ??
            secondsUp(nowMs - snapshot.liftingStartedAtMs.toInt()),
      ),
    ),
    WorkoutState.WORKOUT_STATE_RESTING => (
      state: state,
      label: copy.workout.resting,
      timer: formatRestClock(secondsDown(restEnd - nowMs)),
    ),
    WorkoutState.WORKOUT_STATE_YAPPING => (
      state: state,
      label: copy.workout.yapping,
      timer: formatRestClock(secondsUp(nowMs - restEnd)),
    ),
    WorkoutState.WORKOUT_STATE_ALL_DONE => (
      state: state,
      label: copy.workout.allDone,
      timer: null,
    ),
    _ => (
      state: WorkoutState.WORKOUT_STATE_READY,
      label: copy.workout.ready,
      timer: null,
    ),
  };
}

/// The pace of the set being lifted; null with none.
Pace? paceOf(WorkoutStateSnapshot snapshot) =>
    snapshot.state == WorkoutState.WORKOUT_STATE_LIFTING &&
        snapshot.hasDisplaySet()
    ? Pace.of(snapshot.displaySet, snapshot.liftingStartedAtMs.toInt())
    : null;

/// When a timed set being lifted runs out, or a paced one's last rep is due
/// (unix ms). Null for any other set.
int? timedSetEndMs(WorkoutStateSnapshot snapshot) {
  if (!snapshot.hasDisplaySet()) return null;
  final pace = paceOf(snapshot);
  if (pace != null) return pace.endMs;
  final set = snapshot.displaySet;
  if (set.measure != Measure.MEASURE_SECONDS || set.targetReps <= 0) {
    return null;
  }
  return snapshot.liftingStartedAtMs.toInt() + set.targetReps * 1000;
}

/// A timed or paced set being lifted: the whole seconds it has left (at least 0). Null
/// for any other set.
int? timedSetLeft(WorkoutStateSnapshot snapshot, int nowMs) {
  final end = timedSetEndMs(snapshot);
  return end == null ? null : secondsDown(end - nowMs);
}

/// What [set], started at [startedAtMs], has come to by [atMs]: a timed set's
/// whole seconds so far, up to what it asks for, or past it when it is as
/// long as they can (an hour at most: one forgotten); a paced set's reps, as
/// its pace has them ([Pace.repsAt]). Any other set, and one started later
/// than the clock now says, is done with every rep.
int repsGot(ProposedSet set, {required int startedAtMs, required int atMs}) =>
    atMs >= startedAtMs && Pace.of(set, startedAtMs) != null
    ? min(Pace.of(set, startedAtMs)!.repsAt(atMs), 1000)
    : set.measure == Measure.MEASURE_SECONDS &&
          startedAtMs > 0 &&
          atMs >= startedAtMs
    ? min(secondsUp(atMs - startedAtMs), isAmrap(set) ? 3600 : set.targetReps)
    : set.targetReps;

/// Whether a tap at [atMs] on the set being lifted, started at
/// [startedAtMs], is the second of a double tap on Start: a timed or paced
/// set not a second old isn't done, so the tap does nothing.
bool tappedTooSoon(
  ProposedSet set, {
  required int startedAtMs,
  required int atMs,
}) =>
    (set.measure == Measure.MEASURE_SECONDS ||
        Pace.of(set, startedAtMs) != null) &&
    startedAtMs > 0 &&
    atMs >= startedAtMs &&
    atMs - startedAtMs < 1000;

/// Whether a tap at [atMs] takes the start back: a paced set with no rep
/// done yet, in its count-in or just after it.
bool takesStartBack(
  ProposedSet set, {
  required int startedAtMs,
  required int atMs,
}) => atMs >= startedAtMs && Pace.of(set, startedAtMs)?.repsAt(atMs) == 0;

/// How much of a timed set being lifted is still to go, 0..1, as
/// [restLeftFraction] for a rest. Null for any other set.
double? timedSetLeftFraction(WorkoutStateSnapshot snapshot, int nowMs) {
  final end = timedSetEndMs(snapshot);
  if (end == null) return null;
  final total = end - snapshot.liftingStartedAtMs.toInt();
  return ((end - nowMs) / total).clamp(0.0, 1.0);
}

/// The set a workout shows: the snapshot's, else the next one up.
ProposedSet? shownSet(WorkoutStateSnapshot? snapshot, ProposedSet? nextUp) =>
    snapshot != null && snapshot.hasDisplaySet() ? snapshot.displaySet : nextUp;

/// When a lifter is due at the rack: their rest end, past or not, or now
/// with no rest running. Null while lifting (on the rack, not waiting for
/// it), when all done, or with no set left.
int? scheduledStartMs({
  required WorkoutState state,
  required int restUntilMs,
  required bool hasNextSet,
  required int nowMs,
}) {
  if (!hasNextSet ||
      state == WorkoutState.WORKOUT_STATE_ALL_DONE ||
      state == WorkoutState.WORKOUT_STATE_LIFTING) {
    return null;
  }
  return restUntilMs > 0 ? restUntilMs : nowMs;
}

/// A partner's [scheduledStartMs]; null once their workout has ended.
int? participantScheduledStartMs(
  ParticipantStatus participant, {
  required int nowMs,
}) {
  if (participant.hasActiveWorkout() &&
      participant.activeWorkout.endedAtMs != Int64.ZERO) {
    return null;
  }
  final snapshot = participant.hasStateSnapshot()
      ? participant.stateSnapshot
      : null;
  return scheduledStartMs(
    state: stateAt(snapshot, nowMs),
    restUntilMs: snapshot?.restUntilMs.toInt() ?? 0,
    hasNextSet: participant.hasNextUpSet(),
    nowMs: nowMs,
  );
}

String participantDisplayName(ParticipantStatus participant) {
  final name = participant.user.name.trim();
  if (name.isNotEmpty) return name;
  final id = participant.user.id.trim();
  if (id.isNotEmpty) return id;
  return 'Unknown';
}

/// How much of a rest is still to go, 0..1: from the last set's Done to
/// [restUntilMs]. Null when there's no rest to measure.
double? restLeftFraction(
  Iterable<CompletedSet> completedSets,
  int restUntilMs,
  int nowMs,
) {
  if (completedSets.isEmpty || restUntilMs <= 0) return null;
  final start = completedSets.map((c) => c.endedAtMs.toInt()).reduce(max);
  final total = restUntilMs - start;
  if (total <= 0) return null;
  return ((restUntilMs - nowMs) / total).clamp(0.0, 1.0);
}

int compareParticipantsByNextWorkout(
  ParticipantStatus a,
  ParticipantStatus b, {
  required int nowMs,
}) {
  final aScheduled = participantScheduledStartMs(a, nowMs: nowMs);
  final bScheduled = participantScheduledStartMs(b, nowMs: nowMs);
  if (aScheduled != null && bScheduled != null && aScheduled != bScheduled) {
    return aScheduled.compareTo(bScheduled);
  }
  if (aScheduled != null && bScheduled == null) return -1;
  if (aScheduled == null && bScheduled != null) return 1;

  final nameCompare = participantDisplayName(
    a,
  ).toLowerCase().compareTo(participantDisplayName(b).toLowerCase());
  if (nameCompare != 0) return nameCompare;
  return a.user.id.compareTo(b.user.id);
}

/// Returns the userId of whoever is "next to lift" across all session members:
/// of those waiting (not lifting, not finished), the earliest scheduled start.
/// Tiebreak: lexicographic userId. Null when nobody else is in the session.
String? computeNextToLiftUserId({
  required String? myUserId,
  required List<ParticipantStatus> participants,
  required int nowMs,
  required WorkoutState state,
  required int restUntilMs,
  required ProposedSet? nextSet,
}) {
  final others = participants.where(
    (p) => p.user.id.isNotEmpty && p.user.id != myUserId,
  );
  if (others.isEmpty) return null;

  String? bestId;
  int? bestStart;

  bool isCandidate(String uid, int start) {
    final b = bestId;
    final bs = bestStart;
    if (b == null || bs == null) return true;
    if (start != bs) return start < bs;
    return uid.compareTo(b) < 0;
  }

  for (final p in others) {
    final start = participantScheduledStartMs(p, nowMs: nowMs);
    if (start == null) continue;
    if (isCandidate(p.user.id, start)) {
      bestId = p.user.id;
      bestStart = start;
    }
  }

  if (myUserId != null && myUserId.isNotEmpty) {
    final myStart = scheduledStartMs(
      state: state,
      restUntilMs: restUntilMs,
      hasNextSet: nextSet != null,
      nowMs: nowMs,
    );
    if (myStart != null && isCandidate(myUserId, myStart)) {
      bestId = myUserId;
      bestStart = myStart;
    }
  }

  return bestId;
}

/// The colour of a stage's label, one per state, wherever it's shown.
Color stageColor(WorkoutState state, ThemeSpec t) => switch (state) {
  WorkoutState.WORKOUT_STATE_LIFTING => t.lifting,
  WorkoutState.WORKOUT_STATE_RESTING => t.resting,
  WorkoutState.WORKOUT_STATE_YAPPING => t.yapping,
  WorkoutState.WORKOUT_STATE_ALL_DONE => t.success,
  _ => t.ready,
};

/// Minutes and seconds (hours too past the hour), for the big clocks.
String clockText(int seconds) => seconds >= 3600
    ? formatElapsedClock(seconds)
    : formatRestClock(max(0, seconds));
