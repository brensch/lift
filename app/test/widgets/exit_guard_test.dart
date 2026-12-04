/// Back on the lowest page asks before the app closes, and keeps asking
/// after something has opened and closed over it.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/widgets/exit_guard.dart';

void main() {
  testWidgets('Android is told the app handles back, before and after a '
      'dialog over the shell', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final told = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          told.add(call.arguments as bool);
        }
        return null;
      },
    );
    // The app's shape: the guard on the shell's page, home inside it.
    final router = GoRouter(
      routes: [
        ShellRoute(
          pageBuilder: (context, state, child) =>
              MaterialPage(child: ExitGuard(child: child)),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const Scaffold(body: Text('home')),
            ),
          ],
        ),
      ],
    );
    // Only a running app tells Android anything.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(told.last, isTrue);

    // A dialog on the root navigator, opened and closed: the root has the
    // last word, and it must still say the app handles back.
    final root = router.routerDelegate.navigatorKey.currentContext!;
    showDialog<void>(context: root, builder: (_) => const Text('dialog'));
    await tester.pumpAndSettle();
    Navigator.of(root).pop();
    await tester.pumpAndSettle();
    expect(told.last, isTrue);

    // And back there asks.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(copy.startup.exitTitle), findsOneWidget);

    debugDefaultTargetPlatformOverride = null;
  });
}
