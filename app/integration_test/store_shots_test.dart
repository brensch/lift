// Store screenshot capture: the real app, on accounts a scene file
// describes (store/scenes.yaml), one shot per scene. The backend builds the
// accounts from the same file at startup (SEED_SCENES); here the app signs
// in to each and goes straight to each shot's screen, through its own
// routes, and saves it under the shot's name. Framing and upload happen in
// scripts/frame_store_screenshots.py and store-assets.yml.
//
// Run by `make store-capture` (build and shoot) and `make store-shoot`
// (shoot again with the app already built). Without STORE_SCENES, as in
// the plain e2e suite, it has nothing to shoot and passes.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart'
    show WorkoutHeartRatePoint;
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/screens/other_app_import_screen.dart';
import 'package:schlift/screens/tutorial_screen.dart';
import 'package:schlift/screens/workout_tutorial_screen.dart';
import 'package:schlift/theme/app_icons.dart';
import 'package:yaml/yaml.dart';
import 'package:schlift/share/spin_video.dart';
import 'package:schlift/widgets/gym_bro/spinning_plate.dart';
import 'package:schlift/widgets/plate_visualization.dart';
import 'package:schlift/logic/motivation.dart';
import 'package:schlift/widgets/dialogs/motivation_dialog.dart';
import 'package:schlift/widgets/workout_bar/workout_bottom_bar.dart';
import 'package:schlift/screens/workout/workout_clock_page.dart';
import 'package:schlift/screens/exercise_detail_screen.dart';
import 'dart:ui' as ui;
import 'package:schlift/widgets/common/horizontal_shaker.dart';
import 'package:schlift/logic/clock.dart';

import 'support/scenario.dart';
import 'support/quiet.dart';

/// Feed heart rate the way the watch does: a batch of samples into the
/// provider's wearable ingest path, covering the workout so far. Each call
/// extends the series up to now, so the bar's live number and the Heart tab
/// both have data. Shape: climbs through a set, falls through the rest.
Future<void> feedHeartRate(WidgetTester tester, {required int sinceMs}) async {
  final wp = Provider.of<WorkoutProvider>(
    tester.element(find.byType(MaterialApp).first),
    listen: false,
  );
  final workout = wp.workout;
  if (workout == null) return;
  final nowMs = Clock.nowMs();
  final startMs = workout.startedAtMs.toInt();
  final samples = <WorkoutHeartRatePoint>[];
  for (var t = math.max(sinceMs, startMs); t <= nowMs; t += 2000) {
    final secs = (t - startMs) / 1000;
    // ~3-minute set/rest cycle: up to ~145 while lifting, down to ~105 resting.
    final phase = (secs % 180) / 180;
    final bpm = phase < 0.3
        ? 105 + 40 * (phase / 0.3)
        : 145 - 40 * ((phase - 0.3) / 0.7);
    samples.add(
      WorkoutHeartRatePoint()
        ..sampledAtMs = Int64(t)
        ..bpm = bpm + math.sin(secs / 7) * 2,
    );
  }
  wp.ingestWearHeartRateBatch(
    WearSensorBatch()
      ..batchId = 'store-$sinceMs-$nowMs'
      ..workoutId = workout.id
      ..heartRate.addAll(samples),
  );
  await quietApp(tester);
}

