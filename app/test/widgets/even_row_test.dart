import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/widgets/common/even_row.dart';

/// An EvenRow lays out as IntrinsicHeight(Row(stretch)) does: widths as a
/// Row gives them, every child as tall as the tallest.
void main() {
  const a = Key('a'), b = Key('b'), c = Key('c');
  const keys = [a, b, c];

  Widget even(List<Widget> kids) => EvenRow(children: kids);
  Widget intrinsic(List<Widget> kids) => IntrinsicHeight(
    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
  );

  Widget frame(
    Widget child, {
    double width = 300,
    TextDirection direction = TextDirection.ltr,
  }) => Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, child: child),
    ),
  );

  Future<Map<Key, Rect>> rects(
    WidgetTester tester,
    Widget widget, [
    List<Key> of = keys,
  ]) async {
    await tester.pumpWidget(widget);
    return {
      for (final k in of)
        if (find.byKey(k).evaluate().isNotEmpty)
          k: tester.getRect(find.byKey(k)),
    };
  }

  /// Lays [kids] out both ways and expects the same rects.
  Future<Map<Key, Rect>> same(
    WidgetTester tester,
    List<Widget> kids, {
    double width = 300,
    TextDirection direction = TextDirection.ltr,
  }) async {
    final mine = await rects(
      tester,
      frame(even(kids), width: width, direction: direction),
    );
    final theirs = await rects(
      tester,
      frame(intrinsic(kids), width: width, direction: direction),
    );
    expect(mine.keys, theirs.keys);
    for (final k in mine.keys) {
      expect(mine[k], rectMoreOrLessEquals(theirs[k]!));
    }
    return mine;
  }

  const fixedAndFlex = [
    SizedBox(key: a, width: 40, child: SizedBox(height: 10)),
    Expanded(
      flex: 2,
      child: Column(
        key: b,
        mainAxisSize: MainAxisSize.min,
        children: [SizedBox(height: 70)],
      ),
    ),
    Expanded(child: SizedBox(key: c)),
  ];

  testWidgets('places and sizes children as IntrinsicHeight and Row do', (
    tester,
  ) async {
    final r = await same(tester, fixedAndFlex);
    expect(r[a], const Rect.fromLTWH(0, 0, 40, 70));
    expect(r[b], const Rect.fromLTWH(40, 0, 260 * 2 / 3, 70));
    expect(r[c]!.height, 70);
  });

  testWidgets('runs right to left under RTL, as a Row does', (tester) async {
    final r = await same(tester, fixedAndFlex, direction: TextDirection.rtl);
    expect(r[a], const Rect.fromLTWH(260, 0, 40, 70));
    expect(r[c]!.left, moreOrLessEquals(0));
  });

  testWidgets('text that wraps in an Expanded makes the row taller', (
    tester,
  ) async {
    final r = await same(tester, [
      const Expanded(
        child: Text(
          'a long line that has to wrap onto more than one line here',
          key: a,
        ),
      ),
      const Expanded(child: SizedBox(key: b, height: 5)),
    ], width: 120);
    expect(r[a]!.height, greaterThan(30));
    expect(r[b]!.height, r[a]!.height);
  });

  testWidgets('a child that fills its height is as tall as its content', (
    tester,
  ) async {
    // frame() lets the row be as tall as the screen: a Column that fills
    // its height still counts at its content's, as IntrinsicHeight has it.
    final r = await same(tester, [
      const Expanded(
        child: Column(key: a, children: [SizedBox(height: 20)]),
      ),
      const Expanded(
        child: Center(key: b, child: SizedBox(height: 10)),
      ),
    ]);
    expect(r[a]!.height, 20);
    expect(r[b]!.height, 20);
  });

  testWidgets('grows when a child grows, as IntrinsicHeight does', (
    tester,
  ) async {
    for (final row in [even, intrinsic]) {
      final rows = ValueNotifier(1);
      await tester.pumpWidget(
        frame(
          row([
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: rows,
                builder: (_, n, _) => Column(
                  key: a,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < n; i++) const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            const Expanded(child: SizedBox(key: b)),
          ]),
        ),
      );
      expect(tester.getSize(find.byKey(b)).height, 20);
      rows.value = 3;
      await tester.pump();
      expect(tester.getSize(find.byKey(a)).height, 60);
      expect(tester.getSize(find.byKey(b)).height, 60, reason: '$row');
      rows.dispose();
    }
  });

  testWidgets('a loose Flexible takes only what it needs', (tester) async {
    final r = await same(tester, [
      const Flexible(child: SizedBox(key: a, width: 50, height: 20)),
      const Expanded(child: SizedBox(key: b, height: 10)),
    ]);
    // The Flexible's share is 150, of which it takes its 50.
    expect(r[a], const Rect.fromLTWH(0, 0, 50, 20));
    expect(r[b], const Rect.fromLTWH(50, 0, 150, 20));
  });

  testWidgets('dry layout is the real layout', (tester) async {
    for (final constraints in [
      const BoxConstraints(maxWidth: 300),
      const BoxConstraints.tightFor(width: 200),
      const BoxConstraints(maxWidth: 300, minHeight: 90, maxHeight: 120),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: constraints,
              child: even(fixedAndFlex),
            ),
          ),
        ),
      );
      final box = tester.renderObject<RenderEvenRow>(find.byType(EvenRow));
      expect(box.getDryLayout(constraints), box.size);
    }
  });

  testWidgets('intrinsic sizes are what IntrinsicHeight(Row) says', (
    tester,
  ) async {
    final kids = [
      const SizedBox(width: 40, height: 10),
      const Expanded(
        flex: 2,
        child: Text('some words that wrap at a narrow width'),
      ),
      const Expanded(child: Text('fewer words')),
    ];
    await tester.pumpWidget(
      frame(Column(children: [even(kids), intrinsic(kids)])),
    );
    final mine = tester.renderObject<RenderBox>(find.byType(EvenRow));
    final theirs = tester.renderObject<RenderBox>(find.byType(IntrinsicHeight));
    for (final w in [80.0, 160.0, 300.0, double.infinity]) {
      expect(mine.getMinIntrinsicHeight(w), theirs.getMinIntrinsicHeight(w));
      expect(mine.getMaxIntrinsicHeight(w), theirs.getMaxIntrinsicHeight(w));
    }
    for (final h in [20.0, double.infinity]) {
      expect(mine.getMinIntrinsicWidth(h), theirs.getMinIntrinsicWidth(h));
      expect(mine.getMaxIntrinsicWidth(h), theirs.getMaxIntrinsicWidth(h));
    }
  });

  testWidgets('its baseline is its highest child\'s, dry and laid out', (
    tester,
  ) async {
    const kids = [
      Padding(
        padding: EdgeInsets.only(top: 12),
        child: Text('low', style: TextStyle(fontSize: 10)),
      ),
      Text('high', style: TextStyle(fontSize: 20)),
      SizedBox(width: 10, height: 50),
    ];
    // Set on a line 100 down: its top is 100 less its baseline.
    Future<double> top(Widget row) async {
      await tester.pumpWidget(
        frame(
          Baseline(
            baseline: 100,
            baselineType: TextBaseline.alphabetic,
            child: row,
          ),
        ),
      );
      return tester.getTopLeft(find.byWidget(row)).dy;
    }

    final row = even(kids);
    final mine = await top(row);
    expect(mine, await top(intrinsic(kids)));
    expect(mine, lessThan(100));
    await top(row);
    final box = tester.renderObject<RenderEvenRow>(find.byType(EvenRow));
    expect(
      box.getDryBaseline(
        const BoxConstraints(maxWidth: 300, maxHeight: 600),
        TextBaseline.alphabetic,
      ),
      100 - mine,
    );
  });

  testWidgets('a FittedBox that shrinks counts at its shrunk height', (
    tester,
  ) async {
    // The figure is 200 by 40, shrunk to 50 by 10 in a 50 wide cell.
    final kids = [
      const Expanded(
        child: FittedBox(
          key: a,
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 200, height: 40),
        ),
      ),
      const Expanded(child: SizedBox(key: b, height: 5)),
    ];
    final mine = await rects(tester, frame(even(kids), width: 100));
    final theirs = await rects(tester, frame(intrinsic(kids), width: 100));
    // IntrinsicHeight asks the FittedBox, which answers with its child's
    // unshrunk 40 and leaves a 30 gap under the figure; here the row is
    // as tall as what's drawn.
    expect(theirs[b]!.height, 40);
    expect(mine[a], const Rect.fromLTWH(0, 0, 50, 10));
    expect(mine[b], const Rect.fromLTWH(50, 0, 50, 10));
  });

  testWidgets('says so when children that do not flex overflow it', (
    tester,
  ) async {
    await tester.pumpWidget(
      frame(
        even(const [
          SizedBox(width: 80, height: 10),
          SizedBox(width: 80, height: 10),
        ]),
        width: 100,
      ),
    );
    expect(tester.takeException(), isA<FlutterError>());
  });

  testWidgets('says so when given less height than its tallest child', (
    tester,
  ) async {
    await tester.pumpWidget(
      frame(
        SizedBox(
          height: 50,
          child: even(const [
            SizedBox(width: 40, height: 80),
            Expanded(child: SizedBox()),
          ]),
        ),
      ),
    );
    expect(tester.takeException(), isA<FlutterError>());
  });

  testWidgets('a rule down the row is as tall as the row', (tester) async {
    // A ColoredBox in a SizedBox, as the docs say: not a VerticalDivider.
    final r = await same(tester, const [
      SizedBox(
        key: a,
        width: 1,
        child: ColoredBox(color: Color(0xFF000000)),
      ),
      Expanded(child: SizedBox(key: b, height: 80)),
    ]);
    expect(r[a]!.height, 80);
  });

  testWidgets('an unbounded width with an Expanded child is explained', (
    tester,
  ) async {
    final errors = <FlutterErrorDetails>[];
    final report = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = report);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: UnconstrainedBox(
          child: EvenRow(children: [Expanded(child: SizedBox(height: 10))]),
        ),
      ),
    );
    expect(
      errors.map((e) => e.exceptionAsString()),
      contains(contains('unbounded width')),
    );
  });

  testWidgets('a tap reaches the child under it', (tester) async {
    var tapped = '';
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: EvenRow(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tapped = 'left',
                child: const SizedBox(height: 50),
              ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tapped = 'right',
                child: const SizedBox(height: 20),
              ),
            ),
          ],
        ),
      ),
    );
    final right = tester.getRect(find.byType(GestureDetector).last);
    // Below the right child's own 20: it was stretched to 50.
    await tester.tapAt(Offset(right.center.dx, right.top + 40));
    expect(tapped, 'right');
  });
}
