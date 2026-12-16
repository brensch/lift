/// The menu's lifetime calories, counted in a food: burgers until the
/// person picks another from the sheet the total opens, which shows what
/// the total would be in each and ticks the one in use. The sheet opens
/// only while the server lets the app record a food (`FOOD_UNITS`).
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/logic/foods.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/food_sheet.dart';
import 'package:schlift/widgets/menu_profile.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(ProviderHarness, AuthProvider)> boot(
    WidgetTester tester,
    Widget child,
  ) async {
    final h = (await tester.runAsync(() async {
      final h = await ProviderHarness.boot();
      await h.settings.load();
      return h;
    }))!;
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final grpc = GrpcClient(host: '127.0.0.1', port: 1);
    final auth = AuthProvider(
      authService: AuthService(grpcClient: grpc),
      grpcClient: grpc,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: auth),
          Provider<WorkoutServiceWrapper>.value(value: h.service),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    return (h, auth);
  }

  Finder row(String key) => find.byKey(ValueKey('food-$key'));

  test('every food the core lists has its own name', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.settings.load();
    final foods = h.settings.foods;
    expect(foods.first.key, 'burger');
    expect(foods.length, greaterThanOrEqualTo(10));
    for (final f in foods) {
      expect(foodName(f.key), isNot(f.key), reason: '${f.key} has no name');
    }
    final names = {for (final f in foods) foodName(f.key)};
    expect(names, hasLength(foods.length), reason: 'two share a name');
  });

  test('a total is counted in the food, short', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.settings.load();
    expect(h.settings.food!.key, 'burger');
    expect(countIn(10000, h.settings.food!), '20');
    final pickle = h.settings.foods.firstWhere((f) => f.key == 'pickle');
    expect(countIn(10000, pickle), '2.5k');
  });

  testWidgets('the sheet shows each food with the total in it', (tester) async {
    final (h, _) = await boot(tester, const FoodSheet(kcal: 10000));
    expect(find.text(copy.foods.title), findsOneWidget);
    for (final (key, figure) in [('burger', '20'), ('pickle', '2.5k')]) {
      final inRow = find.descendant(of: row(key), matching: find.text(figure));
      expect(inRow, findsOneWidget, reason: key);
    }
    // Burgers, the default, ticked; nothing else.
    expect(
      find.descendant(of: row('burger'), matching: find.byIcon(AppIcons.check)),
      findsOneWidget,
    );
    expect(find.byIcon(AppIcons.check), findsOneWidget);
    expect(h.settings.foods, isNotEmpty);
  });

  testWidgets('the menu counts in burgers, and the total opens the sheet '
      'only when the server allows it', (tester) async {
    final (h, auth) = await boot(tester, const MenuLifetime());
    final burgers = find.text(copy.foods.burger);
    expect(burgers, findsOneWidget);

    // Not allowed: the total is not a button.
    await tester.tap(burgers);
    await tester.pumpAndSettle();
    expect(find.byType(FoodSheet), findsNothing);

    auth.foodUnits = true;
    await tester.pumpAndSettle();
    await tester.tap(burgers);
    await tester.pumpAndSettle();
    expect(find.byType(FoodSheet), findsOneWidget);

    await tester.ensureVisible(row('pickle'));
    await tester.tap(row('pickle'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FoodSheet), findsNothing);
    expect(find.text(copy.foods.pickle), findsOneWidget);
    expect(find.text(copy.foods.burger), findsNothing);
    expect(h.settings.food!.key, 'pickle');

    // Recorded in the account: read back fresh.
    final fresh = SettingsProvider(h.service);
    await tester.runAsync(fresh.load);
    expect(fresh.food!.key, 'pickle');
  });

  test('a pick the core refuses goes back to the one before', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.settings.load();
    await h.settings.chooseFood(Food(key: 'space_icecream', kcal: 1));
    expect(h.settings.food!.key, 'burger');
  });
}
