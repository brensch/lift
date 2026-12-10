/// Every level's showers play out and clear away, whichever pattern comes
/// up: many taps a level, so each of its patterns is likely run.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/emoji_shower.dart';

void main() {
  testWidgets('every level showers and clears', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    for (var level = 0; level < 5; level++) {
      for (var i = 0; i < 12; i++) {
        showEmojiShower(context, '🗿', const Offset(200, 500), level: level);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const Key('emoji-shower')),
        findsWidgets,
        reason: 'level $level shows',
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(
        find.byKey(const Key('emoji-shower')),
        findsNothing,
        reason: 'level $level clears',
      );
    }
  });
}
