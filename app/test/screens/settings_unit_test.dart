import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/logic/weight_units.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/body_provider.dart';
import 'package:schlift/screens/settings_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// A unit picked in Settings replans home in it: the plans (and the weight
/// steps the workout's selectors use) are on the new unit's grid at once.
void main() {
  const squat = 'squat';

  testWidgets('picking kilograms replans home in kilograms', (tester) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.seedHistory({squat: (185, 5)});
      await h.settings.load();
      return h;
    }))!;
    addTearDown(h.dispose);
    expect(h.provider.weightStepOf(squat), 5, reason: 'lb plans first');

    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(create: (_) => AccountSync(grpc)),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => BodyProvider(h.service, auth)),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const SettingsGroupScreen(group: SettingsGroup.personalise),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text(copy.settings.weightUnit));
    await tester.pumpAndSettle();
    await tester.tap(find.text(copy.settings.kilograms));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    expect(h.settings.weightUnit, WeightUnit.WEIGHT_UNIT_KG);
    expect(
      h.provider.weightStepOf(squat) / poundsPerKilogram,
      closeTo(2.5, 0.01),
    );
  });

  testWidgets('each group opens its page, with the rows it used to head', (
    tester,
  ) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        for (final group in SettingsGroup.values)
          GoRoute(
            path: group.path,
            builder: (_, __) => SettingsGroupScreen(group: group),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider(
            create: (_) => AccountSync(GrpcClient(host: '127.0.0.1', port: 1)),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final c = copy.settings;
    for (final (group, row) in [
      (SettingsGroup.personalise, c.plateColours),
      (SettingsGroup.learn, copy.learn.tutorial),
      (SettingsGroup.account, c.passkeys),
      (SettingsGroup.behind, c.logs),
    ]) {
      expect(find.text(row), findsNothing);
      await tester.tap(find.text(group.title));
      await tester.pumpAndSettle();
      expect(find.text(row), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
    }
  });
}
