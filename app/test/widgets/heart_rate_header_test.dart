/// The live heart-rate chart: its header (the reading, the watch button and
/// the zone's block) lays out on a narrow phone with large text, and its
/// line is coloured by zone over the chart's own y axis.
library;

import 'package:fixnum/fixnum.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/screens/workout/workout_pages.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/theme/schlift_spec.dart';
import 'package:schlift/widgets/heart_rate/heart_rate_chart.dart';
import 'package:schlift/widgets/heart_rate/models.dart';

/// A paired watch with the app on it.
class _Watch extends NoopWearableBridgeService {
  @override
  Future<bool> isWatchAppAvailable() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final (width, scale) in [(360.0, 1.3), (411.0, 1.3), (411.0, 2.0)]) {
    testWidgets('the header fits, ${width.round()}dp wide at text x$scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width * 3, 900 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      // Ten minutes of a workout, the last reading 127 (Z2 of max 200 is
      // 120-140), the rest between 100 and 130: part of the axis only.
      final now = DateTime.now();
      final startMs = now.millisecondsSinceEpoch - 10 * 60 * 1000;
      final samples = [
        for (var t = 0; t < 600; t += 5)
          WorkoutHeartRatePoint(
            sampledAtMs: Int64(startMs + t * 1000),
            bpm: 100.0 + (t % 150) / 5,
          ),
        WorkoutHeartRatePoint(
          sampledAtMs: Int64(startMs + 600 * 1000),
          bpm: 127,
        ),
      ];

      await tester.pumpWidget(
        Provider<WearableBridgeService>.value(
          value: _Watch(),
          child: MaterialApp(
            theme: AppTheme.theme,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: ListView(
                  children: [
                    HeartRateChart(
                      heartRateSamples: samples,
                      completedSets: const [],
                      workoutStartedAtMs: Int64(startMs),
                      now: now,
                      inset: 16,
                      headerAction: const OpenWatchButton(compact: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // No RenderFlex overflowed (the test would fail on its error).
      expect(tester.takeException(), isNull);

      // The watch button is all there, left of the zone's block.
      final button = find.byType(IconButton);
      expect(button, findsOneWidget);
      final buttonRect = tester.getRect(button);
      final zoneRect = tester.getRect(find.text('Z2'));
      expect(buttonRect.left, greaterThanOrEqualTo(0));
      expect(
        buttonRect.right,
        lessThanOrEqualTo(zoneRect.left),
        reason: 'the button at $buttonRect runs into the zone at $zoneRect',
      );

      // The line is coloured over the plot's own y axis, not over the
      // bounds of the readings in the window.
      final data = tester.widget<LineChart>(find.byType(LineChart)).data;
      final bar = data.lineBarsData.single;
      expect(data.minY, greaterThan(0));
      expect(bar.gradientArea, LineChartGradientArea.wholeChart);
      final expected = zoneGradient(
        zonesForMaxHr(defaultMaxHr),
        data.minY,
        data.maxY,
        schliftSpec.heartZones,
      );
      expect(bar.gradient, isA<LinearGradient>());
      final gradient = bar.gradient! as LinearGradient;
      expect(gradient.stops, expected.stops);
      expect(gradient.colors, expected.colors);

      // Stop the chart's clock.
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
