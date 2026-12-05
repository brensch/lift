import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/widgets/common/pull_to_close.dart';

/// A sheet built as the multiplayer one is: a handle and title that stay
/// put, then content taller than the screen (a short iPhone, large text).
Widget _sheet() => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    const ColoredBox(
      key: Key('handle'),
      color: Color(0xFF888888),
      child: SizedBox(height: 40, width: 200),
    ),
    Flexible(
      child: PullToClose(
        child: Column(
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 50, child: Text('row $i')),
          ],
        ),
      ),
    ),
  ],
);

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 667);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) =>
                  ColoredBox(color: const Color(0xFFFFFFFF), child: _sheet()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.text('row 0'), findsOneWidget);
}

/// An iPhone's lists bounce at the top, Android's don't: on iOS a pull
/// down there only stretched the list and sprang back, never the sheet.
const _both = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void main() {
  testWidgets('a tall sheet still drags closed by its handle', (tester) async {
    await _open(tester);
    await tester.drag(find.byKey(const Key('handle')), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsNothing);
  }, variant: _both);

  testWidgets('pulled down past its top, it closes', (tester) async {
    await _open(tester);
    await tester.drag(find.text('row 2'), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsNothing);
  }, variant: _both);

  testWidgets('scrolled down, a pull scrolls back rather than closing', (
    tester,
  ) async {
    await _open(tester);
    await tester.drag(find.text('row 5'), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.drag(find.text('row 12'), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.text('row 12'), findsOneWidget, reason: 'still open');
  }, variant: _both);
}
