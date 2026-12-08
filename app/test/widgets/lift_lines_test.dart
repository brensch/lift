/// A workout summary's lift lines hold whatever a workout throws at them:
/// a long name, a pile of sets, warmups, drops, timed sets, supersets,
/// bodyweight, at a narrow phone's width and with large text. Nothing
/// overflows and nothing leaves the row.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/share/share_workout.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/lift_lines.dart';

ShareLift _lift(
  String name, {
  int warmups = 0,
  int sets = 5,
  double weight = 135,
  String group = '',
  Measure measure = Measure.MEASURE_UNSPECIFIED,
  bool drops = false,
}) => ShareLift(
  exercise: name,
  name: name,
  sets: sets,
  reps: sets * 5,
  volumeLb: weight * sets * 5,
  topWeightLb: weight,
  topReps: 5,
  group: group,
  warmups: [for (var i = 0; i < warmups; i++) ShareSet(45, 5)],
  done: [
    for (var i = 0; i < sets; i++)
      ShareSet(
        weight - (drops && i.isOdd ? 20 : 0),
        i == 2 ? 3 : 12,
        hit: i != 2,
        measure: measure,
        follows: drops && i.isOdd,
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  final lifts = [
    _lift('Squat', warmups: 4),
    _lift('Single-Arm Dumbbell Romanian Deadlift', warmups: 2, sets: 4),
    _lift('Bench Press', warmups: 6, sets: 20, weight: 1225.5),
    _lift('Pull-up', sets: 8, weight: 0, group: 'a'),
    _lift('Plank', sets: 3, weight: 0, measure: Measure.MEASURE_SECONDS),
    _lift('Curl', sets: 6, weight: 30, drops: true, group: 'a'),
  ];

  for (final width in [320.0, 412.0]) {
    for (final text in [1.0, 1.6]) {
      testWidgets('nothing overflows: ${width.round()}dp, text ×$text', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width * 3, 2400 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.theme,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 2400),
                textScaler: TextScaler.linear(text),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: LiftLines(
                    lifts: lifts,
                    unit: WeightUnit.WEIGHT_UNIT_LB,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        // Every name and figure inside the screen.
        for (final e in find.byType(Text).evaluate()) {
          final r = tester.getRect(find.byWidget(e.widget));
          expect(r.left, greaterThanOrEqualTo(0), reason: '$e');
          expect(r.right, lessThanOrEqualTo(width + 0.5), reason: '$e');
        }
      });
    }
  }

  test('only lifts that can be on one line set the circles\' size', () {
    expect(LiftLine.scaleFor([1.4, 2]), 1, reason: 'all fit as they are');
    expect(LiftLine.scaleFor([0.8, 1.2]), 0.8, reason: 'the tightest');
    expect(
      LiftLine.scaleFor([0.2, 0.9]),
      0.9,
      reason: 'a lift past saving wraps and shrinks no one',
    );
  });

  testWidgets('a lift that fits stays on one line at full size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412 * 3, 600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: LiftLines(
            lifts: [_lift('Row', sets: 3)],
            unit: WeightUnit.WEIGHT_UNIT_LB,
          ),
        ),
      ),
    );
    final circles = find.descendant(
      of: find.byType(Wrap),
      matching: find.byType(Container),
    );
    final tops = {
      for (final e in circles.evaluate())
        tester.getRect(find.byWidget(e.widget)).top.round(),
    };
    expect(tops, hasLength(1), reason: 'one line');
    expect(tester.getSize(circles.first).width, 28, reason: 'full size');
  });
}
