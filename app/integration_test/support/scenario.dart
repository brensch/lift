// The scenario orchestrator: drives the real app with expressive actions,
// captures a screenshot per step, and records a structured step log (titles,
// notes, and API-state assertions) that scripts/build_e2e_report.py turns into
// an auditable HTML report.
//
// Runs on integration_test's live binding, so real gRPC round-trips and real
// timers resolve naturally — no fake-async workarounds. scripts/run_e2e.sh
// builds every scenario into one Linux binary and runs many at once.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/tutorial/tutorial_seen.dart';
import 'package:schlift/main.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/providers/sound_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/notification_service.dart';
import 'package:schlift/theme/app_theme.dart' show loadFonts;
import 'package:schlift/theme/app_icons.dart';
import 'package:schlift/gen/workout/v1/wearable.pb.dart' show QuickAnswer;
import 'package:schlift/widgets/workout_bar/quick_question.dart';

import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/widgets/body/body_figure_picker.dart';
import 'api.dart';
import 'quiet.dart';

/// The rest-over sound, muted: a headless run has no audio device, and sound
/// is not under test here. The scenario swaps this in after each pump.
class _SilentSoundProvider extends SoundProvider {
  @override
  Future<void> playCurrentSound() async {}

  @override
  Future<void> playPreview(String preset) async {}
}

/// The phone every scenario runs as: a Pixel's app surface, 1080 × 2337 at
/// 420 dpi, its status bar 128 pixels deep, so layouts and screenshots (store
/// slides included) match it.
const _phonePixels = Size(1080, 2337);
const _phonePixelRatio = 2.625;
const _statusBarPixels = 128.0;

/// Where screenshots are written: `E2E_OUT`, else app/test_screenshots.
final _shotsDir = Platform.environment['E2E_OUT'] ?? 'test_screenshots';

/// The app, inside a boundary a screenshot is taken from.
final _app = GlobalKey();

/// Pump the real app at the phone's size, ready to be screenshot.
Future<void> pumpApp(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
) async {
  await binding.setSurfaceSize(_phonePixels / _phonePixelRatio);
  // In the view's own pixels, which on the desktop are not the phone's.
  final statusBar = FakeViewPadding(
    top: _statusBarPixels / _phonePixelRatio * tester.view.devicePixelRatio,
  );
  tester.view
    ..padding = statusBar
    ..viewPadding = statusBar;
  await tester.pumpWidget(
    RepaintBoundary(key: _app, child: const SchliftApp()),
  );
}

/// The app as it is on screen now, written to `<base>.png`; and for each of
/// [widths], drawn again that many pixels wide to `<base>_w<width>.png`.
/// Drawn, not scaled: its text is set at that size, so a small copy (the
/// store's feature graphic) stays sharp.
Future<void> screenshot(String base, {List<int> widths = const []}) async {
  final boundary =
      _app.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  Future<void> write(double pixelRatio, String file) async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$_shotsDir/$file.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }

  await write(_phonePixelRatio, base);
  final logicalWidth = _phonePixels.width / _phonePixelRatio;
  for (final width in widths) {
    await write(width / logicalWidth, '${base}_w$width');
  }
}

class _Step {
  _Step(this.index, this.title, {this.shot, this.note, this.kind = 'ui'});
  final int index;
  final String title;
  final String? shot; // screenshot base name, if any
  final String? note;
  final String kind; // 'ui' | 'api' | 'assert' | 'peer'
}

/// One end-to-end scenario. Construct with the binding + tester + a name, then
/// script it with the actions below; call [report] at the end.
class Scenario {
  Scenario(this.binding, this.tester, this.name) : api = Api.connect();

  final IntegrationTestWidgetsFlutterBinding binding;
  final WidgetTester tester;
  final String name;
  final Api api;

  final List<_Step> _steps = [];
  int _n = 0;

  // ── Lifecycle ──

  /// Pump the real app. It reaches the backend at localhost, on E2E_PORT.
  Future<void> launch() async {
    // Mirror main()'s pre-runApp setup that pumpWidget bypasses: tz + plugin
    // init, without which scheduling a rest notification (on set completion)
    // throws a timezone LateInitializationError. init() asks for nothing, and
    // PermissionsService.load() is deliberately not called, so the
    // permissions screen and its native dialogs never appear.
    await NotificationService.init();
    // As main() does: the faces read before the first frame.
    await loadFonts();
    await pumpApp(binding, tester);
    await quiet();
    _muteRestSound();
  }

