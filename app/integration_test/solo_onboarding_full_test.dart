// Scenario: a new user walks the entire onboarding flow — marker, unit,
// strength, bodyweight, bot, templates — and lands on the home screen ready to
// train. Captures every step.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('solo — full onboarding to home', (tester) async {
    final s = Scenario(binding, tester, 'solo_onboarding_full');
    final o = copy.onboarding;

    await s.run(() async {
      await s.launch();
      await s.devLogin('e2e_full_${Clock.nowMs()}');

      // Step 1 — marker (emoji + colour). Defaults are valid, so just advance.
      await s.mustSee(o.marker.title, seconds: 10);
      await s.shot('Onboarding 1/6 — pick your marker');
      await s.tapText(o.next);

      // Step 2 — unit.
      await s.mustSee(o.unit.title, seconds: 6);
      await s.shot('Onboarding 2/6 — unit');
      await s.tapText(o.next);

      // Step 3 — which body (where the lifts start).
      await s.mustSee(o.figure.title, seconds: 6);
      await s.tap(find.bySemanticsLabel(copy.muscles.figureF));
      await s.shot('Onboarding 3/6 — which looks most like you');
      await s.tapText(o.next);

      // Step 4 — bodyweight (optional).
      await s.mustSee(o.weight.field, seconds: 6);
      await s.shot('Onboarding 4/6 — bodyweight');
      await s.tapText(o.next);

      // Step 5 — connect a bot (optional): pick our own instead.
      await s.mustSee(o.bot.title, seconds: 6);
      await s.shot('Onboarding 5/6 — connect your bot');
      await s.tapText(o.bot.skip);

      // Step 6 — the rotation from the library (the defaults come
      // pre-ticked), then commit.
      await s.mustSee(o.templates.title, seconds: 6);
      await s.mustSee(Scenario.defaultTemplateName, seconds: 10);
      await s.shot('Onboarding 6/6 — rotation');
      await s.tapText(o.templates.finish);

      // Landed on home (past the first-run tutorial), ready to train.
      await s.skipTutorial();
      final onHome = await s.waitForText(Scenario.homeStart, seconds: 12);
      await s.shot(
        'Home — ready to train',
        note: onHome
            ? 'Onboarding persisted the template; home offers START.'
            : 'WARNING: did not reach the home screen.',
      );
      expect(onHome, isTrue, reason: 'onboarding should land on home');
      expect(
        s.isVisible(Scenario.defaultTemplateName),
        isTrue,
        reason: 'the picked template should be on home',
      );

      s.note(
        'Onboarding completed end to end',
        detail:
            'marker → unit → strength → bodyweight → bot → templates → home',
        kind: 'assert',
      );
    });
  });
}
