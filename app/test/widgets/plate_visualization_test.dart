/// The inline bar draws heavier plates thicker, in either unit; under the
/// bar every drawing of a barbell is a fixed barbell, with steel ends.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'package:schlift/logic/plate_calculator.dart';
import 'package:schlift/logic/weight_units.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/plate_visualization.dart';

class _NoAccount implements CoreSource {
  @override
  Future<LocalCore> get ready => Completer<LocalCore>().future;

  @override
  int get generation => 0;
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  /// Every drawing of a barbell at [weightLb], in [unit].
  Future<void> pump(
    WidgetTester tester,
    double weightLb, {
    WeightUnit unit = WeightUnit.WEIGHT_UNIT_LB,
  }) async {
    final settings = SettingsProvider(WorkoutServiceWrapper(_NoAccount()))
      ..applyWeightUnitLocally(unit);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: Column(
              children: [
                PlateSummary(weightLb: weightLb),
                PlateBand(weightLb: weightLb),
                PlateVisualization(weightLb: weightLb),
                HalfBarbell(weightLb: weightLb),
              ],
            ),
          ),
        ),
      ),
    );
  }

  group('a fixed barbell', () {
    test('is every weight under the bar, in either unit', () {
      const lb = WeightUnit.WEIGHT_UNIT_LB;
      const kg = WeightUnit.WEIGHT_UNIT_KG;
      for (final w in [10.0, 25.0, 40.0]) {
        expect(
          isFixedBar(w, bar: standardBarWeight(lb)),
          isTrue,
          reason: '$w lb',
        );
      }
      for (final w in [0.0, 45.0, 95.0]) {
        expect(
          isFixedBar(w, bar: standardBarWeight(lb)),
          isFalse,
          reason: '$w lb',
        );
      }
      expect(isFixedBar(17.5, bar: standardBarWeight(kg)), isTrue);
      expect(isFixedBar(20, bar: standardBarWeight(kg)), isFalse);
      expect(lightestFixedBar(lb), 10);
      expect(lightestFixedBar(kg), 5);
      expect(fixedBarSize(40, lb), 1);
      expect(fixedBarSize(17.5, kg), 1);
      expect(fixedBarSize(20, lb), 0.5);
    });

    testWidgets('is drawn with steel ends and named, under the bar', (
      tester,
    ) async {
      await pump(tester, 25);
      // Two ends on the band and inline, one on each half bar.
      expect(find.byType(FixedBarEnd), findsNWidgets(6));
      expect(find.text(copy.workout.fixedBar), findsOneWidget);
      expect(find.text(copy.plates.fixedBar), findsOneWidget);
      expect(find.text(copy.workout.emptyBar), findsNothing);
      expect(find.byType(DumbbellShape), findsNothing);
      // Heavier bars have bigger ends.
      final light = tester.getSize(find.byType(FixedBarEnd).first);
      await pump(tester, 40);
      final heavy = tester.getSize(find.byType(FixedBarEnd).first);
      expect(heavy.height, greaterThan(light.height));
      expect(heavy.width, greaterThan(light.width));
    });

    testWidgets('in kilograms, under the 20 kg bar', (tester) async {
      await pump(
        tester,
        kilogramsToPounds(17.5),
        unit: WeightUnit.WEIGHT_UNIT_KG,
      );
      expect(find.byType(FixedBarEnd), findsNWidgets(6));
      await pump(
        tester,
        kilogramsToPounds(20),
        unit: WeightUnit.WEIGHT_UNIT_KG,
      );
      expect(find.byType(FixedBarEnd), findsNothing);
    });

    testWidgets('is not the empty bar, nor a loaded one', (tester) async {
      await pump(tester, 45);
      expect(find.byType(FixedBarEnd), findsNothing);
      expect(find.text(copy.workout.emptyBar), findsNWidgets(2));
      await pump(tester, 95);
      expect(find.byType(FixedBarEnd), findsNothing);
      expect(find.text(copy.plates.fixedBar), findsNothing);
    });
  });

  for (final unit in WeightUnit.values.where(
    (u) => u != WeightUnit.WEIGHT_UNIT_UNSPECIFIED,
  )) {
    test('heavier plates are never thinner, ${unit.name}', () {
      final plates = standardPlates(unit); // heaviest first
      for (var i = 1; i < plates.length; i++) {
        expect(
          inlinePlateWidth(plates[i - 1], unit),
          greaterThanOrEqualTo(inlinePlateWidth(plates[i], unit)),
          reason: '${plates[i - 1]} against ${plates[i]}',
        );
      }
    });
  }

  test('a 20 kg plate is drawn wider than a 10 kg one', () {
    const kg = WeightUnit.WEIGHT_UNIT_KG;
    expect(inlinePlateWidth(20, kg), greaterThan(inlinePlateWidth(10, kg)));
    expect(inlinePlateWidth(15, kg), greaterThan(inlinePlateWidth(10, kg)));
  });

  test('pound plates keep their widths', () {
    const lb = WeightUnit.WEIGHT_UNIT_LB;
    expect(
      <double>[45, 35, 25, 10, 5, 2.5].map((p) => inlinePlateWidth(p, lb)),
      [10, 9, 8, 6, 4, 2],
    );
  });
}
