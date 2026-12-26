/// The side menu fits the screen: every page in it, Settings and logging
/// out are in sight without scrolling, with the phone's text a step or two
/// larger too. Past that the pages scroll and Settings stays put.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/main_layout.dart';

import '../support/provider_harness.dart';

void main() {
  late ProviderHarness h;

  /// The menu open, its totals in, on a screen of [size] less the [top] and
  /// [bottom] the phone keeps, with the phone's text at [scale].
  Future<void> open(
    WidgetTester tester,
    Size size,
    double top,
    double bottom,
    double scale,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Schlift',
      packageName: 'schlift',
      version: '26.52.10',
      buildNumber: '1',
      buildSignature: '',
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({'squat': (200, 5)});
    });
    addTearDown(h.dispose);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final menu = GlobalKey<AppMenuHostState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          Provider<WorkoutServiceWrapper>.value(value: h.provider.service),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(
              authService: AuthService(grpcClient: grpc),
              grpcClient: grpc,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          builder: (_, child) => AppMenuHost(key: menu, child: child!),
          home: const Scaffold(),
        ),
      ),
    );
    menu.currentState!.open();
    final resting = find.text(copy.workout.resting);
    for (var i = 0; i < 100 && resting.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(resting, findsOneWidget);
  }

  double cutOff(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(Drawer),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .maxScrollExtent;

  for (final (name, size, top, bottom) in [
    ('iPhone mini', const Size(375, 812), 50.0, 34.0),
    ('iPhone 16', const Size(393, 852), 59.0, 34.0),
    ('Pixel', const Size(412, 915), 36.0, 24.0),
  ]) {
    for (final scale in [1.0, 1.24]) {
      testWidgets('all in sight on a $name, text at $scale', (tester) async {
        await open(tester, size, top, bottom, scale);
        expect(cutOff(tester), lessThan(0.5));
        expect(find.text(copy.menu.reportBug).hitTestable(), findsOneWidget);
        expect(find.text(copy.menu.settings).hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('text at its largest: pages scroll, Settings stays', (
    tester,
  ) async {
    await open(tester, const Size(393, 852), 59, 34, 1.6);
    expect(cutOff(tester), greaterThan(1));
    expect(find.text(copy.menu.settings).hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text(copy.menu.reportBug));
    await tester.pump();
    expect(find.text(copy.menu.reportBug).hitTestable(), findsOneWidget);
  });
}