/// A year of Strong workouts, as its export writes them: what the import
/// slide previews.
String strongExport() {
  final rows = [
    'Date,Workout Name,Duration,Exercise Name,Set Order,Weight (lb),Reps,'
        'Distance,Seconds,Notes,Workout Notes,RPE',
  ];
  final days = [
    (
      'Push',
      [
        ('Bench Press (Barbell)', 135.0),
        ('Overhead Press (Barbell)', 85.0),
        ('Lateral Raise (Dumbbell)', 15.0),
      ],
    ),
    (
      'Pull',
      [
        ('Deadlift (Barbell)', 185.0),
        ('Pull Up', 0.0),
        ('Bicep Curl (Dumbbell)', 20.0),
      ],
    ),
    (
      'Legs',
      [
        ('Squat (Barbell)', 155.0),
        ('Romanian Deadlift (Barbell)', 135.0),
        ('Leg Press', 270.0),
      ],
    ),
  ];
  final start = DateTime(2025, 12, 1, 18);
  for (var i = 0; i < 150; i++) {
    final (name, lifts) = days[i % 3];
    final at = start.add(Duration(days: i * 2 + i ~/ 5));
    final date =
        '${at.year}-${at.month.toString().padLeft(2, '0')}-'
        '${at.day.toString().padLeft(2, '0')} 18:00:00';
    for (final (lift, base) in lifts) {
      final weight = base == 0 ? 0 : base + (i ~/ 6) * 5;
      for (var set = 1; set <= 3; set++) {
        rows.add(
          '$date,$name,1h 2m,$lift,$set,$weight,${base == 0 ? 8 : 5},0,0,,,',
        );
      }
    }
  }
  return '${rows.join('\n')}\n';
}

/// Pump until [done], a frame every 100 ms, for at most [seconds]; never
/// a fixed wait. Whether it came.
Future<bool> until(
  WidgetTester tester,
  bool Function() done, {
  int seconds = 15,
}) async {
  final waited = Stopwatch()..start();
  while (waited.elapsed.inSeconds < seconds) {
    if (done()) return true;
    await tester.pump(frame);
  }
  return done();
}

bool showing(Finder f) => f.evaluate().isNotEmpty;

/// The first widget showing exactly [text], else the first whose text
/// contains it.
Element textElement(WidgetTester tester, String text) {
  final exact = find.text(text);
  return tester.element(
    exact.evaluate().isNotEmpty ? exact.first : find.textContaining(text).first,
  );
}

/// The smallest widget holding every one of [elements].
Element commonAncestor(List<Element> elements) {
  final chain = <Element>[elements.first];
  elements.first.visitAncestorElements((e) {
    chain.add(e);
    return true;
  });
  var at = 0;
  for (final other in elements.skip(1)) {
    final mine = <Element>{other};
    other.visitAncestorElements((e) {
      mine.add(e);
      return true;
    });
    while (!mine.contains(chain[at])) {
      at++;
    }
  }
  return chain[at];
}

/// Where [element] is on the screen: left, top, right, bottom as shares of
/// the screen (what the framer crops a capture with).
List<double> screenShare(WidgetTester tester, Element element) {
  final box = element.renderObject! as RenderBox;
  final topLeft = box.localToGlobal(Offset.zero);
  // The app's own size: what the capture is of.
  final view = tester.getSize(find.byType(MaterialApp).first);
  return [
    topLeft.dx / view.width,
    topLeft.dy / view.height,
    (topLeft.dx + box.size.width) / view.width,
    (topLeft.dy + box.size.height) / view.height,
  ];
}

/// The first widget [spec] names: a text, or `{widget: <class name>}`.
Element named(WidgetTester tester, Object spec) {
  if (spec is YamlMap) {
    final type = spec['widget'] as String;
    final found = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == type,
    );
    if (found.evaluate().isEmpty) throw StateError('no $type on screen');
    return tester.element(found.first);
  }
  return textElement(tester, spec as String);
}

/// Every widget [spec] names: each of a class (`{widget: <class name>}`),
/// or the first text that says it.
List<Element> everyNamed(WidgetTester tester, Object spec) {
  if (spec is YamlMap) {
    final type = spec['widget'] as String;
    final found = find
        .byWidgetPredicate((w) => w.runtimeType.toString() == type)
        .evaluate()
        .toList();
    if (found.isEmpty) throw StateError('no $type on screen');
    return found;
  }
  return [textElement(tester, spec as String)];
}

