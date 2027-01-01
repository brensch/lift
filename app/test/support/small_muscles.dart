/// An account that counts its sets by small muscles, on the real core, and
/// its screens at a phone's size.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/screens/muscles/muscles_page.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/theme/app_theme.dart';

import 'packed.dart';
import 'provider_harness.dart';

final _nowhere = GrpcClient(host: '127.0.0.1', port: 1);

/// Where pictures go, when they are wanted ([shot]).
final _shotsDir = Platform.environment['SHOTS_DIR'];

/// Everything a page needs over it, the account's muscles and exercises
/// read. [lifts] were each done [daysAgo] ([ProviderHarness.seedHistory]).
Future<ProviderHarness> bootSmall(
  WidgetTester tester, {
  Map<String, (double, int)> lifts = const {},
  int daysAgo = 1,
}) async {
  final h = (await tester.runAsync(() async {
    final h = await ProviderHarness.boot();
    await h.settings.load();
    // Anything recorded of its groups makes it such an account.
    await h.core.receive(
      packed([
        event(1, 'small', 1, {
          'muscleGroupsOrdered': {'ids': <String>[]},
        }),
      ]),
    );
    if (lifts.isNotEmpty) await h.seedHistory(lifts, daysAgo: daysAgo);
    await h.provider.refreshHome();
    if (_shotsDir != null) await _icons();
    return h;
  }))!;
  _on = h;
  addTearDown(() {
    _on = null;
    h.dispose();
  });
  return h;
}

/// The icons' fonts, for pictures to look at.
Future<void> _icons() async {
  for (final weight in ['Regular', 'Fill']) {
    const at = 'packages/phosphor_flutter';
    final name = weight == 'Regular' ? 'Phosphor' : 'Phosphor-$weight';
    final loader = FontLoader('$at/Phosphor$weight')
      ..addFont(rootBundle.load('$at/lib/fonts/$name.ttf'));
    await loader.load();
  }
}

/// Pages under test, each of [size] with its text [text] times as large.
Future<void> pumpSmall(
  WidgetTester tester,
  ProviderHarness h,
  Widget home, {
  Size size = const Size(390, 844),
  double text = 1,
  AccountSync? sync,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: h.provider),
        ChangeNotifierProvider.value(value: h.settings),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            authService: AuthService(grpcClient: _nowhere),
            grpcClient: _nowhere,
          ),
        ),
        Provider<WearableBridgeService>.value(
          value: NoopWearableBridgeService(),
        ),
        ChangeNotifierProvider(create: (_) => sync ?? AccountSync(_nowhere)),
      ],
      child: RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.theme,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: home,
        ),
      ),
    ),
  );
  await turn(tester);
}

/// What says that another phone changed the account.
class FakeSync extends ChangeNotifier implements AccountSync {
  @override
  int revision = 7;

  void changed() {
    revision++;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The account on show, for [turn] to ask.
ProviderHarness? _on;

/// Lets the core answer and the pages it opens slide in: the figure never
/// stops moving, so nothing settles. The core answers in turn, so once it
/// has answered this it has done what was asked before; a save asks more
/// after its own answer, and so this asks again.
Future<void> turn(WidgetTester tester) async {
  for (var asked = 0; asked < 4; asked++) {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.runAsync(() async => _on?.provider.service.getHome());
  }
  await tester.pump(const Duration(milliseconds: 80));
}

/// A picture of the screen as it is, for a person to look at, where
/// `SHOTS_DIR` says to put them; nothing otherwise.
Future<void> shot(WidgetTester tester, String name) async {
  final dir = _shotsDir;
  if (dir == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

/// The Last 7 days page with [id]'s group open on it.
Future<void> openGroup(
  WidgetTester tester,
  ProviderHarness h,
  String id,
) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSmall(tester, h, const MusclesPage());
  await tapGroup(tester, id);
}

Future<void> tapGroup(WidgetTester tester, String id) async {
  final row = find.byKey(Key('group-$id'), skipOffstage: false);
  await tester.scrollUntilVisible(
    row,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(row);
  await turn(tester);
}
