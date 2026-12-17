import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/rotation_text.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/screens/home/home_screen.dart';
import 'package:schlift/screens/home/volume_card.dart';
import 'package:schlift/screens/home/template_library_sheet.dart';
import 'package:schlift/widgets/next_workout.dart';
import 'package:schlift/widgets/template_row.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/theme/app_theme.dart';

import '../support/provider_harness.dart';

/// Home with StrongLifts A and B in rotation (onboarding's) and Arms as a
/// reserve (added later), at phone size.
Future<ProviderHarness> boot(WidgetTester tester) async {
  final h = (await tester.runAsync(() async {
    final h = await ProviderHarness.boot();
    await h.service.completeOnboarding(
      unit: WeightUnit.WEIGHT_UNIT_LB,
      libraryIds: ['stronglifts_a', 'stronglifts_b'],
    );
    await h.service.addLibraryTemplates(['arms']);
    await h.provider.loadActiveWorkout('test');
    return h;
  }))!;
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  final grpc = GrpcClient(host: '127.0.0.1', port: 1);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: h.provider),
        ChangeNotifierProvider.value(value: h.settings),
        Provider<WearableBridgeService>.value(
          value: NoopWearableBridgeService(),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            authService: AuthService(grpcClient: grpc),
            grpcClient: grpc,
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.theme,
        home: const Scaffold(body: HomeScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

/// Let the core answer until [done], then pump through any sheet's
/// entrance (the library's loading spinner never settles).
Future<void> settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _sheet = find.byType(TemplateLibraryPage);
Finder _inSheet(Finder f) => find.descendant(of: _sheet, matching: f);

/// Drag the sheet's list until [target] is built, letting the core answer
/// (the library loads from it) between drags.
Future<void> scrollSheetTo(
  WidgetTester tester,
  Finder target,
  double by,
) async {
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    // The page on top: the ones under it are offstage.
    await tester.drag(find.byType(Scrollable).first, Offset(0, -by));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

/// Open the Manage sheet and wait for the library.
Future<void> openSheet(WidgetTester tester) async {
  // More's sheet of saved workouts, then its pencil.
  await tester.tap(find.text(copy.home.otherChip));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(AppIcons.edit).first);
  await settle(
    tester,
    () =>
        _sheet.evaluate().isNotEmpty &&
        _inSheet(find.byType(CircularProgressIndicator)).evaluate().isEmpty,
  );
}

/// From the workouts page, the library's page (or the plans'); wait for
/// the library.
Future<void> openAdd(WidgetTester tester, {bool plans = false}) async {
  final label = plans ? copy.library.plansHeading : copy.library.addWorkout;
  await scrollSheetTo(tester, find.text(label), 200);
  await tester.tap(find.text(label));
  final page = find.byType(AddWorkoutPage);
  await settle(
    tester,
    () =>
        page.evaluate().isNotEmpty &&
        find
            .descendant(
              of: page,
              matching: find.byType(CircularProgressIndicator),
            )
            .evaluate()
            .isEmpty,
  );
}

/// Back from the page on top.
Future<void> back(WidgetTester tester) async {
  await tester.tap(find.byIcon(AppIcons.back));
  await tester.pumpAndSettle();
}

/// The chips in their groups, the suggestion's reason, and the Manage
/// sheet: the rotation check (its line and bars), the sections, what a
/// workout would add, adding into the rotation, moving to the reserves.
void main() {
  testWidgets('Home: rotation, Other, actions, the reason', (tester) async {
    final h = await boot(tester);
    addTearDown(h.dispose);

    final home = h.provider.home!;
    final suggested = home.templates.firstWhere(
      (t) => t.id == home.suggestedTemplateId,
    );
    expect(suggested.inRotation, isTrue);

    // The rotation's chips, no heading, then More; the saved workouts
    // (and the blank one) only in More's sheet.
    final l = copy.library;
    expect(find.text(l.rotationHeading), findsNothing);
    expect(find.widgetWithText(TemplateChip, 'StrongLifts A'), findsOneWidget);
    expect(find.widgetWithText(TemplateChip, 'StrongLifts B'), findsOneWidget);
    expect(find.text(copy.home.otherChip), findsOneWidget);
    expect(find.text(l.reservesHeading), findsNothing);
    expect(find.widgetWithText(TemplateChip, 'Arms'), findsNothing);
    expect(find.byType(Divider), findsNothing);

    // The card is the lifts and their numbers: why is the Why page's.
    final line = suggestionLine(home.suggestionReason);
    expect(line, isNotEmpty);
    expect(find.text(line), findsNothing);

    // More: the saved workouts and a blank one, in a sheet.
    await tester.tap(find.text(copy.home.otherChip));
    await tester.pumpAndSettle();
    expect(find.text(l.reservesHeading), findsOneWidget);
    expect(find.text(copy.home.emptyChip), findsOneWidget);

    // Arms picked from it, then into the rotation (the card has no menu:
    // that's Manage's).
    await tester.tap(find.widgetWithText(TemplateChip, 'Arms'));
    await tester.pumpAndSettle();
    // Picked, the Other chip goes by its name.
    expect(find.text(copy.home.otherChip), findsNothing);
    await tester.runAsync(
      () => h.provider.saveTemplate(
        h.provider.templates.firstWhere((t) => t.name == 'Arms').deepCopy()
          ..inRotation = true,
      ),
    );
    await settle(
      tester,
      () => h.provider.templates.firstWhere((t) => t.name == 'Arms').inRotation,
    );
    // In the rotation, it's a chip of its own.
    expect(find.widgetWithText(TemplateChip, 'Arms'), findsOneWidget);
    expect(find.text(copy.home.otherChip), findsOneWidget);
  });

  testWidgets('the Manage sheet: the check, sections, add, drag, delete', (
    tester,
  ) async {
    final h = await boot(tester);
    addTearDown(h.dispose);
    final l = copy.library;
    final inSheet = _inSheet;
    Finder row(String name) => find.widgetWithText(TemplateRow, name);
    Finder rowIcon(String name, String tooltip) =>
        find.descendant(of: row(name), matching: find.byTooltip(tooltip));
    Future<void> scrollTo(Finder target, double by) =>
        scrollSheetTo(tester, target, by);

    WorkoutTemplate named(String name) =>
        h.provider.templates.firstWhere((t) => t.name == name);

    await openSheet(tester);

    // The check: its heading above the bars of one lap's shares per
    // muscle, and only the warnings that apply; no gap line.
    final r = copy.rotation;
    final check = h.provider.rotationCheck!;
    final names = {for (final t in h.provider.templates) t.id: t.name};
    final body = inSheet(find.text(r.coverage));
    expect(body, findsOneWidget);
    final bars = inSheet(find.byType(VolumeCard));
    expect(bars, findsOneWidget);
    expect(tester.getTopLeft(body).dy, lessThan(tester.getTopLeft(bars).dy));
    expect(tester.widget<VolumeCard>(bars).volume, check.volume);
    for (final w in rotationWarningLines(check, names)) {
      expect(inSheet(find.text(w)), findsOneWidget);
    }
    expect(inSheet(find.textContaining('Trains everything')), findsNothing);

    // The sections, and no library row for what the user has.
    for (final title in [l.rotationHeading, l.reservesHeading]) {
      await scrollTo(inSheet(find.text(title)), 100);
      expect(inSheet(find.text(title)), findsOneWidget);
    }
    // A reserve that adds nothing the rotation misses says nothing.
    await scrollTo(row('Arms'), 100);
    expect(tester.widget<TemplateRow>(row('Arms')).note, isEmpty);
    await scrollTo(row('StrongLifts B'), -100);
    expect(
      inSheet(find.widgetWithText(TemplateRow, 'StrongLifts B')),
      findsOneWidget,
    );
    // Each of the user's rows: a drag handle and delete, nothing else.
    expect(
      find.descendant(
        of: row('StrongLifts B'),
        matching: find.byIcon(AppIcons.drag),
      ),
      findsOneWidget,
    );
    expect(rowIcon('StrongLifts B', l.delete), findsOneWidget);
    expect(
      find.descendant(
        of: row('StrongLifts B'),
        matching: find.byType(TextButton),
      ),
      findsNothing,
    );
    expect(inSheet(find.byType(Checkbox)), findsNothing);

    // + adds a library workout to the rotation and goes back to the
    // workouts, where it is.
    await openAdd(tester);
    await scrollTo(rowIcon('Big Three', l.addToPlan), 200);
    await tester.tap(rowIcon('Big Three', l.addToPlan));
    await settle(
      tester,
      () =>
          h.provider.templates.any((t) => t.name == 'Big Three') &&
          find.byType(AddWorkoutPage).evaluate().isEmpty,
    );
    await tester.pumpAndSettle();
    expect(named('Big Three').inRotation, isTrue);
    expect(find.byType(AddWorkoutPage), findsNothing);
    expect(rowIcon('Big Three', l.delete), findsOneWidget);

    // The list is [Rotation, A, B, Big Three, Reserves, Arms]. A drag
    // (through the list's own callback) of B past the Reserves heading makes
    // it the first in the reserves.
    List<String> names_(bool main) => [
      for (final t in h.provider.templates)
        if (t.inRotation == main) t.name,
    ];
    expect(names_(true), ['StrongLifts A', 'StrongLifts B', 'Big Three']);
    void drag(int from, int to) => tester
        .widget<ReorderableListView>(inSheet(find.byType(ReorderableListView)))
        .onReorderItem!(from, to);
    drag(2, 4);
    await settle(tester, () => !named('StrongLifts B').inRotation);
    expect(names_(true), ['StrongLifts A', 'Big Three']);
    expect(names_(false), ['StrongLifts B', 'Arms']);

    // Arms up to the top of the rotation: [Rotation, Arms, A, Big Three,
    // Reserves, B].
    drag(5, 1);
    await settle(tester, () => named('Arms').inRotation);
    expect(names_(true), ['Arms', 'StrongLifts A', 'Big Three']);
    expect(names_(false), ['StrongLifts B']);
    // Home's chips follow the same order, back on Home.
    await tester.tap(find.byIcon(AppIcons.back));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.widgetWithText(TemplateChip, 'Arms')).dx,
      lessThan(
        tester
            .getTopLeft(find.widgetWithText(TemplateChip, 'StrongLifts A'))
            .dx,
      ),
    );
    await openSheet(tester);

    // Emptying the reserves leaves a line to drop on.
    drag(5, 1);
    await settle(tester, () => named('StrongLifts B').inRotation);
    expect(names_(false), isEmpty);
    // Opened again, the page is at its top: down to the reserves.
    await scrollTo(inSheet(find.text(l.dropHere)), 200);
    expect(inSheet(find.text(l.dropHere)), findsOneWidget);

    // Delete asks, then removes one.
    await scrollTo(rowIcon('Arms', l.delete), -200);
    await tester.tap(rowIcon('Arms', l.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l.delete));
    await settle(
      tester,
      () => h.provider.templates.every((t) => t.name != 'Arms'),
    );
    expect(h.provider.templates.any((t) => t.name == 'Arms'), isFalse);

    // A reserve that adds a missing muscle says so. The rotation is B, A
    // and Big Three now, none of which trains core; Core goes in as a
    // reserves.
    await tester.runAsync(() => h.provider.addLibraryTemplates(['core']));
    await tester.pump();
    String note(String name) => tester.widget<TemplateRow>(row(name)).note;
    expect(note('StrongLifts A'), isEmpty, reason: 'in the rotation');
    await scrollTo(row('Core'), 200);
    final core = additionLine(['core']);
    expect(note('Core'), core);
    expect(
      find.descendant(of: row('Core'), matching: find.text(core)),
      findsOneWidget,
    );

    // So does a library row: Lower adds calves and core, Arms (back on
    // offer) nothing.
    await openAdd(tester);
    await scrollTo(row('Lower'), 200);
    expect(note('Lower'), additionLine(['calves', 'core']));
    await scrollTo(rowIcon('Arms', l.addToPlan), 200);
    expect(note('Arms'), isEmpty);
    await back(tester);

    // Core goes (asked, as every workout is) and is back on offer.
    await scrollTo(rowIcon('Core', l.delete), -200);
    await tester.tap(rowIcon('Core', l.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l.delete));
    await settle(
      tester,
      () => h.provider.templates.every((t) => t.name != 'Core'),
    );
    await openAdd(tester);
    await scrollTo(rowIcon('Core', l.addToPlan), 200);
    expect(note('Core'), core);
  });

  testWidgets('the Manage sheet: shares, no target, no numbers', (
    tester,
  ) async {
    final h = await boot(tester);
    addTearDown(h.dispose);
    await openSheet(tester);

    final bars = _inSheet(find.byType(VolumeCard));
    final card = tester.widget<VolumeCard>(bars);
    expect(card.proportional, isTrue);
    expect(card.volume, h.provider.rotationCheck!.volume);
    // A row per muscle and nothing that reads as a number: no set counts,
    // no target, no recovery hours.
    expect(
      find.descendant(of: bars, matching: find.textContaining(RegExp(r'\d'))),
      findsNothing,
    );
    expect(find.descendant(of: bars, matching: find.text('▲')), findsNothing);
    // The biggest share fills its track; Home's card is the weekly one.
    final most = card.volume
        .map((v) => v.completedSets7d)
        .reduce((a, b) => a > b ? a : b);
    expect(most, greaterThan(0));
    final shares = tester
        .widgetList<FractionallySizedBox>(
          find.descendant(
            of: bars,
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .map((b) => b.widthFactor)
        .toList();
    expect(shares.length, card.volume.length);
    expect(shares.reduce((a, b) => a! > b! ? a : b), 1.0);
    // Home, under the page, has the next workout, not the muscles' week
    // (that's on Progress now).
    final home = find.descendant(
      of: find.byType(HomeScreen, skipOffstage: false),
      matching: find.byType(VolumeCard, skipOffstage: false),
    );
    expect(home, findsNothing);
    expect(
      find.byType(NextWorkoutSection, skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('the Manage sheet: a ready-made plan becomes the rotation', (
    tester,
  ) async {
    final h = await boot(tester);
    addTearDown(h.dispose);
    await openSheet(tester);
    final l = copy.library;
    Finder plan(String id) => find.byKey(ValueKey('plan-$id'));
    Finder inPlan(String id, Finder f) =>
        find.descendant(of: plan(id), matching: f);

    // StrongLifts is what the rotation is; the others can be applied.
    await openAdd(tester, plans: true);
    await scrollSheetTo(tester, plan('push_pull_legs'), 200);
    expect(inPlan('stronglifts', find.text(l.planCurrent)), findsOneWidget);
    expect(inPlan('stronglifts', find.text(l.usePlan)), findsNothing);
    expect(
      inPlan('push_pull_legs', find.text('Push · Pull · Legs')),
      findsOneWidget,
    );

    await tester.tap(inPlan('push_pull_legs', find.text(l.usePlan)));
    List<String> names(bool main) => [
      for (final t in h.provider.templates)
        if (t.inRotation == main) t.name,
    ];
    await settle(tester, () => names(true).join() == 'PushPullLegs');
    await tester.pumpAndSettle();
    expect(names(true), ['Push', 'Pull', 'Legs']);
    expect(names(false), ['StrongLifts A', 'StrongLifts B', 'Arms']);
    // Back on the workouts; the library says which plan is the rotation.
    expect(find.byType(AddWorkoutPage), findsNothing);
    await openAdd(tester, plans: true);
    await scrollSheetTo(tester, plan('push_pull_legs'), 200);
    expect(inPlan('push_pull_legs', find.text(l.planCurrent)), findsOneWidget);
    expect(inPlan('stronglifts', find.text(l.usePlan)), findsOneWidget);

    // Home's chips: the plan's three in the rotation, the old rotation
    // saved, behind Other.
    await back(tester);
    await back(tester);
    for (final name in ['Push', 'Pull', 'Legs']) {
      expect(find.widgetWithText(TemplateChip, name), findsOneWidget);
    }
    for (final name in ['StrongLifts A', 'StrongLifts B', 'Arms']) {
      expect(find.widgetWithText(TemplateChip, name), findsNothing);
    }
    await tester.tap(find.text(copy.home.otherChip));
    await tester.pumpAndSettle();
    for (final name in ['StrongLifts A', 'StrongLifts B', 'Arms']) {
      expect(find.widgetWithText(TemplateChip, name), findsOneWidget);
    }
  });
}
