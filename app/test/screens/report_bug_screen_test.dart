import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/screens/report_bug_screen.dart';
import 'package:schlift/theme/app_theme.dart';

void main() {
  testWidgets('a photo can be added and taken off again', (tester) async {
    final c = copy.reportBug;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: ReportBugScreen(
          pickPhoto: () async =>
              img.encodePng(img.Image(width: 30, height: 60)),
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    await tester.tap(find.text(c.addPhoto));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text(c.addPhoto), findsNothing);
    await tester.tap(find.byTooltip(c.removePhoto));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.text(c.addPhoto), findsOneWidget);
  });
}
