import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/screens/add_passkey_screen.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool needsNew}) async {
    final client = GrpcClient(host: '127.0.0.1', port: 1);
    final service = AuthService(grpcClient: client);
    final auth = AuthProvider(authService: service, grpcClient: client)
      ..needsNewPasskey = needsNew;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthService>.value(value: service),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const AddPasskeyScreen(),
        ),
      ),
    );
  }

  testWidgets('a passkey is proved again before another is added', (
    tester,
  ) async {
    await pump(tester, needsNew: false);
    expect(find.text(copy.addPasskey.unlockButton), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(copy.addPasskey.mistakes), findsNothing);
  });

  // Stuck passkeys: remove once none is left (docs/architecture/auth.md).
  testWidgets(
    'someone whose passkeys no sign-in may find names the new one at once',
    (tester) async {
      await pump(tester, needsNew: true);
      expect(find.text(copy.addPasskey.mistakes), findsOneWidget);
      expect(find.text(copy.addPasskey.unlockButton), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text(copy.addPasskey.submit), findsOneWidget);
    },
  );
}
