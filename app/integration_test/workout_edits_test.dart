// Everything about a workout under way can be changed in the app: a lift's
// rest, two lifts made a superset from the lift's sheet,
// one set changed from a long press on its circle, and the rest running
// now made longer or ended from a tap on the band.
//
// Premise: as in skip_warmups, the history is seeded first, so the session
// opens on known weights rather than a calibration ramp.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/widgets/dialogs/sheet_stepper.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('workout — rest, supersets and one set, changed mid-way', (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'workout_edits');
    final username = 'edits_${Clock.nowMs()}';

    /// The + of the stepper labelled [label], in the sheet open.
    Finder plusOf(String label) => find.descendant(
      of: find.widgetWithText(SheetStepper, label),
      matching: find.byIcon(AppIcons.add),
    );

    await s.run(() async {
      await s.launch();
      await s.signIn(username);
      await s.doWorkoutInApp('Seeded session', [
        for (final lift in Scenario.defaultTemplateLifts) MapEntry(lift, 95.0),
      ]);
      final api = await s.api.login(username);
      final performed = await s.eventually(() => api.hasPerformed('squat'));
      if (!performed) {
        throw StateError('the seeded session did not mark Squat performed');
      }

      await s.startWorkoutFromHome();
      final blocks = s.workout.exerciseBlocks;
      expect(blocks.length, greaterThanOrEqualTo(2));
      final first = blocks[0].exercise;
      final second = blocks[1].exercise;
      bool undone(ProposedSet set) =>
          !set.cancelled && !s.workout.isSetDone(set.id);
      // Its working sets and the warmup straight before them: the rests
      // between warmups are their own.
      List<ProposedSet> rested() {
        final sets = [
          for (final x in s.workout.proposedSets)
            if (undone(x) && x.exercise == first) x,
        ];
        return sets.sublist(sets.lastIndexWhere((x) => x.warmup));
      }

      // The first lift's rest, from its sheet: the other lifts keep theirs.
      Map<String, int> restsOfOthers() => {
        for (final x in s.workout.proposedSets)
          if (undone(x) && x.exercise != first) x.id: x.restSeconds,
      };
      final others = restsOfOthers();
      final restBefore = blocks[0].workingSets.first.restSeconds;
      await s.tap(find.byTooltip(copy.workoutPage.weightAndReps).first);
      await s.tap(plusOf(copy.adjustWeight.rest));
      await s.shot('Rest for the lift');
      await s.tap(find.text(copy.keep.today).last);
      await s.eventually(
        () => rested().every(
          (x) => x.restSeconds == restBefore + restStepSeconds,
        ),
      );
      expect(
        rested().map((x) => x.restSeconds).toSet(),
        {restBefore + restStepSeconds},
        reason: 'the lift rests the new rest, before its first working set too',
      );
      expect(restsOfOthers(), others, reason: 'the other lifts as they were');

      // A superset of the first two lifts, from the first one's sheet.
      await s.tap(find.byTooltip(copy.workoutPage.weightAndReps).first);
      await s.tap(find.text(copy.adjustWeight.superset));
      await s.tap(find.text(exerciseName(second)).last);
      await s.shot('Superset picked');
      await s.tap(find.text(copy.adjustWeight.supersetPickConfirm));
      await s.shot('Superset, today or from now on');
      await s.tap(find.text(copy.keep.today).last);
      await s.eventually(
        () => s.workout.proposedSets
            .where((x) => undone(x) && x.exercise == first)
            .every((x) => x.group.isNotEmpty),
      );
      final groups = s.workout.proposedSets
          .where(
            (x) => undone(x) && (x.exercise == first || x.exercise == second),
          )
          .map((x) => x.group)
          .toSet();
      expect(groups.length, 1, reason: 'one group');
      expect(groups.single, isNotEmpty);
      await s.shot('Superset');

      // One set, from a long press on its circle: a rep more.
      final target = s.workout.proposedSets.firstWhere(
        (x) => undone(x) && x.exercise == second && !x.warmup,
      );
      await s.revealNextSet();
      await tester.ensureVisible(s.circleFor(target.id));
      await tester.longPress(s.circleFor(target.id));
      await s.quiet();
      await s.tap(plusOf(copy.setForm.reps));
      await s.shot('One set');
      await s.tap(find.text(copy.keep.today).last);
      await s.eventually(
        () =>
            s.workout.proposedSetById(target.id)?.targetReps ==
            target.targetReps + 1,
      );

      // The rest running now: longer from the band, then over.
      await s.liftSet();
      final rest = s.workout.restNowSeconds;
      expect(rest, greaterThan(0), reason: 'resting after the set');
      await s.tap(find.text(copy.workout.resting).first);
      await s.tap(plusOf(copy.restNow.title));
      await s.eventually(
        () => s.workout.restNowSeconds == rest + restStepSeconds,
      );
      await s.shot('Rest longer');
      await s.tap(find.text(copy.restNow.end));
      await s.eventually(
        () => s.workout.restNowSeconds < rest + restStepSeconds,
      );

      s.note(
        'Changed mid-way',
        detail:
            '${exerciseName(first)} rests ${restBefore + restStepSeconds} s; '
            '${exerciseName(first)} and ${exerciseName(second)} a superset; '
            'one set a rep more; the rest running now longer, then over.',
        kind: 'assert',
      );
    });
  });
}
