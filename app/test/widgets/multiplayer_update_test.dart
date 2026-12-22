import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/multiplayer_modal.dart';

/// An AccountSync the server turned away as too old.
class _TooOld extends AccountSync {
  _TooOld() : super(GrpcClient(host: '127.0.0.1', port: 1));

  @override
  bool get updateRequired => true;
}

/// Multiplayer in an app too old for the server says to update, and why
/// there's no multiplayer, instead of trying and failing.
void main() {
  testWidgets('multiplayer in a too-old app asks to update', (tester) async {
    final sync = _TooOld();
    addTearDown(sync.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AccountSync>.value(
        value: sync,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const MultiplayerModal(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(copy.updateRequired.pageBody), findsOneWidget);
    expect(find.text(copy.multiplayer.updateFirst), findsOneWidget);
    expect(find.text(copy.updateRequired.button), findsOneWidget);
  });
}
