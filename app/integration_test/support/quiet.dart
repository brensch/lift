// Waiting for the app, never sleeping: see Scenario's "Waiting, never
// sleeping". Shared by scenarios that drive the tester themselves.

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/busy.dart';

/// One frame: what a poll pumps between looks.
const frame = Duration(milliseconds: 16);

/// Until the app has nothing in hand (no call into the core or to the
/// server, no page being read) and no route moving, two frames running.
/// [seconds] bounds a failure; it is not a wait.
Future<void> quietApp(WidgetTester tester, {int seconds = 15}) async {
  var still = 0;
  final waited = Stopwatch()..start();
  while (still < 2) {
    await tester.pump(frame);
    still = Busy.idle ? still + 1 : 0;
    if (waited.elapsed.inSeconds >= seconds) {
      throw StateError(
        'the app never went quiet in ${seconds}s '
        '(${Busy.calls} calls under way, routes moving: ${RouteMotion.moving})',
      );
    }
  }
}
