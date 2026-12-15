import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/screens/workout/workout_change_card.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/theme_spec.dart';
import 'package:schlift/widgets/waiting_changes.dart';

import '../support/provider_harness.dart';

Change _change(
  String id, {
  String from = 'person:u2',
  String title = '',
  String problem = '',
  List<ChangeStep> steps = const [],
}) => Change(
  id: id,
  from: from,
  fromName: from == 'person:u2' ? 'Sam' : 'Alex',
  via: 'Claude',
  title: title,
  problem: problem,
  steps: steps,
);

ChangeStep _byHand(String line) =>
    ChangeStep(kind: 'set_by_hand', lines: [line]);

void main() {
  late ProviderHarness h;
  // What a card was asked to answer: "ids:yes" or "ids:no".
  final answers = <String>[];

  Future<String?> answer(List<Change> changes, bool accept) async {
    answers.add(
      '${changes.map((c) => c.id).join(',')}:${accept ? 'yes' : 'no'}',
    );
    return null;
  }

  Future<void> pump(WidgetTester tester, Widget child) async {
    h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    answers.clear();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: h.provider),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
  }

  /// [changes] waiting, and their page open, answers going to [answer].
  Future<void> openPage(WidgetTester tester, List<Change> changes) async {
    await pump(tester, const SizedBox());
    h.provider.debugChanges = changes;
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChangesScreen(from: changes.first.from, onAnswer: answer),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('changes are grouped by who sent them, in order', () {
    final groups = changesBySender([
      _change('a'),
      _change('b', from: 'person:u3'),
      _change('c'),
    ]);
    expect(
      [
        for (final g in groups) [for (final c in g) c.id],
      ],
      [
        ['a', 'c'],
        ['b'],
      ],
    );
  });

  testWidgets('a row says who, the first and how many more; tapped, their '
      'page', (tester) async {
    final changes = [
      _change('a', title: 'New programme'),
      _change('b', steps: [_byHand('Squat: 225 lb × 5 by hand')]),
    ];
    await pump(tester, WaitingChangeCard(changes: changes));
    h.provider.debugChanges = changes;
    expect(
      find.textContaining(
        'Sam (via Claude): New programme + 1 more',
        findRichText: true,
      ),
      findsOne,
    );
    expect(find.textContaining('Squat'), findsNothing);
    await tester.tap(find.byType(WaitingChangeCard));
    await tester.pumpAndSettle();
    expect(find.byType(ChangesScreen), findsOne);
    expect(find.textContaining('Squat'), findsWidgets);
  });

  testWidgets('a programme change with no title is called that', (
    tester,
  ) async {
    final change = _change(
      'a',
      steps: [
        ChangeStep(kind: 'set_program', lines: ['Programme: Mine']),
      ],
    );
    expect(titleOfChange(change), copy.changes.programChanged);
  });

  testWidgets('the page shows every change and Use these takes them all, '
      'in order', (tester) async {
    await openPage(tester, [
      _change('a', title: 'New programme'),
      _change('b', steps: [_byHand('Squat: 225 lb × 5 by hand')]),
      _change('c', steps: [_byHand('Bench: 185 lb × 5 by hand')]),
    ]);
    expect(find.text('Sam (via Claude)'), findsOne);
    expect(find.textContaining('Squat'), findsWidgets);
    expect(find.textContaining('Bench'), findsWidgets);
    await tester.tap(find.text(copy.changes.acceptAll));
    await tester.pump();
    expect(answers, ['a,b,c:yes']);
  });

  testWidgets('No thanks declines them all', (tester) async {
    await openPage(tester, [_change('a', title: 'One')]);
    expect(find.text(copy.changes.acceptOne), findsOne);
    await tester.tap(find.text(copy.changes.decline));
    await tester.pump();
    expect(answers, ['a:no']);
  });

  testWidgets('one that no longer applies is greyed with why, and only '
      'dismissed', (tester) async {
    await openPage(tester, [
      _change('a', title: 'Heavier', problem: 'Your squat sets are done'),
    ]);
    final why = copy.changes.noLongerApplies.replaceAll(
      '{problem}',
      'Your squat sets are done',
    );
    expect(find.text(why), findsOne);
    expect(
      tester.widget<Text>(find.text(why)).style?.color,
      tester.element(find.text(why)).tokens.muted,
    );
    expect(find.text(copy.changes.acceptOne), findsNothing);
    expect(find.text(copy.changes.acceptAll), findsNothing);
    expect(find.text(copy.changes.decline), findsNothing);
    await tester.tap(find.text(copy.changes.dismiss));
    await tester.pump();
    expect(answers, ['a:no']);
  });

  testWidgets('a discard is said in the error colour, the workout and its '
      'day named', (tester) async {
    final day = DateTime(2026, 3, 4, 18);
    await openPage(tester, [
      _change(
        'a',
        title: 'Tidy up',
        steps: [
          ChangeStep(
            kind: 'discard',
            lines: ['Discard the workout Legs of 2026-03-04'],
            workoutId: 'w1',
            workoutName: 'Legs',
            workoutStartedAtMs: Int64(day.millisecondsSinceEpoch),
          ),
        ],
      ),
    ]);
    final row = find.textContaining('Legs');
    expect(row, findsOne);
    expect(tester.widget<Text>(row).data, contains('Mar 4'));
    expect(
      tester.widget<Text>(row).style?.color,
      tester.element(row).tokens.error,
    );
  });

  testWidgets('mid-workout, the change says who and the numbers; Use it '
      'answers it', (tester) async {
    final change = Change(
      id: 'w',
      from: 'person:u2',
      fromName: 'Brend',
      via: 'Claude',
      steps: [
        ChangeStep(
          kind: 'workout',
          lines: ['Squat: 205 → 225 lb × 5 from set 3'],
          exercises: ['squat'],
        ),
      ],
    );
    await pump(tester, WorkoutChangeCard(change: change, onAnswer: answer));
    expect(
      find.text(
        "Brend's Claude · Squat: 205 → 225 lb × 5 from set 3",
        findRichText: true,
      ),
      findsOne,
    );
    await tester.tap(find.text(copy.changes.useIt));
    await tester.pump();
    expect(answers, ['w:yes']);
    await tester.tap(find.text(copy.changes.notNow));
    await tester.pump();
    expect(answers.last, 'w:no');
  });
}
