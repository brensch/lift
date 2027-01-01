/// A figure from when it is opened until it is closed: what it draws on, when
/// it draws, and what it does when it can't.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_ink.dart' show FigureSide;
import 'package:schlift/figure/figure_moves.dart';
import 'package:schlift/figure/figure_pose.dart';
import 'package:schlift/figure/figure_renderer.dart';
import 'package:schlift/figure/figure_row.dart';
import 'package:schlift/figure/figure_still.dart';
import 'package:schlift/figure/figure_view.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/fake_figure.dart';

const _step = Duration(milliseconds: 16);

void main() {
  late FakeChip chip;
  late int reads;

  setUp(() {
    chip = FakeChip();
    reads = 0;
    FigureMoves.startOver(() async {
      reads++;
      return chip.engine;
    });
  });

  Widget app(Widget child, {Size size = const Size(300, 300)}) => MaterialApp(
    theme: AppTheme.theme,
    home: Center(
      child: SizedBox.fromSize(size: size, child: child),
    ),
  );

  /// On a phone set to show less, where it doesn't turn by itself: an iPhone
  /// says so in a way of its own.
  Widget calm(Widget child, {bool iPhone = false}) => app(
    Builder(
      builder: (context) => MediaQuery(
        data: iPhone
            ? MediaQuery.of(context).copyWith(reduceMotion: true)
            : MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child,
      ),
    ),
  );

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(_step);
    }
  }

  /// Everything closed, and what waited for the next figure let go.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 31));
  }

  bool atRest() => SchedulerBinding.instance.transientCallbackCount == 0;

  ui.Image? shown(WidgetTester tester) =>
      tester.widget<RawImage>(find.byType(RawImage)).image;

  test('hardly any work shows, and more shows more', () {
    expect(figureTone(0), 0);
    expect(figureTone(0.01), greaterThan(0.25));
    expect(figureTone(0.5), greaterThan(figureTone(0.25) + 0.1));
    expect(figureTone(1), 1);
    // One asked about that does nothing: seen, and far from worked.
    expect(figureTone(figureAsked), greaterThan(0));
    expect(figureTone(figureAsked), lessThan(figureTone(0.001) / 2));
  });

  testWidgets('a picture comes in on a small muscle, not on a large one', (
    tester,
  ) async {
    Future<List<double>> seen(String? near) async {
      await tester.pumpWidget(app(FigureStill(near: near)));
      await frames(tester, 5);
      return chip.views.last;
    }

    // How much larger than the whole figure things are, upright.
    final whole = await seen(null);
    final large = await seen('latissimus_dorsi');
    final small = await seen('anconeus');
    expect(large, whole);
    expect(small, isNot(whole));
    // Still upright and from the same side: only nearer, and off the middle.
    expect(small[5], closeTo(whole[5], 0.01));
    expect(small[13], isNot(closeTo(whole[13], 0.01)));
    expect(small[15].abs(), lessThan(whole[15].abs() * 0.7));
    await close(tester);
  });

  group('one that moves', () {
    testWidgets('draws each frame into the same four pictures', (tester) async {
      await tester.pumpWidget(app(const FigureView(move: 'squat')));
      await frames(tester, 20);
      expect(chip.drawn.length, greaterThan(15));
      expect(chip.made, hasLength(4));
      expect(chip.passes, 1);
      await close(tester);
      expect(chip.held, isEmpty);
    });

    testWidgets('a tap stops it, and the next has it go on', (tester) async {
      await tester.pumpWidget(app(const FigureView(move: 'squat')));
      await frames(tester, 5);
      // One tap is told from two once a second could have come.
      Future<void> tap() async {
        await tester.tap(find.byType(FigureView));
        await tester.pump(const Duration(milliseconds: 400));
        await frames(tester, 3);
      }

      await tap();
      expect(atRest(), isTrue);
      final stopped = chip.drawn.length;
      await frames(tester, 10);
      expect(chip.drawn.length, stopped);
      await tap();
      await frames(tester, 10);
      expect(chip.drawn.length, greaterThan(stopped + 5));
      await close(tester);
    });

    testWidgets('turns by itself, but not once touched, stopped or neared', (
      tester,
    ) async {
      final figure = find.byType(FigureView);
      Future<bool> turns(int count) async {
        await frames(tester, 2);
        final before = chip.views.last[0];
        await frames(tester, count);
        return (chip.views.last[0] - before).abs() > 0.02;
      }

      Future<void> tap(int times) async {
        for (var i = 0; i < times; i++) {
          await tester.tap(figure);
          await tester.pump(const Duration(milliseconds: 60));
        }
        await tester.pump(const Duration(milliseconds: 400));
        await frames(tester, 60);
      }

      for (final move in [null, 'squat']) {
        await tester.pumpWidget(app(FigureView(key: UniqueKey(), move: move)));
        expect(await turns(120), isTrue);
        // Left for a while as somebody turned it.
        await tester.drag(figure, const Offset(20, 0));
        await frames(tester, 60);
        expect(await turns(60), isFalse);
        await frames(tester, 120);
        expect(await turns(120), isTrue);
        await tap(1);
        expect(await turns(300), isFalse);
        expect(atRest(), isTrue);
        await tap(1);
        expect(await turns(120), isTrue);
        await tap(2);
        await frames(tester, 200);
        expect(await turns(120), isFalse);
        await tap(2);
        await frames(tester, 60);
        expect(await turns(120), isTrue);
      }
      await close(tester);
    });

    testWidgets('a drag up or down tips it, and the page stays', (
      tester,
    ) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        calm(
          ListView(
            controller: page,
            children: const [
              SizedBox(height: 300, child: FigureView()),
              SizedBox(height: 2000),
            ],
          ),
        ),
      );
      await frames(tester, 60);
      // How much of up is towards the eye: none, seen level.
      double tipped() => chip.views.last[7].abs();
      final level = tipped();
      final held = await tester.startGesture(
        tester.getCenter(find.byType(FigureView)),
      );
      for (var i = 0; i < 20; i++) {
        await held.moveBy(const Offset(0, 3));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await held.up();
      await frames(tester, 60);
      expect(tipped(), greaterThan(level + 0.3));
      expect(page.offset, 0);
      await tester.drag(find.byType(FigureView), const Offset(0, -80));
      await frames(tester, 10);
      expect(page.offset, 0);
      await close(tester);
    });

    testWidgets('a body being changed turns to show what changes', (
      tester,
    ) async {
      Future<List<double>> changed({double mix = 0, double cake = 0}) async {
        await tester.pumpWidget(calm(FigureView(mix: mix, cake: cake)));
        await frames(tester, 120);
        return [...chip.views.last];
      }

      final front = await changed();
      // Turned and tipped by hand first.
      await tester.drag(find.byType(FigureView), const Offset(90, 60));
      await frames(tester, 10);
      expect(chip.views.last[0], isNot(closeTo(front[0], 0.05)));
      final slid = await changed(mix: 0.4);
      for (final (i, n) in slid.indexed) {
        expect(n, closeTo(front[i], 0.02), reason: '$i');
      }
      // Behind, across is the other way.
      expect((await changed(mix: 0.4, cake: 0.5))[0] * front[0], lessThan(0));
      expect((await changed(mix: 0.9, cake: 0.5))[0], closeTo(front[0], 0.02));
      await close(tester);
    });

    testWidgets('a muscle picked out turns it there, and all in view', (
      tester,
    ) async {
      Future<void> look(Set<String>? focus, FigureSide side) async {
        await tester.pumpWidget(calm(FigureView(focus: focus, side: side)));
        await frames(tester, 120);
      }

      void expectView(List<double> wanted) {
        for (final (i, n) in chip.views.last.indexed) {
          expect(n, closeTo(wanted[i], 0.02), reason: '$i');
        }
      }

      await look(null, FigureSide.back);
      final behind = chip.views.last;
      await look(null, FigureSide.front);
      final front = chip.views.last;
      expect(front[0], closeTo(-behind[0], 0.02));

      // Turned by hand, and come nearer.
      await tester.drag(find.byType(FigureView), const Offset(70, 20));
      await frames(tester, 60);
      await tester.tap(find.byType(FigureView));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byType(FigureView));
      await frames(tester, 60);
      expect(chip.views.last[0], isNot(closeTo(front[0], 0.1)));

      await look({'latissimus_dorsi'}, FigureSide.back);
      expectView(behind);
      await look({'biceps_brachii_long'}, FigureSide.front);
      expectView(front);
      await close(tester);
    });

    testWidgets('all of it is in the frame from every side, looked down on', (
      tester,
    ) async {
      final engine = chip.engine;
      for (final key in ['calf_raise', 'cable_fly', 'prone_swimmer']) {
        final move = engine.library.read(key);
        await tester.pumpWidget(
          app(
            FigureView(key: Key(key), move: key),
            size: const Size(600, 300),
          ),
        );
        await frames(tester, 5);
        final m = chip.views.last;
        final pose = FigurePose(engine.body, engine.library, move);
        final points = pose.cloud(move.moments, 0);
        double middle(int c) {
          final its = [for (var i = c; i < points.length; i += 3) points[i]];
          return (its.reduce(math.min) + its.reduce(math.max)) / 2;
        }

        final (mx, mz) = (middle(0), middle(2));
        var most = 0.0;
        for (var i = 0; i < points.length; i += 3) {
          final (x, z) = (points[i] - mx, points[i + 2] - mz);
          for (var turn = 0.0; turn < 2 * math.pi; turn += math.pi / 12) {
            final (s, c) = (math.sin(turn), math.cos(turn));
            final at = [mx + x * c + z * s, points[i + 1], mz + z * c - x * s];
            double seen(int r) =>
                m[r] * at[0] + m[r + 4] * at[1] + m[r + 8] * at[2] + m[r + 12];
            most = math.max(
              most,
              math.max(seen(0).abs(), seen(1).abs()) / seen(3),
            );
          }
        }
        expect(most, inInclusiveRange(0.85, 1.001), reason: key);
      }
      await close(tester);
    });

    testWidgets('a muscle picked out before it is read is what it opens on', (
      tester,
    ) async {
      const picked = {'latissimus_dorsi'};
      await tester.pumpWidget(app(const FigureView()));
      await frames(tester, 5);
      await tester.pumpWidget(app(const FigureView(focus: picked)));
      await frames(tester, 120);
      final turned = chip.views.last;
      await close(tester);

      final read = Completer<void>();
      final late = FakeChip();
      FigureMoves.startOver(() async {
        await read.future;
        return late.engine;
      });
      await tester.pumpWidget(app(const FigureView()));
      await tester.pumpWidget(app(const FigureView(focus: picked)));
      await frames(tester, 5);
      expect(late.views, isEmpty);
      read.complete();
      await frames(tester, 3);
      for (final (i, n) in late.views.first.indexed) {
        expect(n, closeTo(turned[i], 0.02), reason: '$i');
      }
      await close(tester);
    });

    testWidgets('a move is seen from where it opens, whatever it works', (
      tester,
    ) async {
      Future<List<double>> look(Widget figure) async {
        await tester.pumpWidget(calm(figure));
        await frames(tester, 5);
        final seen = chip.views.last;
        await tester.pumpWidget(calm(const SizedBox()));
        return seen;
      }

      const front = FigureSide.front;
      const back = FigureSide.back;
      final live = await look(const FigureView(move: 'deadlift'));
      expect(await look(const FigureView(move: 'deadlift', side: back)), live);
      final still = await look(const FigureStill(move: 'deadlift'));
      expect(
        await look(const FigureStill(move: 'deadlift', side: back)),
        still,
      );
      // Only standing, it is turned.
      final stood = await look(const FigureStill(side: front));
      final behind = await look(const FigureStill(side: back));
      expect(stood[0], closeTo(-behind[0], 0.02));
      await close(tester);
    });

    testWidgets('another exercise draws on what the last one did', (
      tester,
    ) async {
      await tester.pumpWidget(app(const FigureView(move: 'squat')));
      await frames(tester, 5);
      await tester.pumpWidget(app(const FigureView(move: 'deadlift')));
      await frames(tester, 5);
      expect(chip.passes, 1);
      expect(chip.held, hasLength(4));
      await close(tester);
    });

    testWidgets('a new size keeps the picture shown until its own is there', (
      tester,
    ) async {
      await tester.pumpWidget(app(const FigureView(move: 'squat')));
      await frames(tester, 5);
      final before = chip.drawn.last;
      var there = false;
      chip.onDraw = () => there = !before.debugDisposed;
      await tester.pumpWidget(
        app(const FigureView(move: 'squat'), size: const Size(200, 260)),
      );
      await tester.pump(_step);
      expect(there, isTrue);
      expect(before.debugDisposed, isTrue);
      expect(chip.held, hasLength(4));
      chip.onDraw = null;
      await close(tester);
      expect(chip.held, isEmpty);
    });

    testWidgets('under another page it keeps one picture and hands on the '
        'rest', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          theme: AppTheme.theme,
          home: const FigureView(move: 'squat'),
        ),
      );
      await frames(tester, 5);
      for (var open = 1; open <= 6; open++) {
        unawaited(
          key.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => const FigureView(move: 'deadlift'),
            ),
          ),
        );
        await frames(tester, 60);
        // The page on top's, what waits for the next, and one a page under.
        expect(chip.held.length, lessThanOrEqualTo(4 + 3 + open));
      }
      // Two on the screen while one page slides over the other.
      expect(chip.passes, 2);
      final before = chip.drawn.length;
      key.currentState!.popUntil((route) => route.isFirst);
      await frames(tester, 60);
      expect(chip.drawn.length, greaterThan(before));
      expect(tester.takeException(), isNull);
      await close(tester);
      expect(chip.held, isEmpty);
    });

    testWidgets('closed while it is still being read', (tester) async {
      final read = Completer<FigureEngine>();
      FigureMoves.startOver(() => read.future);
      await tester.pumpWidget(app(const FigureView(move: 'squat')));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
      read.complete(chip.engine);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(chip.made, isEmpty);
    });
  });

  group('one that stands', () {
    testWidgets('draws once and then leaves the app alone', (tester) async {
      await tester.pumpWidget(calm(const FigureView()));
      await frames(tester, 5);
      expect(chip.drawn, hasLength(1));
      expect(atRest(), isTrue);
      await close(tester);
    });

    testWidgets('draws again in a new size', (tester) async {
      final size = ValueNotifier(const Size(300, 300));
      addTearDown(size.dispose);
      await tester.pumpWidget(
        calm(
          Center(
            child: ValueListenableBuilder(
              valueListenable: size,
              builder: (_, size, figure) =>
                  SizedBox.fromSize(size: size, child: figure),
              child: const FigureView(),
            ),
          ),
        ),
      );
      await frames(tester, 5);
      expect(chip.drawn, hasLength(1));
      size.value = const Size(200, 200);
      await frames(tester, 5);
      expect(chip.drawn, hasLength(2));
      expect(atRest(), isTrue);
      await close(tester);
    });

    testWidgets('draws again when touched or coloured', (tester) async {
      await tester.pumpWidget(calm(const FigureView()));
      await frames(tester, 5);

      Future<void> draws(String why, Future<void> Function() act) async {
        final before = chip.drawn.length;
        await act();
        await frames(tester, 5);
        expect(chip.drawn.length, greaterThan(before), reason: why);
        // Flung, it turns on for a while.
        await frames(tester, 400);
        expect(atRest(), isTrue, reason: why);
      }

      await draws(
        'turned',
        () => tester.fling(find.byType(FigureView), const Offset(80, 0), 600),
      );
      await draws('come nearer', () async {
        await tester.tap(find.byType(FigureView));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(find.byType(FigureView));
      });
      await draws(
        'coloured',
        () => tester.pumpWidget(calm(const FigureView(shares: {'soleus': 1}))),
      );
      await draws(
        'given a move',
        () => tester.pumpWidget(
          calm(
            const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: FigureView(move: 'squat'),
            ),
          ),
        ),
      );
      await close(tester);
    });
  });

  group('one that cannot be drawn', () {
    for (final at in ['body', 'kit', 'pass', 'frame', 'draw']) {
      testWidgets('for want of its $at, first or later, says so and stops', (
        tester,
      ) async {
        for (final late in [false, true]) {
          FigureMoves.startOver(() async => chip.engine);
          var failed = 0;
          void wrong() => chip
            ..at = at
            ..wrong = Exception('out of memory')
            ..times = 1000;
          chip.times = 0;
          if (!late) wrong();
          Widget view(Map<String, double> shares, Size size) => app(
            FigureView(move: 'squat', shares: shares, onFailed: () => failed++),
            size: size,
          );
          await tester.pumpWidget(view(const {}, const Size(300, 300)));
          await frames(tester, 5);
          expect(failed, late ? 0 : 1);
          if (late) wrong();
          // Other colours, and another size, ask for all of it but its kit.
          await tester.pumpWidget(
            view(const {'soleus': 1}, const Size(200, 260)),
          );
          await frames(tester, 5);
          expect(tester.takeException(), isNull);
          expect(failed, late && at == 'kit' ? 0 : 1);
          if (failed == 1) expect(atRest(), isTrue);
          await tester.pumpWidget(view(const {}, const Size(300, 300)));
          await frames(tester, 5);
          expect(failed, lessThanOrEqualTo(1));
          await close(tester);
          expect(chip.held, isEmpty);
        }
      });
    }

    testWidgets('is read for once, by all that show it', (tester) async {
      FigureMoves.startOver(() async {
        reads++;
        throw ArgumentError('no chip');
      });
      var failed = 0;
      for (var i = 0; i < 3; i++) {
        await tester.pumpWidget(
          app(
            Column(
              key: ValueKey(i),
              children: [
                Expanded(child: FigureView(onFailed: () => failed++)),
                for (final move in ['squat', 'deadlift'])
                  Expanded(child: FigureStill(move: move)),
              ],
            ),
          ),
        );
        await frames(tester, 3);
      }
      expect(reads, 1);
      expect(failed, 3);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('says so and stops, an error or an exception', (tester) async {
      for (final wrong in [StateError('lost'), Exception('lost')]) {
        chip
          ..wrong = wrong
          ..times = 1000;
        var failed = 0;
        await tester.pumpWidget(
          app(
            FigureView(
              key: ObjectKey(wrong),
              move: 'squat',
              onFailed: () => failed++,
            ),
          ),
        );
        await frames(tester, 10);
        expect(tester.takeException(), isNull);
        expect(failed, 1);
        expect(chip.times, 999);
        expect(atRest(), isTrue);
      }
      await close(tester);
      expect(chip.held, isEmpty);
    });
  });

  group('rows of a list', () {
    const moves = ['squat', 'bench_press', 'deadlift'];
    Widget rows() => Column(
      children: [
        for (final move in moves) Expanded(child: FigureRow(move: move)),
      ],
    );

    testWidgets('all move at once, and are let go with the list', (
      tester,
    ) async {
      await tester.pumpWidget(app(rows()));
      await frames(tester, 10);
      expect(find.byType(RawImage), findsNWidgets(moves.length));
      final before = chip.drawn.length;
      await frames(tester, 60);
      // About thirty a second each, not one at every beat of the screen.
      final each = (chip.drawn.length - before) / moves.length;
      expect(each, inInclusiveRange(15, 32));
      expect(tester.takeException(), isNull);
      await close(tester);
      expect(chip.held, isEmpty);
      expect(atRest(), isTrue);
    });

    testWidgets('stand still on a phone set to show less, or covered', (
      tester,
    ) async {
      await tester.pumpWidget(calm(rows()));
      await frames(tester, 10);
      expect(chip.drawn, hasLength(moves.length));
      expect(atRest(), isTrue);
      Widget under({required bool seen}) =>
          app(TickerMode(key: const Key('page'), enabled: seen, child: rows()));
      await tester.pumpWidget(under(seen: true));
      await frames(tester, 10);
      await tester.pumpWidget(under(seen: false));
      final before = chip.drawn.length;
      await frames(tester, 30);
      expect(chip.drawn, hasLength(before));
      expect(find.byType(RawImage), findsNWidgets(moves.length));
      await tester.pumpWidget(under(seen: true));
      await frames(tester, 30);
      expect(chip.drawn.length, greaterThan(before));
      await close(tester);
      expect(chip.held, isEmpty);
    });

    for (final iPhone in [false, true]) {
      testWidgets('come back to on a phone set to show less, leave the app '
          'alone: ${iPhone ? 'an iPhone' : 'Android'}', (tester) async {
        // Most of them out of sight, beyond the screen's edge.
        Widget under({required bool seen}) => calm(
          TickerMode(
            enabled: seen,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: 9000,
              child: Padding(
                padding: const EdgeInsets.only(top: 8000),
                child: rows(),
              ),
            ),
          ),
          iPhone: iPhone,
        );
        await tester.pumpWidget(under(seen: true));
        await frames(tester, 10);
        expect(chip.drawn, hasLength(moves.length));
        await tester.pumpWidget(under(seen: false));
        await frames(tester, 2);
        await tester.pumpWidget(under(seen: true));
        await frames(tester, 20);
        for (var i = 0; i < 20; i++) {
          expect(atRest(), isTrue);
          await frames(tester, 1);
        }
        await close(tester);
      });
    }

    testWidgets('one that fails leaves the others moving', (tester) async {
      chip
        ..wrong = StateError('lost')
        ..times = 1;
      await tester.pumpWidget(app(rows()));
      await frames(tester, 30);
      expect(tester.takeException(), isNull);
      expect(find.byType(RawImage), findsNWidgets(moves.length - 1));
      await close(tester);
      expect(chip.held, isEmpty);
    });
  });

  group('a still', () {
    testWidgets('that fails leaves the next ones to be drawn', (tester) async {
      chip
        ..wrong = StateError('lost')
        ..times = 1;
      await tester.pumpWidget(
        app(
          const Column(
            children: [
              Expanded(child: FigureStill(move: 'lunge')),
              Expanded(child: FigureStill(move: 'hip_thrust')),
            ],
          ),
        ),
      );
      await frames(tester, 6);
      expect(tester.takeException(), isNull);
      final [first, second] = tester
          .widgetList<FigureStill>(find.byType(FigureStill))
          .toList();
      Finder picture(FigureStill of) => find.descendant(
        of: find.byWidget(of),
        matching: find.byType(RawImage),
      );
      expect(picture(first), findsNothing);
      expect(picture(second), findsOneWidget);
      await close(tester);
    });

    testWidgets('never shows another exercise while its own is drawn', (
      tester,
    ) async {
      await tester.pumpWidget(app(const FigureStill(move: 'pull_up')));
      await frames(tester, 4);
      expect(shown(tester), isNotNull);
      await tester.pumpWidget(app(const FigureStill(move: 'chin_up')));
      expect(find.byType(RawImage), findsNothing);
      await frames(tester, 4);
      expect(shown(tester), isNotNull);
      // In other colours it is the same exercise: no blink.
      await tester.pumpWidget(
        app(const FigureStill(move: 'chin_up', shares: {'soleus': 1})),
      );
      expect(shown(tester), isNotNull);
      await frames(tester, 4);
      await close(tester);
      expect(chip.held, isEmpty);
    });

    testWidgets('lets go of what is only kept when memory is short', (
      tester,
    ) async {
      await tester.pumpWidget(app(const FigureStill(move: 'push_up')));
      await frames(tester, 4);
      await tester.pumpWidget(app(const FigureStill(move: 'plank')));
      await frames(tester, 4);
      expect(chip.held, hasLength(2));
      tester.binding.handleMemoryPressure();
      expect(chip.held, isEmpty);
      // The one on the screen has its own hold on its picture.
      expect(shown(tester)!.debugDisposed, isFalse);
      await close(tester);
    });
  });

  test('inks with other kit are not the same', () {
    FigureInk ink(Color kit) => FigureInk(
      paper: Colors.white,
      most: Colors.orange,
      line: Colors.black,
      kit: [kit, kit, kit, kit],
    );
    expect(ink(Colors.grey), ink(Colors.grey));
    expect(ink(Colors.grey).hashCode, ink(Colors.grey).hashCode);
    expect(ink(Colors.grey), isNot(ink(Colors.black)));
  });
}
