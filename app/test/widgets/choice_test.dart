import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/choice.dart';

/// A choice's menu opens under the row tapped and always lands whole on
/// screen; two or three short options are a toggle on the row instead.
void main() {
  const screen = Size(400, 800);
  final menu = find.byKey(const Key('choice-menu'));

  List<ChoiceOption<int>> options(int n) => [
    for (var i = 0; i < n; i++) (i, 'Option number $i', ''),
  ];

  /// A 48-high row at [top], its value [valueStart] in, choosing among
  /// [n]; what was picked lands in [picked].
  Future<void> pump(
    WidgetTester tester, {
    required double top,
    int n = 5,
    int selected = 0,
    double valueStart = 120,
    double safeTop = 0,
    List<int?>? picked,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(top: safeTop);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                top: top,
                left: 0,
                right: 0,
                height: 48,
                child: Choice<int>(
                  title: 'Pick',
                  selected: selected,
                  options: options(n),
                  valueStart: valueStart,
                  onPicked: (v) => picked?.add(v),
                  row: (_, open) => InkWell(
                    onTap: open,
                    child: const SizedBox.expand(child: Text('row')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('row'));
    await tester.pumpAndSettle();
  }

  void onScreen(WidgetTester tester, {double safeTop = 0}) {
    final r = tester.getRect(menu);
    expect(r.top, greaterThanOrEqualTo(safeTop + ChoiceMenuLayout.edge));
    expect(r.bottom, lessThanOrEqualTo(screen.height - ChoiceMenuLayout.edge));
    expect(r.left, greaterThanOrEqualTo(ChoiceMenuLayout.edge));
    expect(r.right, lessThanOrEqualTo(screen.width - ChoiceMenuLayout.edge));
  }

  testWidgets('it opens under the row when it fits', (tester) async {
    await pump(tester, top: 100);
    final r = tester.getRect(menu);
    expect(r.top, 148);
    expect(r.left, 120);
    onScreen(tester);
  });

  testWidgets('near the bottom it opens over the row', (tester) async {
    await pump(tester, top: 700);
    expect(tester.getRect(menu).bottom, 700);
    onScreen(tester);
  });

  testWidgets('it stays under the status bar when it flips', (tester) async {
    await pump(tester, top: 700, n: 12, safeTop: 50);
    expect(tester.getRect(menu).bottom, 700);
    onScreen(tester, safeTop: 50);
  });

  testWidgets('too tall for either side: held to the larger, scrolling, '
      'the chosen one in view', (tester) async {
    await pump(tester, top: 300, n: 40, selected: 30);
    final r = tester.getRect(menu);
    // Under the row: 444 there, 292 over it.
    expect(r.top, 348);
    expect(r.height, 800 - ChoiceMenuLayout.edge - 348);
    onScreen(tester);
    expect(
      find.descendant(of: menu, matching: find.byType(Scrollable)),
      findsOneWidget,
    );
    final chosen = tester.getRect(find.text('Option number 30'));
    expect(chosen.top, greaterThanOrEqualTo(r.top));
    expect(chosen.bottom, lessThanOrEqualTo(r.bottom));
  });

  testWidgets('it never runs past the screen\'s sides', (tester) async {
    await pump(tester, top: 100, valueStart: 380);
    onScreen(tester);
    await tester.tapAt(const Offset(4, 790));
    await tester.pumpAndSettle();
    await pump(tester, top: 100, valueStart: -60);
    onScreen(tester);
  });

  testWidgets('a row picks and closes; outside closes with nothing', (
    tester,
  ) async {
    final picked = <int?>[];
    await pump(tester, top: 100, picked: picked);
    await tester.tap(find.text('Option number 3'));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(picked, [3]);
    await tester.tap(find.text('row'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 790));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(picked, [3]);
  });

  testWidgets('two short options are a toggle on the row', (tester) async {
    var unit = 'lb';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, redraw) => ChoiceLine<String>(
              label: 'Unit',
              selected: unit,
              options: const [('lb', 'lb', ''), ('kg', 'kg', '')],
              onPicked: (v) => redraw(() => unit = v),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ChoiceToggle<String>), findsOneWidget);
    await tester.tap(find.text('kg'));
    await tester.pumpAndSettle();
    expect(unit, 'kg');
    expect(menu, findsNothing);
  });

  test('which choices are toggles', () {
    expect(choiceIsToggle(const [(1, 'On', ''), (0, 'Off', '')]), isTrue);
    expect(choiceIsToggle(options(4)), isFalse);
    expect(choiceIsToggle(const [(1, 'Pounds', 'Heaviest 100')]), isFalse);
    expect(choiceIsToggle(const [(1, 'lb', 'x'), (2, 'kg', 'y')]), isFalse);
  });
}
