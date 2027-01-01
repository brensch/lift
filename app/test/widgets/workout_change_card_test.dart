/// The card for a change to the workout under way, as the bar shows it: who
/// it's from, a row for each lift, and Deny and Accept.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/change_card.dart';
import 'package:schlift/widgets/user_square.dart';

import '../support/provider_harness.dart';

Change _change(List<String> lines, {String via = ''}) => Change(
  id: 'w',
  from: 'person:u2',
  fromName: 'Brend',
  via: via,
  steps: [
    for (final line in lines) ChangeStep(kind: 'workout', lines: [line]),
  ],
);

void main() {
  // What the card was asked to answer: "ids:yes" or "ids:no".
  final answers = <String>[];

  // What answering comes back with, when it does.
  late Completer<String?> answered;

  Future<void> pump(WidgetTester tester, Change change, {User? user}) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    answers.clear();
    answered = Completer();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: h.provider),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          scaffoldMessengerKey: appMessengerKey,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ChangeCard(
                change: change,
                user: user,
                // As the bar shows it.
                rowsMaxHeight: 290,
                onAnswer: (changes, accept) {
                  answers.add(
                    '${changes.map((c) => c.id).join(',')}:'
                    '${accept ? 'yes' : 'no'}',
                  );
                  return answered.future;
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  String from(String who) => copy.changes.from.replaceAll('{who}', who);

  final accept = find.text(copy.changes.accept);
  final deny = find.text(copy.changes.deny);

  bool enabled(WidgetTester tester) {
    final buttons = tester.widgetList<ButtonStyleButton>(
      find.bySubtype<ButtonStyleButton>(),
    );
    expect(buttons, hasLength(2));
    expect(buttons.map((b) => b.enabled).toSet(), hasLength(1));
    return buttons.first.enabled;
  }

  testWidgets("a person's says what it is and their name and square", (
    tester,
  ) async {
    await pump(
      tester,
      _change(['Squat: Removed']),
      user: User(id: 'u2', name: 'Brendan'),
    );
    expect(find.text(copy.changes.headingWorkout), findsOne);
    expect(find.text(from('Brendan')), findsOne);
    expect(find.byType(UserSquare), findsOne);
  });

  testWidgets("an assistant's says whose, with no square for a stranger", (
    tester,
  ) async {
    await pump(tester, _change(['Squat: Removed'], via: 'Claude'));
    expect(find.text(copy.changes.headingWorkout), findsOne);
    expect(find.text(from("Brend's Claude")), findsOne);
    expect(find.byType(UserSquare), findsNothing);
  });

  testWidgets('a row for each lift, what becomes of it merged under it', (
    tester,
  ) async {
    await pump(
      tester,
      _change([
        'Deadlift: 275 → 285 lb, 3 × 3',
        'Squat: Removed',
        'Deadlift: No warm-ups',
      ]),
    );
    expect(find.text('Deadlift'), findsOne);
    expect(find.text('Squat'), findsOne);
    Rect at(String text) => tester.getRect(find.text(text, findRichText: true));
    final weight = at('275 → 285 lb, 3 × 3');
    final warmups = at('No warm-ups');
    final removed = at('Removed');
    // Both of the deadlift's beside it, one under the other, then squat's.
    expect(weight.left, greaterThan(at('Deadlift').right));
    expect(warmups.top, greaterThanOrEqualTo(weight.bottom));
    expect(at('Squat').top, greaterThanOrEqualTo(warmups.bottom));
    expect(removed.top, at('Squat').top);
    // Nothing to scroll: the rows are all in view.
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(list.position.maxScrollExtent, 0);
  });

  testWidgets('however many changes, all are there: the list scrolls and '
      'the buttons stay', (tester) async {
    await pump(
      tester,
      _change([for (var i = 0; i < 20; i++) 'Lift $i: Added']),
    );
    for (var i = 0; i < 20; i++) {
      expect(find.text('Lift $i'), findsOne);
    }
    expect(find.text('Lift 19').hitTestable(), findsNothing);
    final height = tester.getSize(find.byType(ChangeCard)).height;
    expect(height, lessThan(500));
    final acceptAt = tester.getRect(accept);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lift 19').hitTestable(), findsOne);
    expect(tester.getRect(accept), acceptAt);
    expect(accept.hitTestable(), findsOne);
    expect(deny.hitTestable(), findsOne);
  });

  testWidgets('large text on a small phone: the card leaves room above it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final change = _change([for (var i = 0; i < 5; i++) 'Lift $i: Added'])
      ..note = 'Something for your knees, and one for all you press with';
    await pump(tester, change);
    // The workout's own box is as tall as what is left, and more.
    expect(tester.getSize(find.byType(ChangeCard)).height, lessThan(400));
    expect(find.text(copy.changes.headingWorkout).hitTestable(), findsOne);
    expect(accept.hitTestable(), findsOne);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lift 4').hitTestable(), findsOne);
  });

  for (final (button, said) in [(accept, 'w:yes'), (deny, 'w:no')]) {
    testWidgets('answered $said once, the buttons off until it is in', (
      tester,
    ) async {
      await pump(tester, _change(['Squat: Removed']));
      expect(enabled(tester), isTrue);
      // Twice before a frame is drawn, then on the disabled buttons.
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(enabled(tester), isFalse);
      await tester.tap(accept);
      await tester.tap(deny);
      expect(answers, [said]);
      answered.complete(null);
      await tester.pump();
      expect(enabled(tester), isTrue);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('a problem is said, and it can be answered again', (
    tester,
  ) async {
    await pump(tester, _change(['Squat: Removed']));
    await tester.tap(accept);
    answered.complete('Your squat sets are done');
    await tester.pump();
    await tester.pump();
    expect(find.text('Your squat sets are done'), findsOne);
    expect(enabled(tester), isTrue);
  });
}
