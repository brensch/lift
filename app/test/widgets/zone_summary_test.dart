// The time spent in each heart rate zone, added up from the readings.

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/heart_rate/models.dart';
import 'package:schlift/widgets/heart_rate/zone_summary.dart';

void main() {
  testWidgets('counts a reading until the next, and not a long gap', (
    tester,
  ) async {
    WorkoutHeartRatePoint at(int seconds, double bpm) => WorkoutHeartRatePoint(
      sampledAtMs: Int64(1798000000000 + seconds * 1000),
      bpm: bpm,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: ZoneSummary(
            zones: const [
              HeartRateZone('Z1', 'easy', 90, 110),
              HeartRateZone('Z2', 'steady', 110, 130),
            ],
            samples: [
              for (var s = 0; s < 90; s += 5) at(s, 100),
              for (var s = 90; s <= 120; s += 5) at(s, 120),
              // The watch away for ten minutes.
              at(720, 120),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('Z1  ${formatElapsedHms(90)}'), findsOneWidget);
    expect(find.textContaining('Z2  ${formatElapsedHms(30)}'), findsOneWidget);
  });
}
