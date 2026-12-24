import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/exercise_blocks.dart';
import 'package:schlift/widgets/dialogs/sheet_stepper.dart';
import 'package:schlift/widgets/dialogs/weight_adjust_sheet.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// The pencil's sheet says the reps the row says: the working sets'. A
/// lift still ramping has no working sets yet, so no reps to change: the
/// rung keeps its own and the ramp decides what follows.
void main() {
  const lift = 'deadlift';

  Future<ProviderHarness> open(
    WidgetTester tester, {
    required bool history,
  }) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      if (history) await h.seedHistory({lift: (185, 5)});
      await h.settings.load();
      await h.start([lift]);
      return h;
    }))!;
    addTearDown(h.dispose);
    final block = blocksFromSets(
      h.provider.proposedSets.where((s) => !s.cancelled),
    ).firstWhere((b) => b.exercise == lift);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWeightAdjustSheet(
                context,
                block: block,
                provider: h.provider,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('a lift with working sets edits their reps', (tester) async {
    final h = await open(tester, history: true);
    final working = h.working(lift).where(isWorkingSet).toList();
    expect(working, isNotEmpty);

    expect(find.text(copy.setForm.reps), findsOneWidget);
    expect(find.text(copy.adjustWeight.sets), findsOneWidget);
    expect(find.text('${working.last.targetReps}'), findsWidgets);
  });

  testWidgets('a lift still ramping shows no reps it would not keep', (
    tester,
  ) async {
    final h = await open(tester, history: false);
    expect(h.working(lift).where(isWorkingSet), isEmpty);
    expect(h.working(lift).any((s) => s.calibration), isTrue);

    // Only the weight: the row's "× 5" is the rung's, the working sets'
    // reps come from where the ramp settles.
    expect(find.text(copy.setForm.reps), findsNothing);
    expect(find.text(copy.adjustWeight.sets), findsNothing);
    // Nor a rest: the ramp has its own between rungs.
    expect(find.text(copy.adjustWeight.rest), findsNothing);
  });

  testWidgets('back with a weight not saved asks first', (tester) async {
    await open(tester, history: true);
    await tester.tap(find.text('+5'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(copy.unsaved.title), findsOneWidget);
    await tester.tap(find.text(copy.unsaved.stay));
    await tester.pumpAndSettle();
    expect(find.text(copy.liveEdit.save), findsOneWidget);

    await tester.tap(find.text('−5'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget, reason: 'nothing to lose');
  });

  testWidgets('sets, reps and the rest are typed in', (tester) async {
    await open(tester, history: true);
    Finder field(String label) => find.descendant(
      of: find.ancestor(
        of: find.text(label.toUpperCase()).evaluate().isEmpty
            ? find.text(label)
            : find.text(label.toUpperCase()),
        matching: find.byType(SheetStepper),
      ),
      matching: find.byType(TextField),
    );
    String shown(String label) =>
        tester.widget<TextField>(field(label)).controller!.text;

    final c = copy.adjustWeight;
    await tester.enterText(field(c.sets), '7');
    await tester.enterText(field(copy.setForm.reps), '12');
    await tester.ensureVisible(field(c.rest));
    await tester.pumpAndSettle();
    await tester.tap(field(c.rest));
    await tester.pump();
    expect(shown(c.rest), isNot(contains(':')), reason: 'plain seconds');
    await tester.enterText(field(c.rest), '95');
    await tester.pump();
    expect(shown(c.rest), '95');
    expect(find.text(copy.liveEdit.save), findsOneWidget);
    // Left, it is a time again, and the others kept what was typed.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(shown(c.rest), '1:35');
    expect((shown(c.sets), shown(copy.setForm.reps)), ('7', '12'));

    // Out of range is brought in once left; nothing typed changes nothing.
    await tester.enterText(field(c.sets), '99');
    await tester.enterText(field(copy.setForm.reps), '');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect((shown(c.sets), shown(copy.setForm.reps)), ('20', '12'));
  });
}
