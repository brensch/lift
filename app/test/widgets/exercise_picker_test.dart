/// Add exercises: what's picked is added by its button, in the order picked;
/// going back with some picked asks first.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/exercise_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The program's exercises, as the core lists them.
    ExerciseCatalog.setProgram(const [
      CatalogExercise(
        key: 'squat',
        name: 'Squat',
        shortName: 'Squat',
        weights: [MuscleShare('quads', 1), MuscleShare('glutes', 1)],
      ),
      CatalogExercise(
        key: 'bench_press',
        name: 'Bench Press',
        shortName: 'Bench',
        weights: [MuscleShare('chest', 1)],
      ),
      CatalogExercise(
        key: 'zercher_squat',
        name: 'Zercher Squat',
        shortName: 'Zercher',
        weights: [MuscleShare('quads', 1)],
      ),
    ]);
  });

  // The exercise drawings animate for ever, so there is no settling: pump
  // past the page's and the dialog's transitions instead.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<List<List<String>>> open(WidgetTester tester) async {
    final added = <List<String>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showExercisePicker(
                context: context,
                already: const {'zercher_squat'},
                onAdd: added.add,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text(copy.exercisePicker.searchHint), findsOneWidget);
    return added;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await settle(tester);
  }

  final c = copy.exercisePicker;

  testWidgets('picks are added in the order tapped, and it closes', (
    tester,
  ) async {
    final added = await open(tester);
    // One the workout has already isn't offered.
    expect(find.text('Zercher Squat'), findsNothing);
    final button = find.byType(FilledButton);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.tap(find.text('Squat'));
    await tester.pump();
    expect(find.text(c.addOne), findsOneWidget);
    await tester.tap(find.text('Bench Press'));
    await tester.pump();
    await tester.tap(find.text(c.addMany.replaceAll('{n}', '2')));
    await settle(tester);
    expect(added, [
      ['squat', 'bench_press'],
    ]);
    expect(find.text(c.searchHint), findsNothing);
  });

  testWidgets('going back with some picked asks first', (tester) async {
    final added = await open(tester);
    await tester.tap(find.text('Squat'));
    await tester.pump();
    await back(tester);
    expect(find.text(c.discardTitle), findsOneWidget);

    // Keep picking: the page and the pick are still there.
    await tester.tap(find.text(c.discardCancel));
    await settle(tester);
    expect(find.text(c.addOne), findsOneWidget);

    await back(tester);
    await tester.tap(find.text(c.discardConfirm));
    await settle(tester);
    expect(find.text(c.searchHint), findsNothing);
    expect(added, isEmpty);
  });

  testWidgets('going back with nothing picked just closes it', (tester) async {
    await open(tester);
    await back(tester);
    expect(find.text(c.discardTitle), findsNothing);
    expect(find.text(c.searchHint), findsNothing);
  });
}
