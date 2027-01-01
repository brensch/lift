import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/screens/sort_lifts_screen.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// An import's exercises that none of the lifts was wait on Sort lifts:
/// one counted as a lift of the person's after all takes its workouts
/// with it and stops waiting.
void main() {
  const csv =
      'Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\n'
      '2024-03-04 18:00:00,Push,1h,Strict Military Press (Barbell),1,95,5,0,0,,,\n'
      '2024-03-04 18:00:00,Push,1h,Kettle bell tilt,1,20,10,0,0,,,\n';

  testWidgets('a waiting lift counted as one of the person\'s', (tester) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      final preview = await h.provider.previewImport(
        csv,
        WeightUnit.WEIGHT_UNIT_LB,
      );
      await h.provider.importFile(
        csv,
        WeightUnit.WEIGHT_UNIT_LB,
        {for (final e in preview.exercises) e.name: e.draft.key},
        [for (final e in preview.exercises) e.draft],
      );
      return h;
    }))!;
    addTearDown(h.dispose);
    // A phone's screen.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    expect(unsortedLifts.map((e) => e.name), [
      'Strict Military Press (Barbell)',
      'Kettle bell tilt',
    ]);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: h.provider,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const SortLiftsScreen(),
        ),
      ),
    );
    await settle(tester);
    final c = copy.sortLifts;
    expect(find.text(c.intro.replaceAll('{n}', '2')), findsOneWidget);
    expect(
      find.textContaining('${c.maybeHeading}: Overhead Press'),
      findsOneWidget,
    );

    await tester.tap(find.text('Strict Military Press (Barbell)'));
    await settle(tester);
    await tester.tap(find.text('Overhead Press'));
    await settle(tester);
    await tester.tap(find.text(c.confirm));
    await settle(tester);

    expect(
      find.text(
        c.moved.replaceAll('{n}', '1').replaceAll('{lift}', 'Overhead Press'),
      ),
      findsOneWidget,
    );
    expect(find.text(c.intro.replaceAll('{n}', '1')), findsOneWidget);
    expect(unsortedLifts.map((e) => e.name), ['Kettle bell tilt']);
    expect(
      ExerciseCatalog.all.any((e) => e.name.startsWith('Strict Military')),
      false,
    );
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    // Sheets and dialogs slide in on the test's clock.
    await tester.pump(const Duration(milliseconds: 50));
  }
}
