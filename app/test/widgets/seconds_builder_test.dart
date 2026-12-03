import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/widgets/seconds_builder.dart';

void main() {
  testWidgets('it rebuilds as its clock turns over, and only then', (
    tester,
  ) async {
    var builds = 0;
    final origin = DateTime.now().millisecondsSinceEpoch;
    await tester.pumpWidget(
      SecondsBuilder(
        origins: [origin],
        builder: (context, nowMs) {
          builds++;
          return const SizedBox();
        },
      ),
    );
    expect(builds, 1);
    // Each second a turn: one rebuild each, none between.
    for (var second = 1; second <= 3; second++) {
      await tester.pump(const Duration(milliseconds: 500));
      expect(builds, second);
      await tester.pump(const Duration(milliseconds: 600));
      expect(builds, second + 1);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with no clock it never rebuilds by itself', (tester) async {
    var builds = 0;
    await tester.pumpWidget(
      SecondsBuilder(
        origins: const [],
        builder: (context, nowMs) {
          builds++;
          return const SizedBox();
        },
      ),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(builds, 1);
  });

  testWidgets('out of sight it waits, and catches up when back', (
    tester,
  ) async {
    var builds = 0;
    final origin = DateTime.now().millisecondsSinceEpoch;
    Widget at({required bool shown}) => TickerMode(
      enabled: shown,
      child: SecondsBuilder(
        origins: [origin],
        builder: (context, nowMs) {
          builds++;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(at(shown: false));
    await tester.pump(const Duration(seconds: 5));
    expect(builds, 1, reason: 'a page under another counts nothing');
    await tester.pumpWidget(at(shown: true));
    expect(builds, 2, reason: 'back in sight: drawn at once');
    await tester.pump(const Duration(milliseconds: 1100));
    expect(builds, 3);
    await tester.pumpWidget(const SizedBox());
  });

  // The test's timers run on a fake clock and DateTime.now() on the real
  // one, so each case looks at one moment only.
  testWidgets('a moments builder rebuilds when its moment comes', (
    tester,
  ) async {
    var builds = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    await tester.pumpWidget(
      MomentsBuilder(
        moments: [now - 1000, now + 2000],
        builder: (context, nowMs) {
          builds++;
          return const SizedBox();
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    expect(builds, 1, reason: 'not between');
    await tester.pump(const Duration(milliseconds: 600));
    expect(builds, 2, reason: 'the moment came');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with every moment past it never rebuilds by itself', (
    tester,
  ) async {
    var builds = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    await tester.pumpWidget(
      MomentsBuilder(
        moments: [now - 1000, 0],
        builder: (context, nowMs) {
          builds++;
          return const SizedBox();
        },
      ),
    );
    await tester.pump(const Duration(seconds: 10));
    expect(builds, 1);
  });
}
