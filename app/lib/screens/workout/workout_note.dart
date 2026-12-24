/// The line of words about the set in hand: on a first workout, what to do
/// now; otherwise, as a lift comes up, why it has the numbers it has. It
/// sits with the exercise it is about, under its name.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/plan_text.dart';
import '../../logic/weight_units.dart';
import '../../logic/session_state.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../widgets/seconds_builder.dart';

/// The first workout's coaching: what the stage on show wants of you.
String _hint(WorkoutProvider wp, int nowMs) {
  // A set is waiting on its Easy/Hard answer: ask for that, not for the next
  // set — there isn't one until it's answered.
  if (wp.questionSetId.isNotEmpty) return copy.workout.hints.answer;
  // A just-done set still held in its orange countdown: you can tap reps off
  // it, and the workout hasn't moved on, so it isn't "all done" yet either.
  if (wp.askingSetId.isNotEmpty) return copy.workout.hints.resting;
  final state = stateAt(wp.stateSnapshot, nowMs);
  if (state == WorkoutState.WORKOUT_STATE_ALL_DONE ||
      wp.doneTargetSet == null) {
    return copy.workout.hints.allDone;
  }
  return switch (state) {
    WorkoutState.WORKOUT_STATE_LIFTING => copy.workout.hints.lifting,
    WorkoutState.WORKOUT_STATE_RESTING => copy.workout.hints.resting,
    WorkoutState.WORKOUT_STATE_YAPPING => copy.workout.hints.yapping,
    _ => copy.workout.hints.ready,
  };
}

/// Why [set]'s lift has the numbers it has, for as long as it is the lift
/// in hand; '' when there is nothing to say.
String _liftReason(WorkoutProvider wp, ProposedSet? set, WeightUnit unit) {
  if (set == null) return '';
  final miss = _afterMiss(wp, set, unit);
  if (miss.isNotEmpty) return miss;
  final decision = wp.logFor(set.exercise)?.decision;
  return decision == null ? '' : reasonShort(decision, unit);
}

/// What a missed set changed about [set] (the program's on_miss): its
/// lighter weight, the longer rest before it, or both; '' when nothing.
String _afterMiss(WorkoutProvider wp, ProposedSet set, WeightUnit unit) {
  if (set.missFrom.isEmpty) return '';
  final rule = wp.proposedSetById(set.missFrom)?.onMiss;
  if (rule == null) return '';
  final w = copy.workout;
  final weight = formatWeight(set.targetWeight, unit, includeUnit: true);
  final lighter = rule.fraction > 0;
  final rest = rule.restSeconds > 0;
  if (lighter && rest) return w.afterMissBoth.replaceAll('{weight}', weight);
  if (lighter) return w.afterMissLighter.replaceAll('{weight}', weight);
  return rest ? w.afterMissRest : '';
}

/// The line for the workout as it stands now; '' when there is nothing to
/// say.
String workoutNote(
  WorkoutProvider wp,
  int nowMs,
  WeightUnit unit, {
  bool sandbox = false,
}) => sandbox
    // The tutorial's: only what its own missed set did.
    ? switch (wp.doneTargetSet) {
        final set? => _afterMiss(wp, set, unit),
        null => '',
      }
    : wp.isFirstWorkout
    ? _hint(wp, nowMs)
    // A finished lift being asked about is the one in hand until then.
    : wp.asksLift
    ? ''
    : _liftReason(wp, wp.doneTargetSet, unit);

/// [workoutNote] as a line of text, kept up with the stage (a rest runs
/// out by time alone); nothing at all when there is nothing to say.
/// Not [live] (its lift no longer in hand, fading out), it keeps the last
/// thing it said rather than speak for the lift that is.
class WorkoutNote extends StatefulWidget {
  final bool live;

  const WorkoutNote({super.key, this.live = true});

  @override
  State<WorkoutNote> createState() => _WorkoutNoteState();
}

class _WorkoutNoteState extends State<WorkoutNote> {
  String _said = '';

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final unit = context.watch<SettingsProvider>().weightUnit;
    final t = context.tokens;
    return MomentsBuilder(
      moments: [wp.stateSnapshot?.restUntilMs.toInt() ?? 0],
      builder: (context, nowMs) {
        final note = widget.live
            ? workoutNote(
                wp,
                nowMs,
                unit,
                sandbox: SandboxPages.maybeOf(context) != null,
              )
            : _said;
        _said = note;
        if (note.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(
            note,
            style: TextStyle(
              fontSize: t.size.body,
              fontWeight: t.weight.medium,
              color: t.text,
            ),
          ),
        );
      },
    );
  }
}
