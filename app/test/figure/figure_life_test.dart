/// A figure from when it is opened until it is closed: what it draws on, when
/// it draws, and what it does when it can't.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_moves.dart';
import 'package:schlift/figure/figure_renderer.dart';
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
      await tester.pumpWidget(app(const FigureView()));
      await frames(tester, 5);
      expect(chip.drawn, hasLength(1));
      expect(atRest(), isTrue);
      await close(tester);
    });

    testWidgets('draws again in a new size', (tester) async {
      final size = ValueNotifier(const Size(300, 300));
      addTearDown(size.dispose);
      await tester.pumpWidget(
        app(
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
      await tester.pumpWidget(app(const FigureView()));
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
        () => tester.pumpWidget(app(const FigureView(shares: {'soleus': 1}))),
      );
      await draws(
        'given a move',
        () => tester.pumpWidget(
          app(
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
