import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/screens/workout_tab.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/update_required_banner.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Retry on the startup error opens the account again', (
    tester,
  ) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    var retried = 0;
    h.provider.onRetryStartup = () async => retried++;
    h.provider.reportLoadError(Exception('the file would not open'));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: h.provider,
        child: MaterialApp(theme: AppTheme.theme, home: const WorkoutTab()),
      ),
    );
    expect(find.text(copy.startup.failed), findsOneWidget);

    await tester.tap(find.text(copy.startup.retry));
    await tester.pump();
    expect(retried, 1);
    // Still the error, not a spinner that would never end.
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a new account the server never sends is said, with a Retry', (
    tester,
  ) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    final sync = _Sync();
    addTearDown(sync.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider<AccountSync>.value(value: sync),
        ],
        child: MaterialApp(theme: AppTheme.theme, home: const WorkoutTab()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    sync.unreachable();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(copy.errors.offline), findsOneWidget);
    expect(find.text(copy.startup.retry), findsOneWidget);
  });

  testWidgets('a new account an app too old to get says to update', (
    tester,
  ) async {
    final h = (await tester.runAsync(ProviderHarness.boot))!;
    addTearDown(h.dispose);
    final sync = _Sync();
    addTearDown(sync.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.provider),
          ChangeNotifierProvider<AccountSync>.value(value: sync),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          builder: (context, child) => UpdateRequiredBanner(child: child!),
          home: const WorkoutTab(),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    sync.tooOld();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(copy.updateRequired.pageBody), findsOneWidget);
    expect(find.text(copy.updateRequired.present), findsOneWidget);
    // Said once, whole: the banner over the top stays away.
    expect(find.text(copy.updateRequired.title), findsOneWidget);
    expect(find.text(copy.updateRequired.body), findsNothing);
    expect(find.text(copy.updateRequired.button), findsOneWidget);
  });
}

class _Sync extends AccountSync {
  _Sync() : super(GrpcClient(host: '127.0.0.1', port: 1));

  bool _out = false;

  bool _old = false;

  @override
  bool get outOfReach => _out;

  @override
  bool get updateRequired => _old;

  void tooOld() {
    _old = true;
    notifyListeners();
  }

  void unreachable() {
    _out = true;
    notifyListeners();
  }
}
