import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/widgets/common/even_row.dart';

/// An EvenRow lays out as IntrinsicHeight(Row(stretch)) does: widths as a
/// Row gives them, every child as tall as the tallest.
void main() {
  const a = Key('a'), b = Key('b'), c = Key('c');

  Widget row(Widget Function(List<Widget>) wrap) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 300,
        child: wrap(const [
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
        ]),
      ),
    ),
  );

  Future<Map<Key, Rect>> rects(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(widget);
    return {
      for (final k in [a, b, c]) k: tester.getRect(find.byKey(k)),
    };
  }

  testWidgets('places and sizes children as IntrinsicHeight and Row do', (
    tester,
  ) async {
    final even = await rects(tester, row((kids) => EvenRow(children: kids)));
    final intrinsic = await rects(
      tester,
      row(
        (kids) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: kids,
          ),
        ),
      ),
    );
    expect(even, intrinsic);
    expect(even[a], const Rect.fromLTWH(0, 0, 40, 70));
    expect(even[b], const Rect.fromLTWH(40, 0, 260 * 2 / 3, 70));
    expect(even[c]!.height, 70);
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
