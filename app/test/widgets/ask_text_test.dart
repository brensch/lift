import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/common/flat.dart';

/// A text sheet closed while its field is still drawn, sliding away: the
/// field keeps its controller until it's gone, and what was typed comes
/// back.
void main() {
  testWidgets('a text sheet tapped away keeps what was typed', (tester) async {
    String? got;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async =>
                  got = await askText(c, title: 'Name', initial: 'Volume'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Heavy');
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(got, 'Heavy');
    expect(find.byType(TextField), findsNothing);
  });
}
