// Feature test: the person's own AI changes nothing until they say yes.
// During setup its first programme waits on the bot step, and accepting it
// carries setup on. At home a change is denied and nothing moves; another
// accepted does. Mid-workout one shows in the bottom bar, and one whose set
// is done before it's answered says so and is never put on another set.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/waiting_changes.dart';

import 'support/assistant.dart';
import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("the person's own AI asks before it changes anything", (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'own_assistant');
    await s.run(() async {
      final username = 'lifter_${Clock.nowMs()}';
      await s.launch();
      await s.devLogin(username);
      final me = await s.api.login(username);
      final claude = await Assistant.connect(s.api, me);

      Future<void> send(String tool, Map<String, Object?> args) async {
        final answer = await claude.call(tool, {'user': 'me', ...args});
        expect(answer.refused, isFalse, reason: '${answer.json}');
        expect(answer.json['status'], 'waiting', reason: '${answer.json}');
      }

      // Setup, as far as the bot step.
      for (final title in [
        copy.onboarding.unit.title,
        copy.onboarding.figure.title,
        copy.onboarding.weight.field,
        copy.onboarding.bot.title,
      ]) {
        // The body step's Next waits for a body.
        if (s.isVisible(copy.onboarding.figure.title)) {
          await s.tap(find.bySemanticsLabel(copy.muscles.figureM));
        }
        await s.tapText(copy.onboarding.next);
        await s.mustSee(title);
      }
      await send('set_program', {
        'edits': [
          {
            'set': 'workouts[legs]',
            'value': {
              'name': 'Legs',
              'exercises': ['squat', 'leg_curl'],
            },
          },
          {
            'set': 'workouts[push]',
            'value': {
              'name': 'Push',
              'exercises': ['bench_press', 'overhead_press'],
            },
          },
        ],
        'note': 'Two days a week, the big lifts first.',
      });
      await s.mustSee('From: your Claude', seconds: 20);
      await s.shot('Setup: the first programme waits for a yes');
      await s.tester.ensureVisible(find.text(copy.changes.accept));
      await s.tap(
        find.text(copy.changes.accept),
        shot: 'Setup: accepted, and on it goes',
      );
      await s.mustSee(copy.onboarding.bot.done);
      await s.mustSee('Push');
      await s.tapText(copy.onboarding.bot.finish);
      await s.skipTutorial();
      await s.mustSee(Scenario.homeStart, seconds: 15);

      // At home: one denied, one accepted.
      await send('set_by_hand', {'lift': 'squat', 'weight_lb': 185, 'reps': 5});
      await send('set_program', {
        'edits': [
          {'set': 'defaults.rest_seconds', 'value': 150},
        ],
        'note': 'Longer rests so your top sets stay heavy.',
      });
      expect(
        await s.waitFor(find.byType(WaitingChangeLine), seconds: 20),
        isTrue,
      );
      await s.until(
        () => s.workout.pendingChanges.length == 2,
        'both changes are here',
      );
      await s.quiet();
      await s.shot('Home: your own AI sent changes');
      await s.tap(find.byType(WaitingChangeLine), shot: 'What it would change');
      await s.tap(find.text(copy.changes.deny).first, shot: 'One denied');
      await s.tap(find.text(copy.changes.accept));
      await s.until(
        () => find.byType(ChangesScreen).evaluate().isEmpty,
        'the page closes once the last is answered',
      );
      await s.shot('Home: nothing waits');
      expect((await me.planFor('squat'))?.decision.weight, isNot(185));

      // Mid-workout: accepted in the bar.
      await s.startWorkoutInApp('Legs', [const MapEntry('squat', 135)]);
      await send('edit_workout', {
        'changes': [
          {'adjust': 'squat', 'weight_lb': 145},
          {
            'add': ['leg_curl'],
          },
        ],
      });
      await s.mustSee('From: your Claude', seconds: 20);
      await s.shot('Mid-workout: a change in the bar');
      await s.tapText(copy.changes.accept, shot: 'Mid-workout: accepted');
      await s.until(
        () =>
            s.workout.proposedSets.any((p) => p.exercise == 'leg_curl') &&
            s.workout.proposedSets.any(
              (p) => p.exercise == 'squat' && p.targetWeight == 145,
            ),
        'the workout has both',
      );

      await send('edit_workout', {
        'changes': [
          {'skip_warmups': 'squat'},
        ],
      });
      await s.mustSee('From: your Claude', seconds: 20);
      await s.tapText(copy.changes.deny, shot: 'Mid-workout: denied');
      await s.until(
        () => find.byType(ChangeCard).evaluate().isEmpty,
        'the card goes once denied',
      );

      // One for a set that's lifted before the answer: gone from the bar,
      // never put on another set, and said on its page after.
      final set = s.nextSet!;
      await send('edit_workout', {
        'changes': [
          {'log_set': set.id, 'weight_lb': 60, 'reps': 4},
        ],
      });
      await s.mustSee('From: your Claude', seconds: 20);
      await s.shot('Mid-workout: a set to log');
      await s.liftSet();
      await s.until(
        () => find.byType(ChangeCard).evaluate().isEmpty,
        'its moment has passed',
      );
      final done = s.workout.completedSets.single;
      expect(done.proposedSetId, set.id);
      expect(done.actualWeight, isNot(60));
      await s.shot('Mid-workout: the set was lifted first');
      await s.finishWorkoutInApp();
      await s.mustSee(Scenario.homeStart, seconds: 20);
      await s.tap(find.byType(WaitingChangeLine), shot: 'Too late, and why');
      expect(find.text('The workout it changes is over'), findsOneWidget);
      expect(find.text(copy.changes.accept), findsNothing);
      await s.tapText(copy.changes.dismiss, shot: 'Dismissed');
      await s.report();
    });
  });
}