/// Until any card shaking for attention (the one up next) has just shaken,
/// so it sits still, where it belongs, for the next few seconds.
Future<void> waitOutShake(WidgetTester tester) async {
  List<HorizontalShakerState> shakers() => tester
      .stateList<HorizontalShakerState>(find.byType(HorizontalShaker))
      .where((s) => s.widget.active)
      .toList();
  if (shakers().isEmpty) return;
  await until(tester, () => shakers().any((s) => s.shaking), seconds: 6);
  await until(tester, () => !shakers().any((s) => s.shaking), seconds: 2);
}

/// The app's own widgets a shot's `pieces` can draw alone, built from the
/// signed-in account as the app builds them; [spec] is the piece's line in
/// store/scenes.yaml.
final Map<String, Widget Function(BuildContext, YamlMap)> pieceWidgets = {
  // The plates for `weight_lb`: the end of the bar, `bar` points tall, and
  // the weight sheet's list of them beside it.
  'plates': (context, spec) {
    final weight = (spec['weight_lb'] as num).toDouble();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HalfBarbell(
            weightLb: weight,
            height: (spec['bar'] as num).toDouble(),
          ),
          ClipRect(
            child: Align(
              alignment: Alignment.centerRight,
              widthFactor: PlateSummary.listShare,
              child: PlateSummary(weightLb: weight),
            ),
          ),
        ],
      ),
    );
  },
  // An achievement's plate, stopped `turned` of the way round.
  'achievement': (context, spec) => _StoppedPlate(
    spec['achievement'] as String,
    turned: (spec['turned'] as num).toDouble(),
  ),
  // The lift's page (its estimated max and the chart), for `exercise`.
  'exercise_detail': (context, spec) =>
      ExerciseDetailScreen(exercise: spec['exercise'] as String),
  // The workout's clock page: the timer, and lifting against resting.
  'workout_clock': (context, spec) => const WorkoutClockPage(),
  // The bar under a workout: your card, and your partners' over it.
  'workout_bar': (context, spec) => const WorkoutBottomBar(),
  // The workout's motivational quote, in its pop-up.
  'motivation': (context, spec) => MotivationDialog(
    quote: motivationFor(context.read<WorkoutProvider>().workout!),
  ),
};

/// [achievement]'s plate as it is [turned] of the way round.
class _StoppedPlate extends StatefulWidget {
  final String achievement;
  final double turned;
  const _StoppedPlate(this.achievement, {required this.turned});

  @override
  State<_StoppedPlate> createState() => _StoppedPlateState();
}

class _StoppedPlateState extends State<_StoppedPlate> {
  LoadedPlate? _plate;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_asked) {
      _asked = true;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final plate = await LoadedPlate.load(
      context,
      widget.achievement,
      name: 'Schlift',
    );
    if (!mounted) return plate?.dispose();
    setState(() => _plate = plate);
  }

  @override
  void dispose() {
    _plate?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final plate = _plate;
      final size = box.maxWidth;
      return CustomPaint(
        size: Size.square(size),
        painter: plate == null
            ? null
            // Four pixels to a point, as drawPiece saves it.
            : PlatePainter(
                plate,
                turned: spinAt(widget.turned),
                pixel: 1 / (size * 4),
              ),
      );
    },
  );
}

