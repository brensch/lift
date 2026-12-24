/// A set's circle, live: drawn from the workout and wired to it. The
/// exercise list and your status box show the same circle, and a tap on
/// either does the same thing.
library;

import 'package:material_ui/material_ui.dart';

import '../../logic/tap_felt.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../gen/workout/v1/settings.pb.dart';
import '../../logic/pace.dart';
import '../../logic/session_state.dart';
import '../../logic/set_labels.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../logic/exercises.dart';
import '../../providers/workout_provider.dart';
import '../../services/app_navigation.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../widgets/common/weight_selector.dart';
import '../../widgets/dialogs/set_edit_sheet.dart';
import '../../widgets/seconds_builder.dart';
import 'rep_fill.dart';
import 'section_workout.dart';
import 'set_circle.dart';
import '../../logic/clock.dart';

class LiveSetCircle extends StatelessWidget {
  final SectionWorkout workout;
  final ProposedSet set;

  /// What a tap does in place of logging the set: opening it, on its lift's
  /// page. No long press then.
  final VoidCallback? onTap;

  const LiveSetCircle({
    super.key,
    required this.workout,
    required this.set,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final w = workout;
    final unit =
        context.watch<SettingsProvider?>()?.weightUnit ??
        WeightUnit.WEIGHT_UNIT_LB;
    final wp = w.actions;

    // The up-next circle wears the workout's state colour, like the banner.
    final nextColor = switch (w.state) {
      WorkoutState.WORKOUT_STATE_RESTING => t.resting,
      WorkoutState.WORKOUT_STATE_YAPPING => t.yapping,
      _ => t.primary,
    };

    final done = w.doneFor(set.id);
    final reps = done?.actualReps ?? set.targetReps;
    final state = setCircleState(w, set);

    final VoidCallback? onTap;
    if (this.onTap != null) {
      onTap = this.onTap;
    } else if (wp == null) {
      onTap = null;
    } else if (done == null &&
        state != SetCircleState.lifting &&
        w.isFirstTime(set)) {
      onTap = () =>
          fromBar(context, (page) => showFirstTimeDialog(page, wp, set));
    } else {
      // Felt at once, as the watch's taps are; here only, not in [tapSet],
      // which the watch's taps run too.
      onTap = () {
        tapFelt();
        tapSet(wp, w, set);
      };
    }
    SetCircle circle(
      int reps, {
      required bool got,
      bool ready = false,
      bool outlined = false,
    }) => SetCircle(
      number: reps,
      state: state,
      outlined: outlined,
      line: circleLine(w, set, state, unit),
      // Nothing known yet about a first-ever exercise; otherwise its number
      // as it counts ("8+", "30s").
      text: ready
          ? '$reps'
          : done == null && w.isFirstTime(set)
          ? '?'
          : needsLabel(set)
          ? repsLabel(set, reps, done: got)
          : null,
      nextColor: nextColor,
      small: set.warmup,
      onTap: onTap,
      // A long press opens the set's page: everything about it.
      onLongPress:
          wp == null ||
              this.onTap != null ||
              SandboxPages.maybeOf(context) != null
          ? null
          : () => fromBar(context, (page) => editSet(page, wp, set)),
    );

    // A paced one: the count-in, outlined, then its reps as they come due, the
    // circle filling through each, a step a second.
    final pace = state == SetCircleState.lifting
        ? Pace.of(set, w.liftingStartedAtMs)
        : null;
    if (pace != null) {
      return PaceBuilder(
        pace: pace,
        builder: (_, nowMs) {
          final ready = pace.countingIn(nowMs);
          final n = ready ? pace.countIn(nowMs) : pace.repsDue(nowMs);
          return RepFill(
            fill: pace.fill(nowMs),
            empty: circle(n, got: true, ready: ready, outlined: true),
            full: circle(n, got: true, ready: ready),
          );
        },
      );
    }
    // A timed set being lifted: the seconds got so far, counting up to its
    // target as the clock beside it counts down.
    if (state == SetCircleState.lifting &&
        set.measure == Measure.MEASURE_SECONDS) {
      return SecondsBuilder(
        origins: [w.liftingStartedAtMs],
        builder: (_, nowMs) => circle(
          repsGot(set, startedAtMs: w.liftingStartedAtMs, atMs: nowMs),
          got: true,
        ),
      );
    }
    return circle(reps, got: done != null);
  }

  /// What a set's circle shows: done in full, short or zero; being lifted;
  /// up next; a warmup passed; or still to do. The watch draws the same.
  static SetCircleState setCircleState(SectionWorkout w, ProposedSet set) {
    final done = w.doneFor(set.id);
    if (done != null) {
      return done.actualReps >= set.targetReps
          ? SetCircleState.full
          : done.actualReps == 0
          ? SetCircleState.zero
          : SetCircleState.short;
    }
    if (w.liftingSetId == set.id) return SetCircleState.lifting;
    if (w.nextSetId == set.id) return SetCircleState.next;
    if (w.isPassedWarmup(set)) return SetCircleState.skipped;
    return SetCircleState.pending;
  }

  /// What a screen reader calls the circle: "Set 2 of 5, 225 lb × 5, up
  /// next".
  static String circleLine(
    SectionWorkout w,
    ProposedSet set,
    SetCircleState state,
    WeightUnit unit,
  ) {
    final s = copy.workout.circleSaid;
    final done = w.doneFor(set.id);
    return s.line
        .replaceAll('{line}', setLineFor(set, w.sets))
        .replaceAll(
          '{set}',
          done == null
              ? setTextFor(set, unit)
              : repsLabel(set, done.actualReps, done: true),
        )
        .replaceAll('{state}', switch (state) {
          SetCircleState.pending => s.pending,
          SetCircleState.next => s.next,
          SetCircleState.lifting => s.lifting,
          SetCircleState.full || SetCircleState.short => s.done,
          SetCircleState.zero => s.zero,
          SetCircleState.skipped => s.skipped,
        });
  }

  /// A tap on a set's circle: a done set loses a rep (and after zero is
  /// undone), or, as many as you can, gains one; the set being lifted is
  /// done with every rep (a timed one, with the seconds got); anything else
  /// starts. The watch's taps run this
  /// too; a first-ever exercise waits on the phone, which asks for the
  /// weight first. [atMs] is the tap's moment (unix ms), now if not given.
  static Future<void> tapSet(
    WorkoutProvider wp,
    SectionWorkout w,
    ProposedSet set, {
    int? atMs,
  }) {
    final at = atMs ?? Clock.nowMs();
    final done = w.doneFor(set.id);
    if (done != null) {
      return isAmrap(set)
          ? wp.addRepToDoneSet(done.id)
          : wp.tapDoneSet(done.id);
    }
    if (w.liftingSetId == set.id) {
      if (tappedTooSoon(set, startedAtMs: w.liftingStartedAtMs, atMs: at)) {
        return Future.value();
      }
      if (takesStartBack(set, startedAtMs: w.liftingStartedAtMs, atMs: at)) {
        return wp.takeStartBack(set.id, startedAtMs: w.liftingStartedAtMs);
      }
      return wp.completeSet(
        set.id,
        repsGot(set, startedAtMs: w.liftingStartedAtMs, atMs: at),
        set.targetWeight,
        completedAtMs: at,
      );
    }
    return wp.startSet(set.id, startedAtMs: at);
  }
}

/// First time doing an exercise: give the weight you lift (the working sets
/// start there, warmups first) or let the calibration sets work it out.
Future<void> showFirstTimeDialog(
  BuildContext context,
  WorkoutProvider wp,
  ProposedSet set,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FirstTimeDialog(wp: wp, set: set),
  );
}