  /// Point the workout provider at a sound provider that plays nothing.
  void _muteRestSound() {
    final apps = find.byType(MaterialApp);
    if (apps.evaluate().isEmpty) return;
    Provider.of<WorkoutProvider>(
      tester.element(apps.first),
      listen: false,
    ).setSoundProvider(_SilentSoundProvider());
  }

  /// Re-pump a fresh [SchliftApp] — new providers, new gRPC client — to simulate
  /// a cold restart. Crash recovery should re-fetch server state (e.g. an active
  /// workout) on the way back up.
  Future<void> relaunch() async {
    await tester.pumpWidget(const SizedBox());
    await pumpApp(binding, tester);
    await quiet();
    _muteRestSound();
  }

  // ── Waiting, never sleeping ──
  //
  // Nothing here waits for a while and hopes. An action waits for its
  // target to be there and tappable, then for the app to go quiet: no call
  // into the core or to the server, no page being read, no route moving
  // (Busy, in the app). A check polls for what it expects. A timeout only
  // bounds how long a failure takes to say so.

  /// Pump frames until [ok] holds; fail naming [what] after [seconds].
  Future<void> until(
    FutureOr<bool> Function() ok,
    String what, {
    int seconds = 15,
  }) async {
    final waited = Stopwatch()..start();
    while (!await ok()) {
      if (waited.elapsed.inSeconds >= seconds) {
        throw StateError('waited ${seconds}s for $what');
      }
      await tester.pump(frame);
    }
  }

  /// Whether [ok] comes to hold within [seconds], polled each frame.
  Future<bool> eventually(
    FutureOr<bool> Function() ok, {
    int seconds = 15,
  }) async {
    final waited = Stopwatch()..start();
    while (!await ok()) {
      if (waited.elapsed.inSeconds >= seconds) return false;
      await tester.pump(frame);
    }
    return true;
  }

  /// Until the app has nothing in hand and nothing moving, two frames
  /// running: whatever a tap set off has landed on screen.
  Future<void> quiet({int seconds = 15}) => quietApp(tester, seconds: seconds);

  /// Finish: shut the API channel and emit the step log to stdout, one short
  /// line per step. integration_test delivers EITHER screenshots (onScreenshot)
  /// OR reportData — not both — so the log can't ride the driver channel and app
  /// files are wiped when `flutter drive` uninstalls on teardown. Printing to
  /// the test log is the one channel that always survives: the host parses these
  /// `E2E|` lines out of the drive log (see scripts/build_e2e_report.py).
  Future<void> report() async {
    await api.close();
    // One line per record keeps every line well under any log-truncation limit.
    // ignore: avoid_print
    print('E2E|scenario|$name');
    for (final s in _steps) {
      final rec = <String, dynamic>{
        'index': s.index,
        'title': s.title,
        'kind': s.kind,
        if (s.shot != null) 'shot': s.shot,
        if (s.note != null) 'note': s.note,
      };
      // ignore: avoid_print
      print('E2E|step|${jsonEncode(rec)}');
    }
    // ignore: avoid_print
    print('E2E|end|$name');
  }

  /// Run the scenario [body] with explicit failure capture. On ANY error —
  /// a failed expect, a tap that missed, a timeout — this prints a loud,
  /// self-contained failure block (the error, the last step reached, and every
  /// text on screen at the moment of failure) and saves a FAILURE screenshot,
  /// then rethrows. So a red run says exactly what broke and where, instead of
  /// leaving a wall of framework log to reverse-engineer. Always emits the
  /// report. Scenarios that use run() must NOT also call report() themselves.
  Future<void> run(Future<void> Function() body) async {
    try {
      await body();
    } catch (error) {
      await _captureFailure(error);
      rethrow;
    } finally {
      await report();
    }
  }

