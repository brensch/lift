// Feature test: after the app user trains with a peer, the durable roster records
// them as a training partner — and it survives the peer leaving. Proves the new
// "who did I work out with" history end to end through the real app + backend.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('multiplayer — training-together history is durable', (
    tester,
  ) async {
    final s = Scenario(binding, tester, 'training_partners');
    final stamp = Clock.nowMs();
    final username = 'host_$stamp';

    await s.launch();
    await s.signIn(username);

    // A peer joins the app user's session (Model B), then leaves.
    final me = await s.api.login(username);
    final invite = await me.inviteToken();
    final bob = await s.api.login('bob_$stamp');
    await bob.joinViaInvite(invite);
    expect(
      await s.waitForSessionOf(2, seconds: 15),
      isTrue,
      reason: 'app should reflect the peer joining',
    );
    await s.shot('Trained together — peer in session');

    await bob.leaveSession();
    s.note('Peer left the session', kind: 'peer');

    // A second friend with a name far longer than a row: it wraps, then
    // ellipses, and never pushes the bell and Ask off the row.
    final longName = 'maximiliana_featherstonehaugh_the_third_$stamp';
    final max = await s.api.login(longName);
    await max.joinViaInvite(await me.inviteToken());
    expect(await s.waitForSessionOf(2, seconds: 15), isTrue);
    await max.leaveSession();

    // The durable roster should still list the peer as a training partner — for
    // both users, symmetrically.
    final myPartners = await me.trainingPartners();
    s.note(
      'My training partners',
      detail: myPartners.map((p) => p.user.name).join(', '),
      kind: 'api',
    );
    expect(
      myPartners.any((p) => p.user.id == bob.userId),
      isTrue,
      reason: 'the app user should have the peer as a training partner',
    );
    expect(
      myPartners.firstWhere((p) => p.user.id == bob.userId).sessionsTogether,
      greaterThanOrEqualTo(1),
    );

    final bobPartners = await bob.trainingPartners();
    expect(
      bobPartners.any((p) => p.user.id == me.userId),
      isTrue,
      reason: 'history is symmetric — the peer should also see the app user',
    );

    // Now prove the APP surfaces it: leave the session, then open the multiplayer
    // sheet — the peer should appear under "FRIENDS" (people you've trained
    // with) for a one-tap re-pair.
    await me.leaveSession();
    expect(
      await s.waitForSolo(seconds: 12),
      isTrue,
      reason: 'app should return to solo after leaving',
    );
    await s.openMultiplayer();
    final sawList = await s.waitForText('Friends', seconds: 8);
    await s.shot(
      'Friends list in the app',
      note: sawList
          ? 'The peer is offered for a one-tap re-pair.'
          : 'WARNING: the friends list did not render.',
    );
    expect(
      sawList,
      isTrue,
      reason: 'the multiplayer sheet should show the friends list',
    );
    expect(
      s.isVisible('bob_$stamp'),
      isTrue,
      reason: 'the peer should be listed as a training partner in the UI',
    );

    // Whether a friend may suggest workouts is on their row, no sheet:
    // one tap turns it on.
    await s.tap(
      find.text(copy.suggestions.canSuggest).first,
      shot: 'A friend may suggest workouts',
    );

    // Everything else is in their panel, a tap on their row away.
    await s.tap(
      find.textContaining('maximiliana').first,
      shot: "A friend's panel",
    );
    await s.tap(
      find.text(copy.multiplayer.friendNotify),
      shot: 'Told when they start',
    );
    await s.tap(
      find.text(copy.multiplayer.removeFriend),
      shot: 'Asked before removing',
    );
    await s.tap(
      find.text(copy.multiplayer.removeConfirm),
      shot: 'Removed from friends',
    );
    expect(s.isVisible(longName), isFalse, reason: 'removed from the list');

    s.note(
      'Durable training-partner history verified (backend + UI)',
      kind: 'assert',
    );
    await s.report();
  });
}
