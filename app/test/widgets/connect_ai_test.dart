import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/connect_ai.dart';

/// Copying the MCP address for another AI says what to do with it next.
void main() {
  testWidgets('copying the address says to ask the agent how to add it', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    final t = copy.onboarding.bot;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const Scaffold(body: ConnectAiSteps()),
      ),
    );
    expect(find.text(t.otherAiNote), findsOneWidget);
    expect(find.text(t.otherAiCopied), findsNothing);

    await tester.tap(find.text(t.otherAi));
    await tester.pump();

    expect(copied, endsWith('/api/mcp'));
    expect(find.text(t.otherAiCopied), findsOneWidget);
    expect(find.text(t.otherAiNote), findsNothing);
  });
}