  Future<void> _captureFailure(Object error) async {
    final lastStep = _steps.isNotEmpty ? _steps.last.title : '(no steps yet)';
    List<String> onScreen;
    try {
      onScreen = visibleTexts();
    } catch (_) {
      onScreen = const ['<could not read the widget tree>'];
    }
    try {
      final base = '${name}_FAILURE';
      await screenshot(base);
      _steps.add(
        _Step(
          _n,
          'FAILURE: $error',
          shot: '$base.png',
          note: error.toString(),
          kind: 'assert',
        ),
      );
      _n++;
    } catch (_) {
      // Screenshot can fail if the surface is gone; the printed block still lands.
    }
    // A loud, greppable block on the one channel that survives teardown (stdout).
    void say(String line) => debugPrint(line); // ignore: avoid_print
    say('');
    say('════════════════ SCENARIO FAILED: $name ════════════════');
    say('LAST STEP OK : $lastStep');
    say('ERROR        : $error');
    say(
      'ON SCREEN NOW: ${onScreen.isEmpty ? '(nothing)' : onScreen.join(' | ')}',
    );
    say('════════════════════════════════════════════════════════');
    say('');
    // Machine-readable twin for the host report builder.
    // ignore: avoid_print
    print(
      'E2E|failure|${jsonEncode({'scenario': name, 'lastStep': lastStep, 'error': error.toString(), 'onScreen': onScreen})}',
    );
  }

  /// Every non-empty text string currently in the widget tree — the ground truth
  /// for "what screen am I actually on" when an expectation fails.
  List<String> visibleTexts() {
    final out = <String>[];
    for (final element in find.byType(Text).evaluate()) {
      final widget = element.widget;
      if (widget is Text) {
        final text = widget.data ?? widget.textSpan?.toPlainText();
        if (text != null && text.trim().isNotEmpty) out.add(text.trim());
      }
    }
    return out;
  }

  /// Wait for [text] and throw an explicit error if it never appears. Prefer
  /// this over `expect(isVisible(...), isTrue)` at scenario gates: paired with
  /// run(), a miss reports what text WAS on screen instead of a bare `false`.
  Future<void> mustSee(String text, {int seconds = 8}) =>
      until(() => isVisible(text), '"$text" on screen', seconds: seconds);

  // ── Capture ──

  /// Screenshot the current screen and record a report step. Pumps a couple of
  /// frames first so the captured surface reflects the very latest state (e.g. a
  /// banner that just appeared via an async poll), not a frame behind.
  /// [file] names the PNG (without .png) instead of the scenario's name and
  /// the step's number.
  /// [widths]: also drawn at these pixel widths (see [screenshot]).
  Future<void> shot(
    String title, {
    String? note,
    String? file,
    List<int> widths = const [],
  }) async {
    await quiet();
    final base = file ?? '${name}_${_n.toString().padLeft(2, '0')}';
    _progress('shot $base: $title');
    await screenshot(base, widths: widths);
    _steps.add(_Step(_n, title, shot: '$base.png', note: note, kind: 'ui'));
    _n++;
  }

  /// Record a note / API-state checkpoint (no screenshot).
  void note(String title, {String? detail, String kind = 'api'}) {
    _steps.add(_Step(_n, title, note: detail, kind: kind));
    _n++;
  }

  // ── Interactions ──

  /// Scroll [f] into view if it lives in a scrollable. Login/onboarding/home are
  /// all scroll views, so a target below the fold would otherwise fail its
  /// hit-test (tapping empty space). Harmless when there's nothing to scroll.
  Future<void> _reveal(Finder f) async {
    try {
      await tester.ensureVisible(f.first);
      await tester.pump();
    } catch (_) {
      // Not inside a Scrollable (or already visible) — ensureVisible throws; fine.
    }
  }

  /// One line in the log per action, so it says how far a scenario got even
  /// when the app dies before the step log is printed.
  void _progress(String what) => debugPrint(
    'E2E> ${(_clock.elapsedMilliseconds / 1000).toStringAsFixed(1)}s $name: $what',
  );

  /// Since the scenario began: each progress line says when it came.
  final Stopwatch _clock = Stopwatch()..start();

  Future<void> tap(Finder f, {String? shot}) async {
    // Said once, up front: a finder printed later lists what it last
    // found, and an element the app has since rebuilt can't be printed.
    final what = f.describeMatch(Plurality.one);
    _progress('tap $what');
    await until(() => f.evaluate().isNotEmpty, 'something to tap: $what');
    await quiet();
    await _reveal(f);
    await until(
      () => f.hitTestable().evaluate().isNotEmpty,
      'a tappable $what',
      seconds: 5,
    );
    await tester.tap(f.hitTestable().first);
    await quiet();
    if (shot != null) await this.shot(shot);
  }

