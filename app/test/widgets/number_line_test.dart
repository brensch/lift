import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/number_line.dart';

/// A number set on its line: a slider and a box kept in step, and the
/// number passed on once it settles, held to its range.
void main() {
  final box = find.byKey(const Key('number-line-box'));

  Future<List<num>> pump(
    WidgetTester tester, {
    num value = 10,
    num min = 0,
    num max = 20,
    num step = 1,
    (num, num)? scale,
  }) async {
    final kept = <num>[];
    var now = value;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, redraw) => NumberLine(
              label: 'Sets',
              value: now,
              min: min,
              max: max,
              step: step,
              scale: scale,
              onChanged: (v) => redraw(() {
                kept.add(v);
                now = v;
              }),
            ),
          ),
        ),
      ),
    );
    return kept;
  }

  String shown(WidgetTester tester) =>
      tester.widget<TextField>(box).controller!.text;

  testWidgets('on a wider scale it still stops at its range', (tester) async {
    final kept = await pump(tester, min: 10, max: 20, scale: (0, 40));
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect((slider.min, slider.max), (0, 40));
    await tester.drag(find.byType(Slider), const Offset(900, 0));
    await tester.pumpAndSettle();
    expect(kept, [20]);
  });

  testWidgets('a drag is kept once, when it lets go', (tester) async {
    final kept = await pump(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Slider)),
    );
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
    }
    expect(kept, isEmpty, reason: 'nothing kept mid-drag');
    expect(int.parse(shown(tester)), greaterThan(10), reason: 'box follows');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(kept, hasLength(1));
    expect(kept.single, greaterThan(10));
    expect(kept.single, isA<int>());
    expect(shown(tester), '${kept.single}');
  });

  testWidgets('typed past its range, it is held to it', (tester) async {
    final kept = await pump(tester, min: 1);
    await tester.enterText(box, '999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(kept, [20]);
    expect(shown(tester), '20');
    expect(tester.widget<Slider>(find.byType(Slider)).value, 20);

    await tester.enterText(box, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(kept, [20, 1]);
  });

  testWidgets('only digits go in the box', (tester) async {
    final kept = await pump(tester);
    await tester.enterText(box, '1a2-.');
    await tester.pump();
    expect(shown(tester), '12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(kept, [12]);
  });

  testWidgets('a step under one takes a decimal point', (tester) async {
    final kept = await pump(tester, value: 20, max: 500, step: 2.5);
    await tester.enterText(box, '62.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(kept, [62.5]);
  });

  testWidgets('an empty box goes back to the number', (tester) async {
    final kept = await pump(tester);
    await tester.enterText(box, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(kept, isEmpty);
    expect(shown(tester), '10');
  });

  testWidgets('a range too wide to slide through is the box alone', (
    tester,
  ) async {
    await pump(tester, max: 1100, step: 5);
    expect(find.byType(Slider), findsNothing);
    expect(box, findsOneWidget);
  });
}
