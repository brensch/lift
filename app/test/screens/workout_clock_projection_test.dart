/// The Time page's bar shows the workout as it now looks: the time so far,
/// what is left after it in a light fill, a tick where the plan ended, and
/// a line saying the three numbers.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/workout/workout_breakdown.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/split_bar.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const parts = [
    ('Lifting', 300, Color(0xFF00AA00)),
    ('Resting', 600, Color(0xFF0000AA)),
    ('Yapping', 100, Color(0xFFAA0066)),
  ];

  Future<void> bar(
    WidgetTester tester,
    ({int done, int ahead, int planned}) projection,
  ) async {
    tester.view.physicalSize = const Size(400 * 3, 300 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: SplitBar(
            parts: parts,
            format: formatElapsedClock,
            projection: projection,
            legend: 'legend',
          ),
        ),
      ),
    );
  }

  /// The fills in the bar, left to right.
  List<Rect> fills(WidgetTester tester) =>
      tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((b) => tester.getRect(find.byWidget(b)))
          .where((r) => (r.height - 40).abs() < 0.5)
          .toList()
        ..sort((a, b) => a.left.compareTo(b.left));

  testWidgets('running long: the track is the projection, the tick inside', (
    tester,
  ) async {
    // 1000 s so far, 1000 left, planned 1600: the tick 80% along.
    await bar(tester, (done: 1000, ahead: 1000, planned: 1600));
    expect(tester.takeException(), isNull);
    final f = fills(tester);
    // Three parts, then what is left: half the bar.
    expect(f, hasLength(4));
    expect(f.last.width, closeTo(200, 1));
    expect(f.last.right, closeTo(400, 1));
    final tick = tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .map((b) => tester.getRect(find.byWidget(b)))
        .singleWhere((r) => r.width < 4 && r.height > 41);
    expect(tick.center.dx, closeTo(320, 1.5));
    expect(find.text('legend'), findsOneWidget);
  });

  testWidgets('ahead of plan: the track is the plan, its end the tick', (
    tester,
  ) async {
    // 1000 s so far, 600 left, planned 2000: the bar stops at 80%.
    await bar(tester, (done: 1000, ahead: 600, planned: 2000));
    final f = fills(tester);
    expect(f.last.right, closeTo(320, 1));
    final tick = tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .map((b) => tester.getRect(find.byWidget(b)))
        .singleWhere((r) => r.width < 4 && r.height > 41);
    expect(tick.right, closeTo(400, 0.5));
  });

  group('on a workout under way', () {
    late ProviderHarness h;
    tearDown(() => h.dispose());

    String legendOf(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .singleWhere((s) => s.contains(' · '));

    Future<void> page(WidgetTester tester) => tester.pumpWidget(
      ChangeNotifierProvider<WorkoutProvider>.value(
        value: h.provider,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => breakdownBar(
                context,
                context.watch<WorkoutProvider>(),
                Clock.nowMs(),
                large: true,
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('planned, now and left, and left shrinks as sets are done', (
      tester,
    ) async {
      await tester.runAsync(() async {
        h = await ProviderHarness.boot();
        await h.seedHistory({'squat': (185, 5), 'lateral_raise': (20, 10)});
        await h.start(['squat', 'lateral_raise']);
      });
      final planned = h.provider.workout!.plannedSeconds;
      expect(planned, greaterThan(0));
      final fresh = h.provider.left!.seconds;
      // Fresh, what is left is what was planned.
      expect((fresh - planned).abs(), lessThanOrEqualTo(2));
      await page(tester);
      final c = copy.clockPage;
      final legend = legendOf(tester);
      expect(
        legend,
        startsWith(c.planned.replaceAll('{time}', formatElapsedClock(planned))),
      );
      expect(
        legend,
        endsWith(c.left.replaceAll('{time}', formatElapsedClock(fresh))),
      );

      final first = h.working('squat').first;
      await tester.runAsync(
        () => h.provider.completeSet(first.id, 5, first.targetWeight),
      );
      await tester.pump();
      expect(h.provider.left!.seconds, lessThan(fresh));
      expect(h.provider.left!.gapSeconds, greaterThan(0));
      expect(h.provider.workout!.plannedSeconds, planned);
    });

    /// The figures under Lifting, Resting and Yapping, in seconds.
    List<int> parts(WidgetTester tester) => [
      for (final (_, seconds, _)
          in tester.widget<SplitBar>(find.byType(SplitBar)).parts)
        seconds,
    ];

    testWidgets('the rest running counts as it runs, not whole', (
      tester,
    ) async {
      await tester.runAsync(() async {
        h = await ProviderHarness.boot();
        await h.seedHistory({'squat': (185, 5)});
        await h.start(['squat']);
        final first = h.working('squat').first;
        final at = h.provider.workout!.startedAtMs.toInt();
        await h.provider.startSet(first.id, startedAtMs: at);
        await h.provider.completeSet(
          first.id,
          5,
          first.targetWeight,
          completedAtMs: at + 30000,
        );
        addTearDown(Clock.reset);
        // Forty seconds into a rest of three minutes.
        Clock.set(DateTime.fromMillisecondsSinceEpoch(at + 70500));
        expect(h.provider.restNowSeconds, 180);
      });
      await page(tester);
      expect(parts(tester), [30, 40, 0]);
      // Cut short by the next set, it stays what it was.
      await tester.runAsync(() async {
        final second = h.working('squat')[1];
        final at = h.provider.workout!.startedAtMs.toInt();
        await h.provider.startSet(second.id, startedAtMs: at + 70000);
        Clock.set(DateTime.fromMillisecondsSinceEpoch(at + 90500));
      });
      await tester.pumpWidget(const SizedBox());
      await page(tester);
      expect(parts(tester), [50, 40, 0]);
    });
  });
}