  Future<void> tapText(String label, {String? shot}) =>
      tap(find.text(label), shot: shot);

  Future<void> typeInto(Finder field, String text) async {
    expect(field, findsWidgets, reason: 'no field: $field');
    await _reveal(field);
    await tester.tap(field.first);
    await tester.enterText(field.first, text);
    // Drop the soft keyboard before we move on — left up, it covers the button
    // below the field (e.g. Dev Login), and the next tap silently misses.
    FocusManager.instance.primaryFocus?.unfocus();
    await quiet();
  }

  void expectVisible(String text) => expect(
    find.text(text),
    findsWidgets,
    reason: 'expected "$text" on screen',
  );

  bool isVisible(String text) => find.text(text).evaluate().isNotEmpty;

  /// The header's multiplayer badge reads [people]: that many in the
  /// session, you included. No badge when you're alone or not in one.
  bool showsSessionOf(int people) => find
      .descendant(of: find.byType(Badge), matching: find.text('$people'))
      .evaluate()
      .isNotEmpty;

  /// Poll until the badge reads [people] (it arrives on the Sync stream).
  Future<bool> waitForSessionOf(int people, {int seconds = 15}) =>
      eventually(() => showsSessionOf(people), seconds: seconds);

  /// The header's multiplayer button carries no count: nobody else is in
  /// a session with you.
  bool get showsSolo => find
      .descendant(of: find.byType(Badge), matching: find.byType(Text))
      .evaluate()
      .isEmpty;

  /// Poll until the badge's count is gone (the leave arrives on the Sync
  /// stream).
  Future<bool> waitForSolo({int seconds = 15}) =>
      eventually(() => showsSolo, seconds: seconds);

  /// Open the menu. It lives on home (and the live workout) only: from a
  /// page pushed over it, go back until home is on show.
  Future<void> openMenu() async {
    for (
      var i = 0;
      i < 5 && find.byIcon(AppIcons.menu).evaluate().isEmpty;
      i++
    ) {
      await tap(find.byIcon(AppIcons.back));
    }
    await tap(find.byIcon(AppIcons.menu));
  }

  /// Log out from the open menu: the corner button, then its prompt.
  Future<void> logout() async {
    await tap(find.byTooltip(copy.menu.logout));
    await tap(find.widgetWithText(FilledButton, copy.menu.logout));
  }

  /// Open the live workout's Heart page, from its box over the status box.
  Future<void> openHeart() => tap(heartBox);

  /// Open the edit sheet of the exercise in hand, from the workout (back
  /// to it first from a page pushed over it).
  Future<void> openEdit() async {
    final edit = find.byTooltip(copy.workoutPage.weightAndReps);
    for (var i = 0; i < 3 && edit.evaluate().isEmpty; i++) {
      await tap(find.byIcon(AppIcons.back));
    }
    await tap(edit.first);
  }

  /// The Heart box: on show only while a workout is live.
  Finder get heartBox => find.byTooltip(copy.workoutPage.tabHeart);

  /// Open the multiplayer sheet from the top row (home or the workout).
  Future<void> openMultiplayer() => tap(find.byTooltip(copy.menu.multiplayer));

  /// Poll until [finder] finds something.
  Future<bool> waitFor(Finder finder, {int seconds = 8}) =>
      eventually(() => finder.evaluate().isNotEmpty, seconds: seconds);

  /// Poll until [text] appears (backend round-trips resolve asynchronously).
  Future<bool> waitForText(String text, {int seconds = 8}) =>
      eventually(() => isVisible(text), seconds: seconds);

  /// Poll until a text containing [text] appears.
  Future<bool> waitForTextContaining(String text, {int seconds = 8}) =>
      eventually(
        () => find.textContaining(text).evaluate().isNotEmpty,
        seconds: seconds,
      );

