/// The menu's lifetime calories, counted in a food: burgers until the
/// person picks another on the page the total opens, which shows what the
/// total would be in each and marks the one in use. A tap picks a row;
/// Save records it; back changes nothing. The page opens only while the
/// server lets the app record a food (`FOOD_UNITS`).
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/logic/foods.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/screens/food_screen.dart';
import 'package:schlift/screens/open_loaded.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/menu_profile.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The menu's totals at '/', the foods page at '/foods', as the app
  /// routes them.
  Future<(ProviderHarness, AuthProvider)> boot(WidgetTester tester) async {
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
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: MenuLifetime(
              onPickFood: (kcal) => openFoods(context, kcal: kcal),
            ),
          ),
        ),
        GoRoute(
          path: '/foods',
          builder: (_, state) =>
              FoodScreen(loaded: loadedAs<FoodsLoaded>(state)),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: h.settings),
          ChangeNotifierProvider.value(value: auth),
          Provider<WorkoutServiceWrapper>.value(value: h.service),
        ],
        child: MaterialApp.router(theme: AppTheme.theme, routerConfig: router),
      ),
    );
    await let(tester);
    return (h, auth);
  }

  Finder row(String key) => find.byKey(ValueKey('food-$key'));
  Finder save() => find.widgetWithText(FilledButton, copy.foods.save);
  bool saveEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(save()).onPressed != null;

  test('every food the core lists has its own name and emoji', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.settings.load();
    final foods = h.settings.foods;
    expect(foods.first.key, 'burger');
    expect(foods.length, greaterThanOrEqualTo(10));
    for (final f in foods) {
      expect(foodName(f.key), isNot(f.key), reason: '${f.key} has no name');
      expect(foodEmoji(f.key), isNotEmpty, reason: '${f.key} has no emoji');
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

  test('a pick the core refuses goes back to the one before', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.settings.load();
    await h.settings.chooseFood(Food(key: 'space_icecream', kcal: 1));
    expect(h.settings.food!.key, 'burger');
  });

  testWidgets('the page shows each food with the total in it; a tap picks '
      'it, back changes nothing, Save records it', (tester) async {
    final (h, _) = await boot(tester);
    final listed = (await tester.runAsync(h.service.listFoods))!;
    final router = GoRouter.of(tester.element(find.byType(MenuLifetime)));
    router.push('/foods', extra: FoodsLoaded(listed, 10000));
    await let(tester);

    expect(find.text(copy.foods.title), findsOneWidget);
    for (final (key, figure) in [('burger', '20'), ('whole_chicken', '5')]) {
      final inRow = find.descendant(of: row(key), matching: find.text(figure));
      expect(inRow, findsOneWidget, reason: key);
    }
    expect(
      find.descendant(of: row('whole_chicken'), matching: find.text('🐔')),
      findsOneWidget,
    );
    // Burgers, in use, marked; nothing to save yet.
    expect(
      find.descendant(of: row('burger'), matching: find.byIcon(AppIcons.check)),
      findsOneWidget,
    );
    expect(find.byIcon(AppIcons.check), findsOneWidget);
    expect(saveEnabled(tester), isFalse);

    // A tap picks the chicken on the page only.
    await tester.tap(row('whole_chicken'));
    await tester.pump();
    expect(
      find.descendant(
        of: row('whole_chicken'),
        matching: find.byIcon(AppIcons.check),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(AppIcons.check), findsOneWidget);
    expect(saveEnabled(tester), isTrue);
    expect(h.settings.food!.key, 'burger');

    // Back without saving: still burgers.
    router.pop();
    await let(tester);
    expect(find.byType(FoodScreen), findsNothing);
    expect(h.settings.food!.key, 'burger');

    // Again, and Save.
    router.push('/foods', extra: FoodsLoaded(listed, 10000));
    await let(tester);
    await tester.tap(row('whole_chicken'));
    await tester.pump();
    await tester.tap(save());
    await let(tester);
    expect(find.byType(FoodScreen), findsNothing);
    expect(h.settings.food!.key, 'whole_chicken');
    final fresh = SettingsProvider(h.service);
    await tester.runAsync(fresh.load);
    expect(fresh.food!.key, 'whole_chicken', reason: 'recorded in the account');
  });

  testWidgets('the menu labels the total with the food, and opens the page '
      'only when the server allows it', (tester) async {
    final (h, auth) = await boot(tester);
    final burgers = find.text(foodName('burger'));
    expect(burgers, findsOneWidget);

    // Not allowed: the total is not a button.
    await tester.tap(burgers);
    await let(tester);
    expect(find.byType(FoodScreen), findsNothing);

    auth.foodUnits = true;
    await tester.pump();
    await tester.tap(burgers);
    await let(tester);
    expect(find.byType(FoodScreen), findsOneWidget);

    await tester.tap(row('whole_chicken'));
    await tester.pump();
    await tester.tap(save());
    await let(tester);
    expect(find.byType(FoodScreen), findsNothing);
    expect(find.text(foodName('whole_chicken')), findsOneWidget);
    expect(find.text(foodName('burger')), findsNothing);
    expect(h.settings.food!.key, 'whole_chicken');
  });
}

/// Lets the core answer, then settles.
Future<void> let(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();
  }
}
