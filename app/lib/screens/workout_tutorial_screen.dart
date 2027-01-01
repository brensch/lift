/// The walkthrough of the workout page: the real page, bar and all, on a
/// pretend workout in a sandbox. One thing at a time is lit up and explained,
/// and most steps wait for the thing itself to be done: the set tapped, the
/// clock opened, the note submitted. Nothing but what a step asks for can be
/// touched. Its words are `workout_tutorial` in app/copy.yaml. Shown the
/// first time an account opens a workout, and again from Settings.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../logic/clock.dart';
import '../logic/weight_units.dart';
import '../providers/auth_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/local_core.dart';
import '../services/multiplayer_service.dart';
import '../services/page_tracker.dart';
import '../services/workout_service.dart';
import '../theme/theme_spec.dart';
import '../tutorial/sandbox_pages.dart';
import '../tutorial/tutorial_card.dart';
import '../tutorial/tutorial_seen.dart';
import '../tutorial/tutorial_target.dart';
import '../tutorial/workout_labels.dart';
import '../tutorial/workout_tutorial_account.dart';
import '../widgets/main_layout.dart';
import '../widgets/workout_bar/workout_bar_frame.dart';
import 'workout_tab.dart';

/// Show the walkthrough over the workout just opened, unless this account has
/// had it on this device ([TutorialSeen], as home's is). Someone who was
/// lifting here before there was one gets it too.
Future<void> maybeShowWorkoutTutorial(BuildContext context) async {
  final userId = context.read<AuthProvider?>()?.userId;
  if (userId == null || userId.isEmpty) return;
  if (await TutorialSeen.checkAndMark(userId, tutorial: Tutorial.workout)) {
    return;
  }
  if (context.mounted) await openWorkoutTutorial(context);
}

/// Open the walkthrough, its pretend workout already under way.
Future<void> openWorkoutTutorial(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  final own = context.read<WorkoutProvider?>();
  final WorkoutTutorialSandbox sandbox;
  try {
    sandbox = await buildWorkoutTutorial(settings);
  } catch (e) {
    // Better the workout they came for than an error about a lesson.
    AppLogger.instance.warn('Tutorial', 'workout tutorial not built', error: e);
    await own?.reloadExercises();
    return;
  }
  if (!context.mounted) {
    sandbox.workouts.dispose();
    unawaited(sandbox.core.close());
    await own?.reloadExercises();
    return;
  }
  // The real workout's bar steps aside for the sandbox's own.
  workoutBarAway.value = true;
  try {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'workout_tutorial'),
        builder: (_) => WorkoutTutorialScreen(sandbox: sandbox),
      ),
    );
  } finally {
    workoutBarAway.value = false;
  }
  await own?.reloadExercises();
}

/// The pretend workout and what runs it.
typedef WorkoutTutorialSandbox = ({LocalCore core, WorkoutProvider workouts});

Future<WorkoutTutorialSandbox> buildWorkoutTutorial(
  SettingsProvider settings,
) async {
  final core = await createWorkoutTutorialAccount(settings.weightUnit);
  final workouts = WorkoutProvider(
    WorkoutServiceWrapper(FixedCore(core)),
    settings,
    sandbox: true,
  );
  // A set just done waits to have its reps tapped off: slowly, and never
  // running out on someone still reading.
  workouts.doneHold = (window: const Duration(seconds: 10), stopsAt: 0.12);
  await workouts.loadActiveWorkout('workout-tutorial');
  return (core: core, workouts: workouts);
}

/// One thing explained.
class _Step {
  /// What it is about: what is lit, and what the card sits beside.
  final List<String> targets;

  final String body;

  /// Goes on, for a step that is only read.
  final String? button;

  /// Or what goes on by being done: what can be touched, and whether it has
  /// been.
  final String? tap;
  final bool Function()? done;

  /// As the step begins.
  final VoidCallback? begin;

  const _Step(
    this.targets,
    this.body, {
    this.button,
    this.tap,
    this.done,
    this.begin,
  });
}

class WorkoutTutorialScreen extends StatefulWidget {
  final WorkoutTutorialSandbox sandbox;