  /// Dev-login (test-auth) as [username] via the login screen's dev field. A
  /// brand-new account lands on onboarding; a returning one on home (or
  /// straight into its live workout).
  Future<void> devLogin(String username) async {
    // Every scenario starts on a fresh home directory: signed out.
    await mustSee(copy.login.devLogin, seconds: 15);
    final field = find.widgetWithText(TextField, copy.login.devUsername);
    final target = field.evaluate().isNotEmpty ? field : find.byType(TextField);
    await typeInto(target, username);
    await tapText(copy.login.devLogin);
    // In: onboarding for a new account, home (or its tutorial, or its live
    // workout) for one that has been here.
    await until(
      () =>
          isVisible(copy.onboarding.marker.title) ||
          isVisible(homeStart) ||
          isVisible(copy.tutorial.skip) ||
          setOffered,
      'the app past the login',
    );
    // The workout's own walkthrough isn't under test: seen already.
    final userId = Provider.of<AuthProvider>(
      tester.element(find.byType(MaterialApp).first),
      listen: false,
    ).userId;
    if (userId != null) {
      await TutorialSeen.checkAndMark(userId, tutorial: Tutorial.workout);
    }
  }

  /// Sign the app in as [username], already set up: the account is
  /// onboarded through the API (onboarding's defaults) and its walkthrough
  /// marked seen on this device, so the app lands on home. Scenarios that
  /// aren't testing onboarding start here; walking it takes a dozen taps.
  Future<void> signIn(String username) async {
    final peer = await api.login(username);
    await peer.onboard();
    await TutorialSeen.checkAndMark(peer.userId);
    await TutorialSeen.checkAndMark(peer.userId, tutorial: Tutorial.workout);
    await devLogin(username);
    await mustSee(homeStart, seconds: 15);
  }

  /// Setup's body, its slider all the way to F (0) or M (1).
  Future<void> pickBody(double mix) async {
    final slider = tester.getRect(
      find.descendant(
        of: find.byType(BodySlider),
        matching: find.byType(Slider),
      ),
    );
    await tester.tapAt(
      Offset(mix == 0 ? slider.left + 2 : slider.right - 2, slider.center.dy),
    );
    await quiet();
  }

  /// Walk the whole onboarding flow (marker → unit → body → bodyweight → bot →
  /// templates) accepting the defaults — the library's default templates
  /// (StrongLifts A and B) come pre-ticked — skip the first-run tutorial and
  /// land on the home screen with START showing. Used by scenarios that need a
  /// set-up user but aren't testing onboarding itself. A no-op for a
  /// returning user, who is routed past onboarding.
  Future<void> completeOnboarding() async {
    if (!isVisible(copy.onboarding.marker.title)) {
      await skipTutorial();
      return; // already past onboarding (e.g. a returning user)
    }
    await tapText(copy.onboarding.next); // marker → unit
    await mustSee(copy.onboarding.unit.title, seconds: 6);
    await tapText(copy.onboarding.next); // unit → body
    await mustSee(copy.onboarding.figure.title, seconds: 6);
    await pickBody(1);
    await tapText(copy.onboarding.next); // body → bodyweight
    await mustSee(copy.onboarding.weight.field, seconds: 6);
    await tapText(copy.onboarding.next); // bodyweight → bot
    await mustSee(copy.onboarding.bot.title, seconds: 6);
    await tapText(copy.onboarding.bot.skip); // bot → templates
    await mustSee(copy.onboarding.templates.title, seconds: 6);
    await mustSee(defaultTemplateName, seconds: 10); // the library has loaded
    await tapText(copy.onboarding.templates.finish); // commit the defaults
    await skipTutorial();
    await mustSee(homeStart, seconds: 15);
  }

  /// One of the library templates ticked by default (templates/library.yaml):
  /// Squat, Barbell Row, Bench Press. StrongLifts B (Squat, Overhead Press,
  /// Deadlift) is the other; home suggests whichever covers more unworked
  /// muscle, so a scenario that seeds history should seed all five lifts.
  static const defaultTemplateName = 'StrongLifts A';

  /// Every lift the default templates can prescribe.
  static const defaultTemplateLifts = [
    'squat',
    'barbell_row',
    'bench_press',
    'overhead_press',
    'deadlift',
  ];

  /// The home card's start button.
  static const homeStart = 'Start';

  /// The first arrival at home shows the walkthrough once per account; it is
  /// not under test here, so dismiss it.
  Future<void> skipTutorial() async {
    await quiet();
    if (isVisible(copy.tutorial.skip)) await tapText(copy.tutorial.skip);
  }

  /// The app's workout state, read straight from its provider.
  WorkoutProvider get workout => Provider.of<WorkoutProvider>(
    tester.element(find.byType(MaterialApp).first),
    listen: false,
  );

  /// A set's circle on the workout page.
  Finder circleFor(String setId) => find.byKey(ValueKey('set-circle-$setId'));