class _FirstTimeDialog extends StatefulWidget {
  final WorkoutProvider wp;
  final ProposedSet set;

  const _FirstTimeDialog({required this.wp, required this.set});

  @override
  State<_FirstTimeDialog> createState() => _FirstTimeDialogState();
}

class _FirstTimeDialogState extends State<_FirstTimeDialog> {
  /// Where the ramp starts, in lb: its first set as planned, or wherever
  /// the user moves it.
  late double _weightLb = widget.set.targetWeight;

  bool get _barbell =>
      widget.wp.equipmentOf(widget.set.exercise) ==
      EquipmentKind.EQUIPMENT_KIND_BARBELL;

  /// The ramp from the weight picked: its first set moved there when it
  /// isn't the planned one, then started. Right first time, it's one set.
  Future<void> _test() async {
    Navigator.pop(context);
    if (_weightLb != widget.set.targetWeight) {
      await widget.wp.adjustExerciseWeight(widget.set.exercise, _weightLb);
    }
    await widget.wp.startSet(widget.set.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final w = copy.workout;
    final name = exerciseName(widget.set.exercise);
    final unit = context.watch<SettingsProvider>().weightUnit;
    final label = TextStyle(
      fontSize: t.size.bodyLg,
      fontWeight: t.weight.heavy,
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      // The dialog's corners clip the selector's lines, which run edge to
      // edge as they do in the sheets; the title and the button are inset.
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                w.firstTimeTitle.replaceAll('{exercise}', name),
                style: TextStyle(
                  fontSize: t.size.titleLg,
                  fontWeight: t.weight.heavy,
                  color: t.text,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Where the ramp starts: as planned, or moved.
            WeightSelector(
              weightLb: _weightLb,
              stepLb: widget.wp.weightStepOf(widget.set.exercise),
              barbell: _barbell,
              dumbbells: widget.wp.dumbbellsOf(widget.set.exercise),
              onChanged: (lb) => setState(() => _weightLb = lb),
            ),
            const SizedBox(height: 16),
            Container(
              height: 56,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: FilledButton(
                onPressed: _weightLb > 0 ? _test : null,
                child: Text(
                  w.firstTimeTest.replaceAll(
                    '{weight}',
                    formatWeight(_weightLb, unit, includeUnit: true),
                  ),
                  style: label,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
