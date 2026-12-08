/// The split bar's labels stay on one line, however long the times and
/// however narrow the phone: they shrink, never wrap.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/split_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final text in [1.0, 1.6]) {
    testWidgets('a lifetime on one line, 320dp, text ×$text', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 400),
              textScaler: TextScaler.linear(text),
            ),
            child: const Scaffold(
              body: SplitBar(
                parts: [
                  ('Lifting', 136200, Color(0xFF00AA00)),
                  ('Resting', 1389000, Color(0xFF0000AA)),
                  ('Yapping', 873000, Color(0xFFAA0066)),
                ],
                format: formatHoursMinutes,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final tops = {
        for (final name in ['Lifting', 'Resting', 'Yapping'])
          tester.getRect(find.text(name)).top.round(),
      };
      expect(tops, hasLength(1), reason: 'one line');
      for (final name in ['Lifting', 'Resting', 'Yapping']) {
        expect(tester.getRect(find.text(name)).right, lessThanOrEqualTo(320));
      }
    });
  }
}