  /// The set whose circle is up next, when one can be started now.
  ProposedSet? get nextSet => workout.doneTargetSet;

  /// Whether a set is ready to lift: the workout has one up next. Its
  /// circle may be further down the list (`revealNextSet`).
  bool get setOffered => nextSet != null;

  /// Scroll the workout list until the next set's circle is built and on
  /// screen: the list builds lazily, so a lift further down has no circle
  /// to find until it scrolls in.
  Future<void> revealNextSet() async {
    final set = nextSet;
    if (set == null) return;
    final circle = circleFor(set.id);
    if (circle.evaluate().isNotEmpty) return _reveal(circle);
    await tester.scrollUntilVisible(
      circle,
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 30,
    );
    await quiet();
  }

  /// From home, start the expanded template's workout (the suggestion by
  /// default) and wait for its first circle: a calibration rung, a warmup
  /// or a working set.
  Future<void> startWorkoutFromHome() async {
    await mustSee(homeStart, seconds: 10);
    await tapText(homeStart);
    await until(() => setOffered, 'a set circle after Start');
  }

  /// Every working set of the live workout done at its target through the
  /// app's own account — a fast-forward past tapping each circle. Full
  /// calibration rungs climb until the sixth settles the working sets.
  Future<int> completeAllWorkingSetsInApp() async {
    var done = 0;
    for (var i = 0; i < 50; i++) {
      final pending = workout.proposedSets.where(
        (p) => !p.warmup && !p.cancelled && !workout.isSetDone(p.id),
      );
      if (pending.isEmpty) break;
      final set = pending.first;
      await tester.runAsync(() async {
        await workout.completeSet(set.id, set.targetReps, set.targetWeight);
        // A full calibration rung asks how it went before anything
        // follows: Hard ends the ramp and the working sets come next.
        if (workout.questionSetId == set.id) {
          await workout.answerQuick(set.id, QuickAnswer.QUICK_ANSWER_HARD);
        }
      });
      done++;
    }
    await quiet();
    return done;
  }

  /// Start a workout of [lifts] through the app's own account, each lift
  /// at its weight (an override, so it skips the calibration ramp).
  Future<void> startWorkoutInApp(
    String name,
    List<MapEntry<String, double>> lifts, {
    int sets = 5,
    int reps = 5,
  }) async {
    await tester.runAsync(() async {
      for (final lift in lifts) {
        await workout.setOverride(
          exercise: lift.key,
          weightLb: lift.value,
          reps: reps,
          sets: sets,
        );
      }
      await workout.startWorkout(
        name,
        exercises: [for (final lift in lifts) lift.key],
      );
    });
    await quiet();
  }

  /// Every working set of the live workout done, then the workout ended,
  /// through the app's own account.
  Future<void> finishWorkoutInApp() async {
    await completeAllWorkingSetsInApp();
    await tester.runAsync(() async {
      await workout.endWorkout(fireEndedCallback: false);
      // Its summary left: home, moved on.
      await workout.dismissEndedWorkout();
    });
    await quiet();
  }

  /// A whole session through the app's own account, for history: [lifts]
  /// at their weights, every working set done, ended.
  Future<void> doWorkoutInApp(
    String name,
    List<MapEntry<String, double>> lifts, {
    int sets = 5,
    int reps = 5,
  }) async {
    await startWorkoutInApp(name, lifts, sets: sets, reps: reps);
    await finishWorkoutInApp();
  }

  /// The app's sync stream, read straight from its provider.
  AccountSync get accountSync => Provider.of<AccountSync>(
    tester.element(find.byType(MaterialApp).first),
    listen: false,
  );

  /// The app's workout under way, as the app holds it: the server holds a
  /// workout's events until it ends, so until then the app's own core is
  /// where it is. Null when none is under way.
  Future<GetWorkoutResponse?> appWorkoutDetail() async {
    final core = await accountSync.ready;
    final active = await core.call(
      'GetActiveWorkout',
      GetActiveWorkoutRequest(),
      GetActiveWorkoutResponse.fromBuffer,
    );
    if (!active.hasWorkout()) return null;
    return core.call(
      'GetWorkout',
      GetWorkoutRequest(workoutId: active.workout.id),
      GetWorkoutResponse.fromBuffer,
    );
  }