  const WorkoutTutorialScreen({super.key, required this.sandbox});

  @override
  State<WorkoutTutorialScreen> createState() => _WorkoutTutorialScreenState();
}

class _WorkoutTutorialScreenState extends State<WorkoutTutorialScreen>
    with SingleTickerProviderStateMixin {
  final _registry = TutorialRegistry();
  final _navigator = GlobalKey<NavigatorState>();
  final _stage = GlobalKey();
  final _card = GlobalKey();
  late final _pages = _PageWatch(_check);
  late final _multiplayer = MultiplayerProvider(
    MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
  );

  /// Ticks every frame: the holes stay on what they show as it moves.
  late final AnimationController _frames = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  WorkoutProvider get _wp => widget.sandbox.workouts;

  int _at = 0;

  /// On the way to a step: nothing can be touched, and no card shows.
  bool _moving = true;

  /// The card's side and height, settled once a step.
  bool _below = true;
  double _needed = TutorialCard.usual;

  /// Where what is lit up is this frame: the step's own, all of it, and what
  /// lets touches through.
  Rect? _target;
  List<RRect> _holes = const [];
  Rect? _through;

  /// The first page has its parts named on it, and where they are.
  final _labelled = ValueNotifier<bool>(true);
  Map<String, Rect> _labelsAt = const {};
  late final _labels = WorkoutLabelTargets(
    lift: 'deadlift',
    doneSets: [
      for (final s in _wp.proposedSets)
        if (s.warmup) s.id,
    ],
  );

  /// The squat's first working set: the one lifted here.
  late final String _setId = _wp.doneTargetSet!.id;

  int? get _reps => _wp.completedSets
      .where((c) => c.proposedSetId == _setId && c.endedAtMs > 0)
      .firstOrNull
      ?.actualReps;

  bool get _hasTimers => _wp.timers.of(_wp.workout!.id).isNotEmpty;

  void _home() => _navigator.currentState?.popUntil((r) => r.isFirst);

  /// The rest under way over now, so the yapping starts from nothing.
  void _restOver() {
    final ended = _wp.lastDoneSet?.endedAtMs.toInt();
    if (ended == null) return;
    final rested = (Clock.nowMs() - ended) ~/ 1000;
    if (rested < _wp.restNowSeconds) unawaited(_wp.setRestNow(rested));
  }

  late final List<_Step> _steps = _script(copy.workoutTutorial);

  List<_Step> _script(CopyWorkoutTutorial c) => [
    _Step(const ['workout_lifts'], c.today, button: c.todayButton),
    _Step(
      const ['workout_status'],
      c.start.replaceAll(
        '{weight}',
        formatWeight(_wp.proposedSetById(_setId)!.targetWeight, _wp.weightUnit),
      ),
      tap: 'workout_circle',
      begin: () => _labelled.value = false,
      done: () => _wp.workout!.liftingSetId == _setId,
    ),
    _Step(
      const ['workout_status'],
      c.finish,
      tap: 'workout_circle',
      done: () => _reps != null,
    ),
    _Step(
      const ['workout_status'],
      c.missed,
      tap: 'workout_circle',
      done: () => (_reps ?? 5) <= 4,
    ),
    // The same set, in the list.
    _Step(
      ['workout_set_$_setId'],
      c.missedAgain,
      tap: 'workout_set_$_setId',
      done: () => (_reps ?? 5) <= 3,
    ),
    _Step(
      const ['workout_clock_button'],
      c.clock,
      tap: 'workout_clock_button',
      begin: _wp.releaseDone,
      done: () => _pages.top == '/workout/clock',
    ),
    _Step(const ['clock_breakdown'], c.clocks, button: c.clocksButton),
    _Step(
      const ['clock_add_stopwatch'],
      c.stopwatch,
      tap: 'clock_add_stopwatch',
      done: () => _hasTimers,
    ),
    _Step(
      const ['timer_row'],
      c.delete,
      tap: 'timer_delete',
      done: () => !_hasTimers,
    ),
    _Step(
      const ['workout_note'],
      c.note,
      tap: 'workout_note',
      begin: _home,
      done: () => _pages.top == '/workout/note',
    ),
    _Step(
      const ['note_page'],
      c.submit,
      tap: 'note_submit',
      done: () => _wp.workout!.notes.isNotEmpty,
    ),
    _Step(
      const ['workout_log_button'],
      c.log,
      tap: 'workout_log_button',
      done: () => _pages.top == '/workout/log',
    ),
    _Step(const ['log_list'], c.logged, button: c.loggedButton),
    _Step(
      const ['workout_motivation'],
      c.motivation,
      begin: _home,
      button: c.motivationButton,
    ),
    _Step(
      const ['workout_multiplayer'],
      c.multiplayer,
      button: c.multiplayerButton,
    ),
    _Step(
      const ['workout_status'],
      c.yapping,
      begin: _restOver,
      button: c.yappingButton,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _frames.addListener(_follow);
    _wp.addListener(_check);
    _wp.timers.roster.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(0));
  }

  @override
  void dispose() {
    _frames.dispose();
    _wp.removeListener(_check);
    _wp.timers.roster.removeListener(_check);
    _wp.dispose();
    unawaited(widget.sandbox.core.close());
    _multiplayer.dispose();
    _registry.dispose();
    _labelled.dispose();
    super.dispose();
  }

  /// What the step waits for may have been done: on to the next.
  void _check() {
    if (!mounted || _moving) return;
    if (_steps[_at].done?.call() ?? false) unawaited(_go(_at + 1));
  }

  void _leave() => Navigator.pop(context);

  void _next() {
    if (_moving) return;
    if (_at == _steps.length - 1) {
      _leave();
    } else {
      unawaited(_go(_at + 1));
    }
  }

  /// To step [index]: what it is about is waited for (a page sliding in),
  /// scrolled to, and the card measured before it shows, so it comes up
  /// once, where it stays.
  Future<void> _go(int index) async {
    if (!mounted) return;
    final step = _steps[index];
    PageTracker.instance.enter(
      'workout_tutorial/${(index + 1).toString().padLeft(2, '0')}'
      '-${step.targets.first}',
    );
    setState(() => _moving = true);
    step.begin?.call();
    while (!step.targets.every(_settled)) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final first = _registry.contextFor(step.targets.first);
    if (first != null && first.mounted) {
      // Near the top, so the card has room under it; one taller than its
      // page from its start.
      final view = Scrollable.maybeOf(first)?.context.size?.height;
      final tall = view != null && (first.size?.height ?? 0) > view;
      await Scrollable.ensureVisible(
        first,
        alignment: tall ? 0 : 0.1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
    if (!mounted) return;
    setState(() {
      _at = index;
      _needed = TutorialCard.usual;
    });
    _follow();
    // Laid out, unseen, to say how tall it is.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final height = _card.currentContext?.size?.height ?? 0;
    final stage = _stage.currentContext?.size ?? Size.zero;
    setState(() {
      _needed = height + TutorialCard.arrow;
      _below =
          _target == null ||
          TutorialCard.fitsBelow(
            _target!,
            Offset.zero & stage,
            MediaQuery.paddingOf(context),
            needed: _needed,
          );
      _moving = false;
    });
    // Done already, in a quick double tap.
    _check();
  }

  /// [id] is on the page on show, and that page has stopped moving.
  bool _settled(String id) {
    if (_registry.contextFor(id) == null || _pages.closing) return false;
    final route = _registry.routeFor(id);
    return route == null ||
        route.isCurrent &&
            (route.animation?.isCompleted ?? true) &&
            (route.secondaryAnimation?.isDismissed ?? true);
  }

  /// Where [id] is on the stage, what has scrolled out of sight left out;
  /// null when none of it is to be seen.
  Rect? _rectOf(String id) {
    final context = _registry.contextFor(id);
    final stage = _stage.currentContext?.findRenderObject();
    if (context == null || stage == null) return null;
    if (!(_registry.routeFor(id)?.isCurrent ?? true)) return null;
    Rect? on(BuildContext context) {
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return null;
      return MatrixUtils.transformRect(
        box.getTransformTo(stage),
        Offset.zero & box.size,
      );
    }

    var rect = on(context);
    var scroll = context.findAncestorStateOfType<ScrollableState>();
    while (rect != null && scroll != null) {
      final view = on(scroll.context);
      if (view != null) rect = rect.intersect(view);
      scroll = scroll.context.findAncestorStateOfType<ScrollableState>();
    }
    if (rect == null || rect.width <= 0 || rect.height <= 0) return null;
    return rect.inflate(_registry.growFor(id));
  }

  /// Each frame: where everything lit up is now.
  void _follow() {
    if (!mounted) return;
    final step = _steps[_at];
    final own = [for (final id in step.targets) (id, _rectOf(id))];
    final holes = [
      for (final (id, rect) in own)
        if (rect != null) _registry.radiusFor(id).toRRect(rect),
    ];
    Rect? target;
    for (final (_, rect) in own) {
      if (rect == null) continue;
      target = target?.expandToInclude(rect) ?? rect;
    }
    final through = step.tap == null ? null : _rectOf(step.tap!);
    final labels = {
      if (_labelled.value)
        for (final id in _labels.all) id: ?_rectOf(id),
    };
    if (mapEquals(labels, _labelsAt) &&
        target == _target &&
        through == _through &&
        holes.length == _holes.length &&
        Iterable<int>.generate(
          min(holes.length, _holes.length),
        ).every((i) => holes[i] == _holes[i])) {
      return;
    }
    setState(() {
      _target = target;
      _holes = holes;
      _through = through;
      _labelsAt = labels;
    });
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_at];
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<WorkoutProvider>.value(value: _wp),
        ChangeNotifierProvider<MultiplayerProvider>.value(value: _multiplayer),
      ],
      child: TutorialScope(
        registry: _registry,
        child: SandboxPages(
          navigator: _navigator,
          note: copy.workoutTutorial.noteText,
          labelled: _labelled,
          // The system's back button leaves: a step can't be undone.
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && mounted) _leave();
            },
            child: LayoutBuilder(
              key: _stage,
              builder: (context, constraints) => Stack(
                fit: StackFit.expand,
                children: [
                  WorkoutBarFrame(
                    child: Navigator(
                      key: _navigator,
                      observers: [_pages],
                      onGenerateRoute: (settings) => MaterialPageRoute<void>(
                        settings: settings,
                        builder: (_) => const MainLayout(child: WorkoutTab()),
                      ),
                    ),
                  ),
                  CustomPaint(
                    painter: SpotlightPainter(
                      scrim: context.tokens.scrim,
                      holes: _holes,
                      through: [
                        if (_through case final through? when !_moving) through,
                      ],
                    ),
                  ),
                  if (_labelsAt.isNotEmpty)
                    Positioned.fill(
                      child: WorkoutLabels(targets: _labels, at: _labelsAt),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: _moving,
                      child: AnimatedOpacity(
                        opacity: _moving ? 0 : 1,
                        duration: Duration(milliseconds: _moving ? 0 : 150),
                        child: Stack(
                          children: [
                            TutorialCard(
                              cardKey: _card,
                              body: step.body,
                              target: _target,
                              bounds: Offset.zero & constraints.biggest,
                              below: _below,
                              needed: _needed,
                              onSkip: _at == _steps.length - 1 ? null : _leave,
                              buttons: [
                                if (step.button case final label?)
                                  FilledButton(
                                    onPressed: _next,
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The name of the sandbox's page on top, [changed] told as it changes.
class _PageWatch extends NavigatorObserver {
  final VoidCallback changed;

  _PageWatch(this.changed);

  String? top;

  /// The page last closed, which may still be sliding away.
  Route<dynamic>? _closed;

  bool get closing => switch (_closed) {
    final ModalRoute<dynamic> route => !(route.animation?.isDismissed ?? true),
    _ => false,
  };

  void _on(Route<dynamic>? route) {
    top = route?.settings.name;
    changed();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _on(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _closed = route;
    _on(previousRoute);
  }
}
