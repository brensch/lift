import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_weight_provider.dart';
import 'package:schlift/screens/progress_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// Progress opens on the person's body weight: the latest, above every
/// lift, or with none yet a row that enters one.
void main() {
  const squat = 'squat';

  Future<(ProviderHarness, BodyWeightProvider)> boot(
    WidgetTester tester, {
    Map<String, (double, int)> lifts = const {},
    double? weighedKg,
  }) async {
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    final booted = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      if (lifts.isNotEmpty) await h.seedHistory(lifts);
      if (weighedKg != null) {
        await h.service.recordBodyWeight(
          weighedKg,
          measuredAtMs: DateTime.now().millisecondsSinceEpoch - 3600000,
        );
      }
      await h.settings.load();
      final bodyWeight = BodyWeightProvider(h.service, auth);
      await bodyWeight.load();
      return (h, bodyWeight);
    }))!;
    final (h, bodyWeight) = booted;
    addTearDown(h.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WorkoutServiceWrapper>.value(value: h.service),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(create: (_) => AccountSync(grpc)),
          ChangeNotifierProvider.value(value: bodyWeight),
        ],
        child: MaterialApp(theme: AppTheme.theme, home: const ProgressScreen()),
      ),
    );
    await settle(tester);
    return booted;
  }

  testWidgets('the body weight is the first item, in the user\'s unit', (
    tester,
  ) async {
    await boot(tester, lifts: {squat: (185, 5)}, weighedKg: 80);

    final row = find.text(copy.progress.bodyweight);
    expect(row, findsOneWidget);
    // 80 kg, in pounds: the account's unit.
    expect(find.text('176.4 lb'), findsOneWidget);
    expect(
      find.textContaining(copy.progress.bodyweightMeasured.split(' ').first),
      findsOneWidget,
    );
    final lift = find.text(exerciseName(squat));
    expect(lift, findsOneWidget);
    expect(
      tester.getTopLeft(row).dy,
      lessThan(tester.getTopLeft(lift).dy),
      reason: 'above every lift',
    );
  });

  testWidgets('with no weight yet, a tap enters one', (tester) async {
    final (_, bodyWeight) = await boot(tester);

    expect(find.text(copy.progress.bodyweight), findsOneWidget);
    expect(find.text(copy.progress.bodyweightNone), findsOneWidget);
    expect(find.text(copy.progress.bodyweightAdd), findsOneWidget);
    // Still there with no workout done.
    expect(find.text(copy.progress.empty), findsOneWidget);

    await tester.tap(find.text(copy.progress.bodyweight));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '180');
    await tester.tap(find.text(copy.settings.save));
    await settle(tester);

    expect(bodyWeight.readings, hasLength(1));
    expect(bodyWeight.kg, closeTo(81.6, 0.05), reason: '180 lb');
    expect(find.text('180.0 lb'), findsOneWidget);
    expect(find.text(copy.progress.bodyweightNone), findsNothing);
  });
}

/// Let the core's answers land: they come back on real async.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}
