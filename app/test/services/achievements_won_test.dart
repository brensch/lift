/// Achievements as they are won: a workout's summary has its own at once,
/// from this phone, and one won outside a workout is said over the app.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/achievements_screen.dart';
import 'package:schlift/screens/completed_workout_screen.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/toast.dart';
import 'package:schlift/share/share_screen.dart';
import 'package:schlift/share/spin_video.dart';
import 'package:schlift/share/share_stickers.dart';
import 'package:schlift/share/share_workout.dart';
import 'package:schlift/share/sticker_kinds.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/gym_bro/achievement_pictures.dart';
import 'package:schlift/widgets/gym_bro/achievement_won.dart';
import 'package:schlift/widgets/gym_bro/plate.dart';
import 'package:schlift/widgets/gym_bro/spinning_plate.dart';
import 'package:schlift/widgets/gym_bro/unlock_all.dart';

import '../support/provider_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the first workout wins its achievement on its summary', () async {
    final h = await ProviderHarness.boot();
    addTearDown(h.dispose);
    await h.start(['squat']);
    final id = h.provider.workout!.id;
    final set = h.provider.proposedSets.first;
    await h.provider.completeSet(set.id, 10, 20);
    expect((await loadCompletedWorkout(h.service, id)).achievements, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await h.provider.endWorkout(fireEndedCallback: false);
    final won = (await loadCompletedWorkout(h.service, id)).achievements;
    expect(won.map((a) => a.key), contains('n00b'));
    expect(won.every((a) => a.workoutId == id), isTrue);
  });

  testWidgets('one won outside a workout is said over the app', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        scaffoldMessengerKey: appMessengerKey,
        home: const Scaffold(),
      ),
    );
    showAchievementWon(Achievement(key: 'from_a_later_version'));
    showAchievementWon(Achievement(key: 'picky'));
    await tester.pumpAndSettle();
    final c = copy.achievements;
    expect(find.text(c.won), findsOneWidget);
    expect(find.text(c.picky.name), findsOneWidget);
    expect(find.text(c.picky.said), findsOneWidget);
    expect(find.byType(AchievementPlate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one on the summary opens the share page on it', (tester) async {
    tester.view.physicalSize = const Size(824, 1830);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    late ProviderHarness h;
    late CompletedWorkoutData data;
    await tester.runAsync(() async {
      h = await ProviderHarness.boot();
      await h.start(['squat']);
      final id = h.provider.workout!.id;
      await h.provider.completeSet(h.provider.proposedSets.first.id, 10, 45);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await h.provider.endWorkout(fireEndedCallback: false);
      data = await loadCompletedWorkout(h.service, id);
    });
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: h.settings),
          ChangeNotifierProvider<WorkoutProvider>.value(value: h.provider),
          ChangeNotifierProvider(
            create: (_) => AccountSync(GrpcClient(host: '127.0.0.1', port: 1)),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: CompletedWorkoutScreen(
            workoutId: data.response.workout.id,
            loaded: (
              response: data.response,
              heartRate: data.heartRate,
              partners: data.partners,
              achievements: [
                Achievement(key: 'n00b'),
                Achievement(key: 'nice'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Each says what it took, and not that it is unlocked.
    expect(find.text(copy.achievements.won), findsNothing);
    expect(find.text(copy.achievements.n00b.said), findsOneWidget);
    expect(find.text(copy.achievements.n00b.body), findsOneWidget);
    final row = find.text(copy.achievements.nice.name).first;
    await tester.tap(row);
    // It opens once its plate is drawn; a second tap opens no other.
    await tester.tap(row);
    for (
      var i = 0;
      i < 100 && find.byType(ShareScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    final page = tester.widget<ShareScreen>(find.byType(ShareScreen));
    expect(page.achievement, 'nice');
    expect(page.plate!.achievement, 'nice');
    expect(find.byKey(const ValueKey(StickerKind.spin)), findsOneWidget);
  });

  testWidgets('every achievement is listed at a phone\'s width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(824, 30000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: AchievementsScreen(
          user: User(id: 'b', name: 'Bob'),
          achievements: [
            for (final key in achievementPictures.keys)
              Achievement(key: key, have: 1, need: 2),
            Achievement(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(AchievementPlate),
      findsNWidgets(achievementPictures.length + 1),
    );
    // A debug build can show them all earned, the secret ones too.
    addTearDown(() => unlockAll.value = false);
    await tester.tap(find.text(copy.achievements.unlockAll));
    await tester.pumpAndSettle();
    final all = achievementPictures.length;
    expect(find.text('$all of $all achievements'), findsOneWidget);
    expect(find.text(copy.achievements.nearly), findsNothing);
  });

  testWidgets('one earned opens its picture large', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: AchievementsScreen(
          user: User(id: 'b', name: 'Bob'),
          achievements: [
            Achievement(key: 'moon', have: 1, need: 2),
            Achievement(key: 'picky', earnedAtMs: Int64(1)),
          ],
        ),
      ),
    );
    final c = copy.achievements;
    // What each takes is listed; what is said of one, once it is earned.
    expect(find.text(c.moon.body), findsOneWidget);
    expect(find.text(c.moon.said), findsNothing);
    expect(find.text(c.picky.body), findsOneWidget);
    expect(find.text(c.picky.said), findsOneWidget);
    await tester.tap(find.text(c.moon.name));
    await tester.pumpAndSettle();
    expect(find.byType(AchievementScreen), findsNothing);
    PlatePainter? drawn() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<PlatePainter>()
        .firstOrNull;
    await tester.tap(find.text(c.picky.name));
    // Its page waits for its plate, and has it from the first frame.
    for (var i = 0; i < 100 && drawn() == null; i++) {
      expect(find.byType(AchievementScreen), findsNothing);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(find.byType(AchievementScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(find.byType(SpinningPlate)).width, greaterThan(300));
    // The bar says what the list's does.
    expect(
      find.text(c.count.replaceAll('{n}', '1').replaceAll('{all}', '2')),
      findsOneWidget,
    );
    // Open, it turns by itself.
    Offset turned() => drawn()!.turned;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final before = turned();
    expect(before.dx, isNot(0));
    // Held it is still; dragged, it turns with the finger.
    final plate = find.byType(SpinningPlate);
    final finger = await tester.startGesture(tester.getCenter(plate));
    await tester.pump(const Duration(seconds: 5));
    expect(turned(), before);
    await finger.moveBy(Offset(tester.getSize(plate).width * 0.47, 0));
    await tester.pump();
    expect(turned().dx, closeTo(before.dx - 1, 0.01));
    await finger.up();
    // And flies back into its row.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(drawn(), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one of your own is shared from its page', (tester) async {
    resetShareCards();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Future<void> open(String userId) => tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider?>.value(
        key: ValueKey(userId),
        value: _SignedIn(userId),
        child: MaterialApp(
          theme: AppTheme.theme,
          home: AchievementScreen(
            user: User(id: 'b', name: 'Bob'),
            achievement: Achievement(key: 'picky', earnedAtMs: Int64(1)),
          ),
        ),
      ),
    );
    await open('someone else');
    expect(find.text(copy.share.button), findsNothing);
    await open('b');
    await tester.tap(find.text(copy.share.button));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.byKey(const ValueKey(StickerKind.achievements)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey(StickerKind.receipt)), findsNothing);
    expect(find.text(copy.share.achievementsOne), findsNWidgets(2));
    expect(find.text(copy.share.save), findsOneWidget);
    expect(find.text(copy.share.file), findsNothing);
    // All of it, its plate and its words; no video without a plate to turn.
    expect(find.byKey(const ValueKey(StickerKind.plate)), findsOneWidget);
    expect(find.byKey(const ValueKey(StickerKind.words)), findsOneWidget);
    expect(find.byKey(const ValueKey(StickerKind.spin)), findsNothing);
  });

  testWidgets('an achievement is shared whole, or its plate, its words or its '
      'plate turning', (tester) async {
    resetShareCards();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.theme, home: const Scaffold()),
    );
    final context = tester.element(find.byType(Scaffold));
    final plate = (await tester.runAsync(
      () => LoadedPlate.load(context, 'picky', name: 'Bob'),
    ))!;
    addTearDown(plate.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: ShareScreen(
          workout: ShareWorkout.achievement('picky'),
          achievement: 'picky',
          plate: plate,
          name: 'Bob',
          unlocked: const ['picky', 'nice'],
        ),
      ),
    );
    await tester.pump();
    // All four on the screen at once.
    for (final kind in [
      StickerKind.achievements,
      StickerKind.plate,
      StickerKind.words,
      StickerKind.spin,
    ]) {
      expect(find.byKey(ValueKey(kind)).hitTestable(), findsOneWidget);
    }
    // Each says it is unlocked, and the moving one what to do with it.
    expect(find.text(copy.share.achievementTag), findsNWidgets(4));
    expect(find.text(copy.share.cutout), findsOneWidget);
    // The words carry the app's mark, as all of it does; a plate is bare.
    Finder mark(StickerKind kind) => find.descendant(
      of: find.byKey(ValueKey(kind)),
      matching: find.byWidgetPredicate(
        (w) => w is Sticker && w.kind == StickerKind.wordmark,
      ),
    );
    expect(mark(StickerKind.achievements), findsOneWidget);
    expect(mark(StickerKind.words), findsOneWidget);
    expect(mark(StickerKind.plate), findsNothing);
    // A picture can be copied, a video can't.
    bool copies() => tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text(copy.share.copy),
            matching: find.bySubtype<OutlinedButton>(),
          ),
        )
        .enabled;
    expect(copies(), isTrue);
    await tester.tap(find.byKey(const ValueKey(StickerKind.spin)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(copies(), isFalse);
    // Another picked on one card is the one on all of them.
    await tester.tap(
      find.byTooltip('${copy.share.options}: ${StickerKind.spin.label}'),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text(copy.achievements.nice.name));
    PlatePainter? drawn() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byKey(
              const ValueKey(StickerKind.spin),
              skipOffstage: false,
            ),
            matching: find.byType(CustomPaint, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .map((p) => p.painter)
        .whereType<PlatePainter>()
        .firstOrNull;
    for (var i = 0; i < 100 && drawn()?.plate.achievement != 'nice'; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(drawn()!.plate.achievement, 'nice');
    expect(
      tester
          .widgetList<Sticker>(find.byType(Sticker, skipOffstage: false))
          .where((s) => s.kind.ofAchievement)
          .map((s) => s.workout.achievements.single),
      ['nice', 'nice', 'nice'],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plate seen nearly edge on has no holes in it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.theme, home: const Scaffold()),
    );
    final context = tester.element(find.byType(Scaffold));
    const side = 432;
    await tester.runAsync(() async {
      final plate = (await LoadedPlate.load(context, 'picky', name: 'Bob'))!;
      for (var round = 1.45; round < 1.7; round += 0.02) {
        final recorder = ui.PictureRecorder();
        PlatePainter(
          plate,
          turned: Offset(round, -0.14),
          pixel: 1 / side,
        ).paint(Canvas(recorder), Size.square(side * 1.0));
        final picture = recorder.endRecording();
        final image = await picture.toImage(side, side);
        picture.dispose();
        final pixels = (await image.toByteData())!;
        image.dispose();
        var holes = 0;
        for (var y = 0; y < side; y++) {
          final solid = [
            for (var x = 0; x < side; x++)
              if (pixels.getUint8((y * side + x) * 4 + 3) > 200) x,
          ];
          if (solid.isEmpty) continue;
          holes += solid.last - solid.first + 1 - solid.length;
        }
        expect(holes, 0, reason: 'turned $round');
      }
      plate.dispose();
    });
  });

  testWidgets('a video of a plate is written a turn at a time, and stops when '
      'told to', (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('schlift/video');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.theme, home: const Scaffold()),
    );
    final context = tester.element(find.byType(Scaffold));
    await tester.runAsync(() async {
      final plate = (await LoadedPlate.load(context, 'picky', name: 'Bob'))!;
      final made = await writeSpinVideo(
        plate,
        File('spin.mp4'),
        onProgress: (done) => done < 2 / 120,
      );
      plate.dispose();
      expect(made, isFalse);
    });
    expect(calls.map((c) => c.method), ['open', 'add', 'add', 'cancel']);
    final side = (calls.first.arguments as Map)['side'] as int;
    final [first, second] = [
      for (final c in calls.sublist(1, 3)) c.arguments as Uint8List,
    ];
    expect(first.length, side * side * 3 ~/ 2);
    // Its corners are the plain ground, near white and with no tint, and it
    // has turned between the two.
    for (final frame in [first, second]) {
      expect(frame.sublist(0, 4), everyElement(closeTo(226, 1)));
      expect(frame.sublist(side * side, side * side + 4), [
        for (var i = 0; i < 4; i++) closeTo(128, 1),
      ]);
    }
    expect(first, isNot(second));
  });
}

class _SignedIn extends ChangeNotifier implements AuthProvider {
  @override
  final String userId;
  _SignedIn(this.userId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
