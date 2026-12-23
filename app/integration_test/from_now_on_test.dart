// A workout changed for good while it is under way: the last set made as many
// as they can, a pace, a swap to an easier lift and a lift added, each kept
// with "From now on" and seen in the programme; one taken back; and the
// assistant's change to today and the programme, one card and one Accept.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show OutlinedButton, TextField;
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/logic/set_form.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/dialogs/sheet_stepper.dart';
import 'package:schlift/widgets/kept_row.dart';

import 'support/assistant.dart';
import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a workout changed from now on, as it is lifted', (tester) async {
    final s = Scenario(binding, tester, 'from_now_on');
    final username = 'keeps_${Clock.nowMs()}';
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
      final me = await s.api.login(username);
      expect(await s.eventually(() => me.hasPerformed('squat')), isTrue);
      final claude = await Assistant.connect(s.api, me);

      await s.startWorkoutFromHome();
      final workout = s.workout.workout!.templateId;
      expect(workout, isNotEmpty);
      await s.until(() => s.workout.setOptions, 'the server has them on');
      final first = s.workout.exerciseBlocks.first.exercise;

      /// The workout as the programme has it now.
      Future<Map<String, dynamic>> planned() async {
        final core = await s.accountSync.ready;
        final program = await core.call(
          'GetProgram',
          GetProgramRequest(),
          GetProgramResponse.fromBuffer,
        );
        final doc = jsonDecode(program.programJson) as Map<String, dynamic>;
        return (doc['workouts'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((w) => w['id'] == workout);
      }

      Future<void> plannedOnceTrue(
        bool Function(Map<String, dynamic> w) ok,
        String what,
      ) async {
        expect(
          await s.eventually(() async => ok(await planned())),
          isTrue,
          reason: what,
        );
      }

      // The lift's page: its last set as many as they can, at a pace.
      await s.tap(find.byTooltip(copy.workoutPage.weightAndReps).first);
      await s.shot('The lift');
      await s.tap(plusOf(copy.setForm.pace));
      await s.tap(find.text(copy.adjustWeight.amrapLast));
      await s.shot('Changed: today, or from now on');
      await s.tap(find.text(copy.keep.always));
      await s.shot('Kept, and it can be just today');
      final sets = workingSetsOf(s.workout.proposedSets, first);
      expect(sets.last.role, SetRole.SET_ROLE_AMRAP);
      expect(sets.every((x) => x.repMs == 4000), isTrue);
      await plannedOnceTrue(
        (w) => (w['lifts'] as Map?)?[first]?['rep_seconds'] == 4,
        'the programme has the pace',
      );

      // One set alone, from the lift's page.
      await s.tap(find.byTooltip(copy.workoutPage.weightAndReps).first);
      await tester.ensureVisible(find.text(copy.adjustWeight.oneSet));
      await s.quiet();
      await s.shot('The lift, further down');

      // Another in its place.
      final to = ExerciseCatalog.of(first)!.easier;
      await s.tap(find.text(copy.adjustWeight.swap));
      await s.shot('What to swap it for');
      final other = exerciseName(to.isEmpty ? 'leg_press' : to);
      await tester.enterText(find.byType(TextField).last, other);
      await s.quiet();
      await s.tap(find.text(other).last);
      await s.shot('Swapped: today, or from now on');
      await s.tap(find.text(copy.keep.always).last);
      await s.until(
        () => s.workout.exerciseBlocks.every((b) => b.exercise != first),
        'it is swapped today',
      );
      await plannedOnceTrue(
        (w) => !(w['exercises'] as List).contains(first),
        'and in the programme',
      );

      // Taken back from the list: the programme as it was, today left alone.
      await tester.ensureVisible(find.byType(KeptRow));
      await s.tap(find.text(copy.keep.listTitle));
      // The line at the foot has gone from over it.
      final back = find.widgetWithText(OutlinedButton, copy.keep.today).last;
      await s.until(
        () => back.hitTestable().evaluate().isNotEmpty,
        'the button to take it back',
        seconds: 20,
      );
      await s.shot('What was changed from now on');
      await s.tap(back);
      await plannedOnceTrue(
        (w) => (w['exercises'] as List).contains(first),
        'the programme has it again',
      );
      expect(
        s.workout.exerciseBlocks.every((b) => b.exercise != first),
        isTrue,
      );

      // The assistant: today and the programme, one card, one Accept.
      final second = s.workout.exerciseBlocks[1].exercise;
      final sent = await claude.call('edit_workout', {
        'user': 'me',
        'keep': true,
        'why': 'Steadier reps, and a finisher',
        'changes': [
          {'adjust': second, 'rep_seconds': 3},
          {'add': 'push_up', 'sets': 1, 'reps': 10, 'amrap': true},
        ],
      });
      expect(sent.refused, isFalse, reason: '${sent.json}');
      expect(
        await s.waitFor(find.byType(ChangeCard), seconds: 20),
        isTrue,
        reason:
            'waiting: ${s.workout.pendingChanges} '
            'here: ${s.workout.workout?.id} sent: ${sent.json}',
      );
      await s.shot("The assistant's change: this workout, and from now on");
      await s.tapText(copy.changes.accept, shot: 'Accepted once');
      await s.until(
        () => workingSetsOf(s.workout.proposedSets, 'push_up').isNotEmpty,
        'it is in the workout',
      );
      await plannedOnceTrue(
        (w) =>
            (w['exercises'] as List).contains('push_up') &&
            (w['lifts'] as Map?)?[second]?['rep_seconds'] == 3,
        'and both are in the programme',
      );

      // The paced set in hand: counting in, then lifted.
      await s.revealNextSet();
      await s.shot('Back at the workout');
    });
  });
}