/// Draw one of [pieceWidgets] alone, `width` points wide (and `height`
/// tall, for a page, scrolled to `scroll_to`; else as tall as it is), cut
/// under `below` and over `above`, on the app's background, over the screen in the running app (so with its theme and
/// its account), and write it to `<file>.png` four times over, sharp at
/// any size the framer shows it.
Future<void> drawPiece(
  WidgetTester tester,
  BuildContext context,
  String file,
  YamlMap spec,
) async {
  final build = pieceWidgets[spec['widget'] as String];
  if (build == null) throw StateError('$file: no piece ${spec['widget']}');
  final boundary = GlobalKey();
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(
    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: spec['height'] == null
                    // As tall as it is: in a list, as most of these are
                    // in the app, so it takes only the height it needs.
                    ? SingleChildScrollView(
                        child: SizedBox(
                          width: (spec['width'] as num).toDouble(),
                          child: build(context, spec),
                        ),
                      )
                    : SizedBox(
                        width: (spec['width'] as num).toDouble(),
                        height: (spec['height'] as num).toDouble(),
                        child: build(context, spec),
                      ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // Its data (a page loads its own) and its first frames.
  await quietApp(tester);
  // An achievement's plate draws its faces first.
  await until(
    tester,
    () => tester
        .stateList<_StoppedPlateState>(find.byType(_StoppedPlate))
        .every((s) => s._plate != null),
    seconds: 20,
  );
  await quietApp(tester);
  // `scroll_to`: a page scrolled to the first text that contains it.
  final scrollTo = spec['scroll_to'] as String?;
  if (scrollTo != null) {
    final anchor = find.descendant(
      of: find.byKey(boundary),
      matching: find.textContaining(scrollTo),
    );
    if (anchor.evaluate().isEmpty) throw StateError('$file: no "$scrollTo"');
    await Scrollable.ensureVisible(tester.element(anchor.first));
    await quietApp(tester);
  }
  await waitOutShake(tester);
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // Where that widget, or the list item holding that text, starts and
  // ends, measured where it was drawn: what `below` and `above` cut at.
  ({double top, double bottom}) edges(Object spec) {
    final within = find.descendant(
      of: find.byKey(boundary),
      matching: spec is YamlMap
          ? find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == spec['widget'],
            )
          : find.textContaining(spec as String),
    );
    if (within.evaluate().isEmpty) throw StateError('$file: no $spec');
    final element = tester.element(within.first);
    final box =
        (spec is YamlMap ? element : listItem(element)).renderObject!
            as RenderBox;
    final top = render.globalToLocal(box.localToGlobal(Offset.zero)).dy;
    return (top: top, bottom: top + box.size.height);
  }

  // `below`: only what is under it (a page's title bar); `above`: only
  // what is over it, less `trim` points (the line between the two).
  final below = spec['below'] as Object?;
  final above = spec['above'] as Object?;
  const ratio = 4.0;
  final whole = await render.toImage(pixelRatio: ratio);
  final top = below == null
      ? 0.0
      : (edges(below).bottom * ratio).roundToDouble();
  final bottom = above == null
      ? whole.height.toDouble()
      : ((edges(above).top - (spec['trim'] as num? ?? 0)) * ratio)
            .roundToDouble();
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(
    whole,
    Rect.fromLTRB(0, top, whole.width.toDouble(), bottom),
    Rect.fromLTRB(0, 0, whole.width.toDouble(), bottom - top),
    Paint()..filterQuality = FilterQuality.none,
  );
  final image = await recorder.endRecording().toImage(
    whole.width,
    (bottom - top).toInt(),
  );
  whole.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File('${Platform.environment['E2E_OUT'] ?? 'test_screenshots'}/$file.png')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
  navigator.pop();
  await quietApp(tester);
}

/// A shot's `regions`, measured: each the smallest widget holding all of
/// its `around` texts or widgets; or the box spanning every widget `cover`
/// names (each of a class, so several cards); or from the top of the list
/// item holding `from` to the bottom of the one holding `to` (`to` is
/// `from` when left out).
Map<String, List<double>> measureRegions(
  WidgetTester tester,
  YamlMap? regions,
) {
  final out = <String, List<double>>{};
  for (final entry in (regions ?? YamlMap()).entries) {
    final spec = entry.value as YamlMap;
    final around = spec['around'] as YamlList?;
    final cover = spec['cover'] as YamlList?;
    List<double> region;
    if (cover != null) {
      final boxes = [
        for (final t in cover)
          for (final e in everyNamed(tester, t as Object))
            screenShare(tester, e),
      ];
      region = [
        boxes.map((b) => b[0]).reduce(math.min),
        boxes.map((b) => b[1]).reduce(math.min),
        boxes.map((b) => b[2]).reduce(math.max),
        boxes.map((b) => b[3]).reduce(math.max),
      ];
    } else if (around != null) {
      region = screenShare(
        tester,
        commonAncestor([for (final t in around) named(tester, t as Object)]),
      );
    } else {
      final from = spec['from'] as String;
      final top = screenShare(tester, listItem(textElement(tester, from)));
      final bottom = screenShare(
        tester,
        listItem(textElement(tester, spec['to'] as String? ?? from)),
      );
      region = [top[0], top[1], bottom[2], bottom[3]];
    }
    // `above`: cut off where that text or widget starts (one drawn over
    // the region, like the workout bar).
    final above = spec['above'] as Object?;
    if (above != null) {
      final cut = screenShare(tester, named(tester, above))[1];
      if (cut > region[1] && cut < region[3]) region[3] = cut;
    }
    out[entry.key as String] = region;
  }
  return out;
}

/// The item of its scrolling list that [text] is in (a section, a month,
/// a block of numbers): the nearest of its ancestors laid out by the list
/// itself, else the nearest that is one of a scrolled column's children.
/// [text] itself when it is in neither.
Element listItem(Element text) {
  Element? item;
  Element? inColumn;
  text.visitAncestorElements((e) {
    if (e.widget is Scrollable) return false;
    final box = e.renderObject;
    if (box is RenderBox && e.renderObject != null) {
      final parent = box.parent;
      if (parent is RenderSliver) {
        item = e;
        return false;
      }
      if (parent is RenderFlex) inColumn = e;
    }
    return true;
  });
  return item ?? inColumn ?? text;
}

/// Tap [f] once it is on show and has stopped moving (a sheet or the
/// menu sliding in would take the tap somewhere else).
Future<void> tapWhenStill(WidgetTester tester, Finder f) async {
  await until(tester, () => showing(f));
  Offset? last;
  for (var i = 0; i < 20; i++) {
    final at = tester.getCenter(f.first);
    if (at == last) break;
    last = at;
    await tester.pump(frame);
  }
  await tester.tap(f.first);
}

/// Either walkthrough, home's or the workout's.
bool isIntro(Widget w) => w is TutorialScreen || w is WorkoutTutorialScreen;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store screenshots', (tester) async {
    final path = Platform.environment['STORE_SCENES'];
    if (path == null || path.isEmpty) return;
    final scenes = loadYaml(File(path).readAsStringSync()) as YamlMap;
    // One account's shots per launch (STORE_ACCOUNT), and of those only
    // the ones named in STORE_SHOTS, if any are.
    final account = Platform.environment['STORE_ACCOUNT'] ?? '';
    final only = (Platform.environment['STORE_SHOTS'] ?? '')
        .split(',')
        .where((x) => x.isNotEmpty)
        .toSet();
    final shots = [
      for (final shot in scenes['shots'] as YamlList)
        if (shot['account'] == account &&
            (only.isEmpty || only.contains(shot['name'])))
          shot as YamlMap,
    ];

    final s = Scenario(binding, tester, 'store');
    await s.run(() async {
      await s.launch();
      String? signedIn;

      BuildContext screen() => tester.element(find.byType(Scaffold).first);

      for (final shot in shots) {
        final name = shot['name'] as String;
        final account = shot['account'] as String;
        final clock = Stopwatch()..start();
        void mark(String what) => debugPrint(
          'E2E> store: $name ${clock.elapsedMilliseconds}ms $what',
        );
        if (account != signedIn) {
          // One account per launch (`make store-shoot` runs one each):
          // signing out of a workout under way is a flow of its own.
          if (signedIn != null) {
            throw StateError('$name: one account per run, not $account too');
          }
          final devLogin = find.text(copy.login.devLogin);
          await until(tester, () => showing(devLogin));
          mark('login page');
          final field = find.widgetWithText(TextField, copy.login.devUsername);
          await tester.enterText(
            showing(field) ? field : find.byType(TextField).first,
            account,
          );
          FocusManager.instance.primaryFocus?.unfocus();
          await quietApp(tester);
          await tester.tap(devLogin);
          // In: the tutorial first (skipped), then Home or the workout.
          // In: Home (or the workout under way). Home opens the intro over
          // itself the first time an account lands there, a moment later,
          // and a workout under way its own.
          final home = find.byIcon(AppIcons.menu);
          final intro = find.byWidgetPredicate(isIntro);
          await until(tester, () => showing(home));
          mark('in');
          await until(tester, () => showing(intro), seconds: 2);
          if (showing(intro)) {
            await tapWhenStill(
              tester,
              find.descendant(
                of: intro,
                matching: find.text(copy.tutorial.skip),
              ),
            );
            await until(tester, () => !showing(intro));
          }
          signedIn = account;
          mark('home');
          // Heart rate "from the watch", over the whole of a live workout.
          await feedHeartRate(tester, sinceMs: 0);
        }

        // Home, then the page pushed over it, as the app's menu opens one:
        // so it has its back arrow.
        final route = shot['route'] as String? ?? '/';
        GoRouter.of(screen()).go('/');
        if (route != '/') {
          await s.quiet();
          unawaited(GoRouter.of(screen()).push(route));
        }
        // The page's transition, then its data.
        await s.quiet();
        switch (shot['open']) {
          case 'workouts':
            // More's sheet of saved workouts, then its pencil: Manage.
            await s.tap(find.text(copy.home.otherChip));
            await s.tap(find.byIcon(AppIcons.edit).first);
          case 'import':
            unawaited(
              Navigator.of(screen()).push(
                MaterialPageRoute<void>(
                  builder: (_) => OtherAppImportScreen(csv: strongExport()),
                ),
              ),
            );
            await s.quiet();
          case 'plates':
            await s.openEdit();
          case 'motivation':
            await s.tap(find.text(copy.motivation.button));
            await s.quiet();
          case null:
            break;
          default:
            throw StateError('$name: no way to open ${shot['open']}');
        }
        // `scroll_to`: the first text that says just that (else the first
        // that contains it), at the top of its list (`align`: 0 the top,
        // 0.5 the middle), then `nudge` points further (less: back up).
        final scrollTo = shot['scroll_to'] as String?;
        if (scrollTo != null) {
          final exact = find.text(scrollTo);
          final within = find.textContaining(scrollTo);
          if (!await until(tester, () => showing(within), seconds: 5)) {
            throw StateError('$name: nothing says "$scrollTo"');
          }
          final anchor = showing(exact) ? exact : within;
          await Scrollable.ensureVisible(
            listItem(tester.element(anchor.first)),
            alignment: (shot['align'] as num?)?.toDouble() ?? 0,
          );
          // A point back by default: the line above the item (sections
          // draw their bottom edge only) is the one it starts at.
          final nudge = (shot['nudge'] as num?)?.toDouble() ?? -1;
          if (nudge != 0) {
            final position = Scrollable.of(
              tester.element(anchor.first),
            ).position;
            position.jumpTo(
              (position.pixels + nudge).clamp(
                position.minScrollExtent,
                position.maxScrollExtent,
              ),
            );
          }
          await s.quiet();
        }
        mark('ready');
        if (showing(find.byWidgetPredicate(isIntro))) {
          throw StateError('$name: the intro is over the shot');
        }
        await waitOutShake(tester);
        final regions = measureRegions(tester, shot['regions'] as YamlMap?);
        await s.shot(
          name,
          file: 'store_$name',
          widths: [
            for (final w in (shot['widths'] as YamlList?) ?? []) w as int,
          ],
        );
        File(
          '${Platform.environment['E2E_OUT'] ?? 'test_screenshots'}/store_$name.json',
        ).writeAsStringSync(jsonEncode(regions));
        final pieces = (shot['pieces'] as YamlMap?) ?? YamlMap();
        for (final piece in pieces.entries) {
          await drawPiece(
            tester,
            screen(),
            'store_${name}__${piece.key}',
            piece.value as YamlMap,
          );
        }
        // Whatever was opened over the screen (a sheet, the import), closed:
        // everything above the router's own pages.
        Navigator.of(
          screen(),
          rootNavigator: true,
        ).popUntil((route) => route.settings is Page);
        await s.quiet();
      }
    });
  });
}
