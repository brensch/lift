// The wordmark drifts too slowly for a step of it to be seen, and wakes the
// app no more than that takes.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/wordmark.dart';

void main() {
  /// Where each letter is.
  List<Offset> letters(WidgetTester tester) => [
    for (final e
        in find
            .descendant(
              of: find.byType(Wordmark),
              matching: find.byType(Transform),
            )
            .evaluate())
      MatrixUtils.getAsTranslation(
            Matrix4.copy((e.widget as Transform).transform)
              ..setEntry(0, 0, 1)
              ..setEntry(0, 1, 0)
              ..setEntry(1, 0, 0)
              ..setEntry(1, 1, 1),
          ) ??
          Offset.zero,
  ];

  for (final size in [null, 44.0]) {
    testWidgets('steps of well under a pixel, at ${size ?? 'its own size'}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: Center(child: Wordmark(size: size)),
        ),
      );
      await tester.pumpAndSettle();
      expect(letters(tester), hasLength(7));
      // The densest phones' three and a half pixels to one of ours.
      const pixels = 3.5;
      var at = letters(tester);
      var moved = 0;
      for (var ms = 0; ms < 30000; ms += 10) {
        // Often enough that no two steps are taken for one.
        await tester.pump(const Duration(milliseconds: 10));
        final now = letters(tester);
        for (final (i, l) in now.indexed) {
          // Faster while they first drift apart.
          final most = ms < 2500 ? 1.0 : 0.7;
          expect((l - at[i]).distance * pixels, lessThan(most));
        }
        if (now.first != at.first) moved++;
        at = now;
      }
      expect(moved, greaterThan(250), reason: 'it never stands still');
    });
  }

  testWidgets('drawn ten times a second', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const Center(child: Wordmark()),
      ),
    );
    await tester.pumpAndSettle();
    var drawn = 0;
    var at = letters(tester);
    for (var i = 0; i < 1000; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      final now = letters(tester);
      if (now.first != at.first) drawn++;
      at = now;
    }
    expect(drawn, inInclusiveRange(9, 11));
  });
}
