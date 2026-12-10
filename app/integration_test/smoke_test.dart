// Smoke test: the real app boots, reaches the backend, and shows the login
// screen. Proves the scenario and screenshot pipeline end to end.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/scenario.dart';
import 'support/quiet.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app launches to the login screen', (tester) async {
    await pumpApp(binding, tester);
    var seen = false;
    final waited = Stopwatch()..start();
    while (!seen && waited.elapsed.inSeconds < 15) {
      await tester.pump(frame);
      seen = find.text('Dev Login').evaluate().isNotEmpty;
    }
    await screenshot('smoke_00_login');

    expect(find.text('Dev Login'), findsWidgets);
  });
}