  /// Wait until the app's copy of the account holds everything the server
  /// does — after [peer], signed in as the app's own user, seeded history
  /// for it. The server streams it to the app as it is placed, and the app
  /// reloads. Until then a screen can show the account mid-seed.
  Future<void> waitForAppToCatchUp(Peer peer, {int seconds = 30}) async {
    final head = await peer.serverSeq();
    await until(
      () async {
        final core = accountSync.core;
        return (core == null ? 0 : await core.confirmed()) >= head;
      },
      'the app to catch up to the server (seq $head)',
      seconds: seconds,
    );
    // The reload that follows: it reads the core.
    await quiet();
  }

  /// A first-ever exercise asks where its ramp starts: test me from the
  /// planned weight, and the calibration sets find it.
  Future<void> testMeIfAsked() async {
    final button = find.textContaining(testMe);
    if (button.evaluate().isEmpty) return;
    await tap(button);
  }

  /// The first-time dialog's one button, up to the weight it names.
  static String get testMe =>
      copy.workout.firstTimeTest.split('{weight}').first;

  /// The banner's question after a set that asks how it went (a full
  /// calibration rung): Easy, Hard or Fail in place of weight × reps.
  bool get questionShowing => find.byType(QuickQuestion).evaluate().isNotEmpty;

  /// Wait for the question on [setId] when the core has opened one.
  Future<bool> _waitForQuestion(String setId, {int seconds = 6}) async {
    await eventually(
      () => questionShowing || workout.questionSetId != setId,
      seconds: seconds,
    );
    return questionShowing;
  }

  /// The answer's button label.
  static String answerLabel(QuickAnswer answer) => switch (answer) {
    QuickAnswer.QUICK_ANSWER_EASY => copy.workout.quickEasy,
    QuickAnswer.QUICK_ANSWER_PERFECT => copy.workout.quickPerfect,
    _ => copy.workout.quickHard,
  };

  /// Lift the next set on its circle: tap to start it, tap again when it is
  /// done, then once more per [missed] rep. A calibration rung done in full
  /// asks how it went in the banner; with every rep it is answered
  /// [rungAnswer] (Hard by default: the ramp ends and the working sets
  /// follow); a missed rep is tapped off its circle, which closes it.
  Future<void> liftSet({
    int missed = 0,
    QuickAnswer rungAnswer = QuickAnswer.QUICK_ANSWER_HARD,
    Future<void> Function()? whileLifting,
    Duration liftFor = const Duration(seconds: 30),
  }) async {
    await eventually(() => setOffered);
    final set = nextSet;
    expect(set, isNotNull, reason: 'no set to lift');
    await revealNextSet();
    await tap(circleFor(set!.id));
    await testMeIfAsked();
    expect(
      workout.workout?.liftingSetId,
      set.id,
      reason: 'the first tap starts the set',
    );
    if (whileLifting != null) await whileLifting();
    // The set takes as long as one does, on the app's clock: no one waits.
    Clock.advance(liftFor);
    await tap(circleFor(set.id));
    final asked = set.calibration && await _waitForQuestion(set.id);
    if (asked && missed == 0) {
      await tap(find.text(answerLabel(rungAnswer)));
      return;
    }
    for (var i = 0; i < missed; i++) {
      await tap(circleFor(set.id));
    }
  }

  /// End the live workout through the save page and wait for the summary.
  /// "End workout" is the quiet link under the exercise list and, once
  /// every set is done, the bar's big button; either opens the page.
  /// Changed on the way, Save asks about the programme first: [match] is the
  /// answer.
  Future<void> endWorkoutAndWaitForSummary({bool match = false}) async {
    await tapText(copy.workout.endWorkout);
    await mustSee(copy.saveWorkout.title, seconds: 6);
    await rateWorkout();
    await tap(find.text(copy.saveWorkout.save).last);
    final asked = find.text(copy.matchProgram.yes);
    await until(
      () => asked.evaluate().isNotEmpty || isVisible(copy.summary.duration),
      'the summary, or the programme asked about',
    );
    if (asked.evaluate().isNotEmpty) {
      await shot('The programme, to match');
      await tap(match ? asked : find.text(copy.matchProgram.no));
    }
    // The summary's first section.
    await mustSee(copy.summary.duration, seconds: 15);
  }

  /// Pick a rating on the save page: Save waits for one.
  Future<void> rateWorkout() async {
    await tap(find.text(copy.saveWorkout.rating3).last);
  }
}
