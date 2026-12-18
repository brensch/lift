import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/workout/workout_screen.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a superset split up shows each lift on its own', (tester) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    await tester.runAsync(() async {
      await h.start(['incline_bench_press', 'chin_up']);
      await h.provider.groupExercises(['incline_bench_press', 'chin_up']);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(body: WorkoutScreen()),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.runAsync(
      () => h.provider.ungroupExercises(['incline_bench_press', 'chin_up']),
    );
    await tester.pump();
    // Each lift its own section: the two must not share one GlobalKey.
    expect(tester.takeException(), isNull);
  });
}
