import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/figure/figure_hold.dart';

void main() {
  late ScrollController page;
  late List<int> moved;
  late int down;

  Future<void> open(WidgetTester tester) async {
    page = ScrollController();
    addTearDown(page.dispose);
    moved = [];
    down = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          controller: page,
          children: [
            RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                FigureHold: GestureRecognizerFactoryWithHandlers<FigureHold>(
                  FigureHold.new,
                  (hold) => hold
                    ..onDown = ((_) => down++)
                    ..onMove = ((e) => moved.add(e.pointer))
                    ..onUp = ((_) => down--),
                ),
              },
              child: const SizedBox(height: 460),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
  }

  testWidgets('a pinch up and down is the figure\'s, not a scroll', (
    tester,
  ) async {
    await open(tester);
    final a = await tester.startGesture(const Offset(300, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 260), pointer: 2);
    for (var i = 0; i < 8; i++) {
      await a.moveBy(const Offset(0, -10));
      await b.moveBy(const Offset(0, 10));
      await tester.pump();
    }
    expect(moved.toSet(), {1, 2});
    expect(page.offset, 0);
    await a.up();
    await b.up();
    expect(down, 0);
  });

  testWidgets('a second finger joins one already turning it', (tester) async {
    await open(tester);
    final a = await tester.startGesture(const Offset(200, 200), pointer: 1);
    await a.moveBy(const Offset(30, 0));
    final b = await tester.startGesture(const Offset(400, 260), pointer: 2);
    await b.moveBy(const Offset(0, 40));
    expect(moved, [1, 2]);
    await a.up();
    await b.up();
    expect(down, 0);
    expect(page.offset, 0);
  });

  testWidgets('one finger up the page scrolls it', (tester) async {
    await open(tester);
    await tester.drag(
      find.byType(RawGestureDetector).last,
      const Offset(0, -120),
    );
    await tester.pump();
    expect(page.offset, greaterThan(50));
    expect(moved, isEmpty);
    expect(down, 0);
  });

  testWidgets('one finger across turns it', (tester) async {
    await open(tester);
    final a = await tester.startGesture(const Offset(200, 200));
    await a.moveBy(const Offset(12, 2));
    await a.moveBy(const Offset(10, 30));
    expect(moved, hasLength(2));
    await a.up();
    expect(down, 0);
    expect(page.offset, 0);
  });
}
