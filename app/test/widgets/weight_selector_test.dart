/// Picking a weight: the steps, the lightest fixed barbell and the top, the
/// unit, and
/// a typed weight kept as it was typed, with what no plates make of it
/// said under them.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'package:schlift/logic/weight_units.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/weight_selector.dart';
import 'package:schlift/widgets/plate_visualization.dart';

class _NoAccount implements CoreSource {
  @override
  Future<LocalCore> get ready => Completer<LocalCore>().future;

  @override
  int get generation => 0;
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  /// The selector as a sheet holds it: the weight it gives out comes back
  /// in. Returns every weight it gave out, in pounds.
  Future<List<double>> pump(
    WidgetTester tester, {
    required double weightLb,
    required double stepLb,
    bool barbell = true,
    Dumbbells dumbbells = Dumbbells.none,
    WeightUnit unit = WeightUnit.WEIGHT_UNIT_LB,
  }) async {
    tester.view.physicalSize = const Size(412 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider(WorkoutServiceWrapper(_NoAccount()))
      ..applyWeightUnitLocally(unit);
    final given = <double>[];
    var weight = weightLb;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => WeightSelector(
                weightLb: weight,
                stepLb: stepLb,
                barbell: barbell,
                dumbbells: dumbbells,
                onChanged: (lb) {
                  given.add(lb);
                  setState(() => weight = lb);
                },
              ),
            ),
          ),
        ),
      ),
    );
    return given;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
  }

  testWidgets('steps the lift\'s step and a big plate pair, in pounds', (
    tester,
  ) async {
    final given = await pump(tester, weightLb: 135, stepLb: 5);
    await tap(tester, '+5');
    await tap(tester, '+45');
    await tap(tester, '−5');
    expect(given, [140, 185, 180]);
  });

  testWidgets('a barbell goes under the bar on fixed barbells, never under '
      'the lightest, nor anything over the top', (tester) async {
    final given = await pump(tester, weightLb: 50, stepLb: 5);
    await tap(tester, '−45');
    expect(given.last, 10);
    await tap(tester, '+5');
    expect(given.last, 15);
    expect(find.text(copy.workout.fixedBar), findsOneWidget);

    final kg = await pump(
      tester,
      weightLb: kilogramsToPounds(22.5),
      stepLb: kilogramsToPounds(2.5),
      unit: WeightUnit.WEIGHT_UNIT_KG,
    );
    await tap(tester, '−20');
    expect(poundsToKilograms(kg.last), closeTo(5, 0.01));

    final heavy = await pump(tester, weightLb: 640, stepLb: 5);
    await tap(tester, '+45');
    expect(heavy.last, 650);
  });

  testWidgets('a lift off the bar goes down to nothing', (tester) async {
    final given = await pump(tester, weightLb: 10, stepLb: 5, barbell: false);
    await tap(tester, '−25');
    expect(given.last, 0);
  });

  testWidgets('a pair of dumbbells: each dumbbell\'s weight, stepping 2.5, '
      'with the pair\'s total', (tester) async {
    final given = await pump(
      tester,
      weightLb: 20,
      stepLb: 2.5,
      barbell: false,
      dumbbells: Dumbbells.pair,
    );
    expect(find.text(copy.weightPicker.eachDumbbell), findsOneWidget);
    expect(find.text(copy.weightPicker.oneDumbbell), findsNothing);
    expect(find.text('40 lb total'), findsOneWidget);
    await tap(tester, '+2.5');
    await tap(tester, '+2.5');
    await tap(tester, '−2.5');
    expect(given, [22.5, 25, 22.5]);
    expect(find.text('22.5'), findsOneWidget);
    expect(find.text('45 lb total'), findsOneWidget);
  });

  testWidgets('one dumbbell: its weight, and no total', (tester) async {
    final given = await pump(
      tester,
      weightLb: 35,
      stepLb: 2.5,
      barbell: false,
      dumbbells: Dumbbells.one,
    );
    expect(find.text(copy.weightPicker.oneDumbbell), findsOneWidget);
    expect(find.text(copy.weightPicker.eachDumbbell), findsNothing);
    expect(find.textContaining('total'), findsNothing);
    await tap(tester, '+2.5');
    expect(given, [37.5]);
    expect(find.text('37.5'), findsOneWidget);
  });

  testWidgets('in kilograms it steps kilograms and gives out pounds', (
    tester,
  ) async {
    const kg = WeightUnit.WEIGHT_UNIT_KG;
    final given = await pump(
      tester,
      weightLb: kilogramsToPounds(60),
      stepLb: kilogramsToPounds(2.5),
      unit: kg,
    );
    await tap(tester, '+2.5');
    await tap(tester, '+20');
    expect(given.map((lb) => displayWeightFromPounds(lb, kg)), [
      closeTo(62.5, 1e-6),
      closeTo(82.5, 1e-6),
    ]);
  });

  testWidgets('2.5 is over 5, in either unit; dumbbells have their one step', (
    tester,
  ) async {
    const kg = WeightUnit.WEIGHT_UNIT_KG;
    for (final (unit, step) in [
      (WeightUnit.WEIGHT_UNIT_LB, 5.0),
      (kg, kilogramsToPounds(2.5)),
    ]) {
      await pump(tester, weightLb: 135, stepLb: step, unit: unit);
      for (final sign in ['+', '−']) {
        final small = tester.getCenter(find.text('${sign}2.5'));
        final five = tester.getCenter(find.text('${sign}5'));
        expect(small.dx, five.dx);
        expect(small.dy, lessThan(five.dy));
      }
    }
    final given = await pump(tester, weightLb: 135, stepLb: 5);
    await tap(tester, '+2.5');
    expect(given.last, 137.5);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('1.25'), findsOneWidget);
    expect(find.textContaining('custom'), findsNothing);

    await pump(tester, weightLb: 20, stepLb: 2.5, barbell: false);
    expect(find.text('+5'), findsNothing);
  });

  testWidgets('nothing moves as a decimal or a custom line comes and goes', (
    tester,
  ) async {
    await pump(tester, weightLb: 185, stepLb: 5);
    (Rect, double?, double) seen() => (
      tester.getRect(find.text('lb')),
      tester.widget<TextField>(find.byType(TextField)).style?.fontSize,
      tester.getRect(find.byType(HalfBarbell)).top,
    );
    final before = seen();
    await tap(tester, '+2.5');
    expect(find.text('187.5'), findsOneWidget);
    expect(seen(), before);
    await tester.enterText(find.byType(TextField), '185.3');
    await tester.pump();
    expect(find.textContaining('(custom)'), findsOneWidget);
    expect(seen(), before);
  });

  testWidgets('a small step under the bar is 2.5 too', (tester) async {
    final given = await pump(tester, weightLb: 45, stepLb: 5);
    await tap(tester, '−2.5');
    await tap(tester, '−2.5');
    await tap(tester, '+2.5');
    await tap(tester, '+2.5');
    expect(given, [42.5, 40, 42.5, 45]);
  });

  testWidgets('a typed weight stays as typed, and only its range is held', (
    tester,
  ) async {
    final given = await pump(tester, weightLb: 135, stepLb: 5);
    final field = find.byType(TextField);

    await tester.enterText(field, '187.3');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(given.last, 187.3);
    expect(find.text('187.3'), findsOneWidget);
    // (187.3 − 45) / 2 is 71.15: 45, 25, and 1.15 no plate makes.
    expect(find.text('1.15 (custom)'), findsOneWidget);
    // A step from it is exactly that step.
    await tap(tester, '+5');
    expect(given.last, closeTo(192.3, 1e-9));
    expect(find.text('192.3'), findsOneWidget);

    await tester.enterText(field, '4000');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(given.last, 650);
    expect(find.text('650'), findsOneWidget);
  });

  testWidgets('a typed weight is given out in range while the field still '
      'has focus, as typed on screen', (tester) async {
    // A save tapped with the keyboard up never takes the field's focus.
    final given = await pump(tester, weightLb: 135, stepLb: 5);
    final field = find.byType(TextField);

    await tester.enterText(field, '4000');
    await tester.pump();
    expect(given.last, 650);
    expect(find.text('4000'), findsOneWidget);

    await tester.enterText(field, '1');
    await tester.pump();
    expect(given.last, 10);

    await tester.enterText(field, '137');
    await tester.pump();
    expect(given.last, 137);
    expect(find.text('137'), findsOneWidget);
  });

  testWidgets('the slider stays on the step\'s grid', (tester) async {
    final given = await pump(tester, weightLb: 135, stepLb: 5);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 10);
    expect(slider.max, 650);
    // It has no notches of its own (they make the thumb trail the finger):
    // wherever it is dragged to, the weight given out is on the grid.
    expect(slider.divisions, isNull);
    slider.onChanged!(151.7);
    await tester.pump();
    expect(given.last, 150);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 150);
  });
}
