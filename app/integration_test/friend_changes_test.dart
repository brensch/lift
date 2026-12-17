// Feature test: a friend's AI changes the app user's training the way it
// changes its own person's, and nothing happens until the app user says
// yes. The friend is let in with the switch on their panel; their Claude,
// connected the OAuth way, sends a weight and a longer rest; Home lists
// them, their page shows a card each, Accept applies it. Then mid-workout:
// a heavier squat shows in the bottom bar and Accept takes it.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/widgets/waiting_changes.dart';

import 'support/assistant.dart';
import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("a friend's AI sends changes; they wait for a yes", (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'friend_changes');
    await s.run(() async {
      final stamp = Clock.nowMs();
      final username = 'lifter_$stamp';
      await s.launch();
      await s.signIn(username);

      // Friends: they trained together once.
      final me = await s.api.login(username);
      final pal = await s.api.login('pal_$stamp');
      await pal.joinViaInvite(await me.inviteToken());
      expect(await s.waitForSessionOf(2, seconds: 15), isTrue);
      await pal.leaveSession();
      await me.leaveSession();
      expect(await s.waitForSolo(seconds: 12), isTrue);

      // Before they're let in, their Claude is refused.
      final claude = await Assistant.connect(s.api, pal);
      final early = await claude.call('set_by_hand', {
        'user': username,
        'lift': 'squat',
        'weight_lb': 185,
        'reps': 5,
      });
      expect(early.refused, isTrue, reason: 'not let in yet');

      await s.openMultiplayer();
      await s.mustSee(copy.multiplayer.friends);
      await s.tap(find.textContaining('pal_$stamp').first);
      await s.tap(
        find.text(copy.multiplayer.canSuggest),
        shot: 'The friend may send changes',
      );
      await tester.pageBack();
      await s.quiet();
      await tester.pageBack();
      await s.quiet();

      // Their Claude sends two changes: each waits.
      final weight = await claude.call('set_by_hand', {
        'user': username,
        'lift': 'squat',
        'weight_lb': 185,
        'reps': 5,
      });
      expect(weight.refused, isFalse, reason: '${weight.json}');
      expect(weight.json['status'], 'waiting');
      final rest = await claude.call('set_program', {
        'user': username,
        'edits': [
          {'set': 'defaults.rest_seconds', 'value': 150},
        ],
        'note': 'Longer rests so your top sets stay heavy.',
      });
      expect(rest.refused, isFalse, reason: '${rest.json}');
      expect(rest.json['status'], 'waiting');
      s.note('Sent: squat 185 × 5 and rest 150 s', kind: 'peer');

      // Nothing changed yet.
      expect((await me.planFor('squat'))?.decision.weight, isNot(185));

      expect(
        await s.waitFor(find.byType(WaitingChangeLine), seconds: 20),
        isTrue,
        reason: 'Home lists what they sent',
      );
      await s.shot('Home: a friend sent changes');
      await s.tap(
        find.byType(WaitingChangeLine),
        shot: 'Their page: what changes',
      );
      for (final shot in ['The weight accepted', 'The rest accepted']) {
        await s.mustSee(copy.changes.accept);
        await s.tap(find.text(copy.changes.accept).first, shot: shot);
      }
      await s.until(
        () => find.byType(ChangesScreen).evaluate().isEmpty,
        'the page closes once answered',
      );
      expect(find.byType(WaitingChangeLine), findsNothing);
      await s.until(
        () =>
            s.workout.changes.isNotEmpty &&
            s.workout.changes.every(
              (c) => c.state == ChangeState.CHANGE_STATE_ACCEPTED,
            ),
        'both changes accepted',
      );
      await s.until(
        () async => (await me.planFor('squat'))?.decision.weight == 185,
        'the squat is 185 on the server',
        seconds: 20,
      );

      // Mid-workout: a heavier squat, in the bar, accepted.
      await s.startWorkoutInApp('Legs', [const MapEntry('squat', 185)]);
      final heavier = await claude.call('edit_workout', {
        'user': username,
        'changes': [
          {'adjust': 'squat', 'weight_lb': 195},
        ],
      });
      expect(heavier.refused, isFalse, reason: '${heavier.json}');
      expect(heavier.json['status'], 'waiting');
      expect(
        await s.waitForText(copy.changes.accept, seconds: 20),
        isTrue,
        reason: 'the change shows in the bar',
      );
      await s.shot('Mid-workout: a change on the squat');
      await s.tapText(copy.changes.accept, shot: 'Taken');
      await s.until(
        () => s.workout.proposedSets.any(
          (p) => p.exercise == 'squat' && !p.warmup && p.targetWeight == 195,
        ),
        'the squat is 195 in the workout',
      );
      await s.report();
    });
  });
}
