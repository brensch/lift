import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pbenum.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/change_rows.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/theme_spec.dart';
import 'package:schlift/widgets/change_card.dart';

import '../support/provider_harness.dart';

/// A programme, whoever sends it: a lift moved, one dropped from a workout.
Change _program({String from = 'person:me', String via = 'Claude'}) => Change(
  id: 'c',
  from: from,
  fromName: from == 'person:me' ? 'lifter' : 'Sam',
  via: via,
  note: 'A lighter week.',
  steps: [
    ChangeStep(
      kind: 'set_program',
      lines: ['Programme: Mine'],
      diff: ProgramDiff(
        rotationBefore: ['Push', 'Pull'],
        rotationAfter: ['Push'],
        workouts: [
          WorkoutChange(name: 'Pull', verb: ChangeVerb.CHANGE_VERB_REMOVE),
        ],
        numbers: [
          NumberChange(path: 'defaults.rest_seconds', before: 120, after: 90),
        ],
      ),
    ),
  ],
);

/// A change's card and what it says: the same for anyone's, but for who
/// it's from.
void main() {
  const lb = WeightUnit.WEIGHT_UNIT_LB;

  Future<List<bool>> pump(WidgetTester tester, Change change) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    await tester.runAsync(() => h.provider.loadActiveWorkout('me'));
    final answers = <bool>[];
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: h.provider),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChangeCard(
                change: change,
                onAnswer: (_, accept) async {
                  answers.add(accept);
                  return null;
                },
              ),
            ),
          ),
        ),
      ),
    );
    return answers;
  }

  /// Every word on the card, top to bottom.
  List<String> words(WidgetTester tester) => [
    for (final w in tester.widgetList<RichText>(find.byType(RichText)))
      w.text.toPlainText(),
  ];

  testWidgets("only the From line tells a friend's from your own", (
    tester,
  ) async {
    await pump(tester, _program());
    final mine = words(tester);
    await pump(tester, _program(from: 'person:u2'));
    final theirs = words(tester);
    await pump(tester, _program(from: 'person:u2', via: ''));
    final friend = words(tester);
    expect(mine, contains('From: your Claude'));
    expect(theirs, contains("From: Sam's Claude"));
    expect(friend, contains('From: Sam'));
    String same(String s) => s.startsWith('From: ') ? 'From' : s;
    expect(theirs.map(same), mine.map(same));
    expect(friend.map(same), mine.map(same));
  });

  testWidgets('a programme is said a row a thing, then Deny and Accept', (
    tester,
  ) async {
    final answers = await pump(tester, _program());
    expect(find.text(copy.changes.headingProgram), findsOne);
    expect(find.text('A lighter week.'), findsOne);
    expect(
      [
        for (final r in changeRows(_program(), lb))
          '${r.about} | ${r.what.join(' / ')}',
      ],
      [
        'Programme | Mine',
        'Your week | Push / Was: Push · Pull',
        'Pull | Removed',
        'Rest seconds | 120 → 90',
      ],
    );
    await tester.tap(find.text(copy.changes.deny));
    await tester.pump();
    await tester.tap(find.text(copy.changes.accept));
    await tester.pump();
    expect(answers, [false, true]);
  });

  testWidgets('one whose moment has passed says why, and is only dismissed', (
    tester,
  ) async {
    final answers = await pump(
      tester,
      _program()..problem = 'Squat set 1 is already done',
    );
    final why = find.text('Squat set 1 is already done');
    expect(
      tester.widget<Text>(why).style?.color,
      tester.element(why).tokens.muted,
    );
    expect(find.text(copy.changes.accept), findsNothing);
    await tester.tap(find.text(copy.changes.dismiss));
    await tester.pump();
    expect(answers, [false]);
  });

  test('one that would change nothing to come says so before the answer', () {
    expect(
      changeCaution(_program()..nothingNew = true),
      copy.changes.nothingNew,
    );
    expect(
      changeCaution(
        _program()
          ..nothingNew = true
          ..heldByPhase = 'Deload',
      ),
      contains('Deload'),
    );
  });

  test("a lift's sets, rest or anything else that moves is said", () {
    RuleSummary rule({
      int sets = 3,
      int rest = 120,
      int steps = 0,
      String hint = '',
      AnswerSteps? answers,
    }) => RuleSummary(
      kind: 'estimated_max',
      sets: sets,
      repLow: 5,
      repHigh: 5,
      restSeconds: rest,
      repStep: steps,
      hint: hint,
      answers: answers,
    );
    List<String> said(RuleSummary after) => changeRows(
      Change(
        steps: [
          ChangeStep(
            kind: 'set_program',
            diff: ProgramDiff(
              lifts: [
                LiftRuleChange(name: 'Squat', before: rule(), after: after),
              ],
            ),
          ),
        ],
      ),
      lb,
    ).single.what;
    expect(said(rule(sets: 4)), ['3 × 5 → 4 × 5']);
    expect(said(rule(rest: 180)), ['Rest 2:00 → 3:00']);
    expect(said(rule(steps: 2)), [copy.changes.ruleOther]);
    expect(said(rule(hint: 'Slow down')), ['Hint: Slow down']);
    expect(said(rule(answers: AnswerSteps(easy: 3, perfect: 1))), [
      'How was that? 🍰 3 · 👌 1 · 🥵 0',
    ]);
  });

  test('a workout thrown away is named, with its day', () {
    Clock.set(DateTime(2026, 3, 5));
    addTearDown(Clock.reset);
    final rows = changeRows(
      Change(
        steps: [
          ChangeStep(
            kind: 'discard',
            lines: ['Legs, 2026-03-04: Deleted'],
            workoutName: 'Legs',
            workoutStartedAtMs: Int64(
              DateTime(2026, 3, 4, 18).millisecondsSinceEpoch,
            ),
          ),
        ],
      ),
      lb,
    );
    expect(rows.single.about, 'Legs, Mar 4');
    expect(rows.single.what, [copy.changes.discarded]);
  });
}
