/// The walkthrough: the real app (header, home, bottom bar) running on a sample account inside a sandbox, with one piece at a
/// time picked out (everything around it dimmed) and explained in a popover
/// beside it. The popover carries BACK / NEXT / SKIP. Steps and every word
/// come from app/copy.yaml (gen/copy.dart). Shown once on first arrival at
/// home, and replayable from the menu ("Tutorial").
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/multiplayer_service.dart';
import '../services/page_tracker.dart';
import '../theme/theme_spec.dart';
import '../services/local_core.dart';
import '../services/workout_service.dart';
import '../tutorial/tutorial_account.dart';
import '../tutorial/tutorial_card.dart';
import '../tutorial/tutorial_target.dart';
import '../widgets/main_layout.dart';
import '../widgets/workout_bar/workout_bar_frame.dart';
import 'workout_tab.dart';

/// The sample account and home planned on it, built before the walkthrough
/// opens ([openTutorial]).
typedef TutorialSandbox = ({TutorialAccount account, WorkoutProvider workouts});

Future<TutorialSandbox> _buildSandbox(SettingsProvider settings) async {
  final account = await TutorialAccount.create(settings.weightUnit);
  final workouts = WorkoutProvider(
    WorkoutServiceWrapper(_SandboxCore(Future.value(account))),
    settings,
    sandbox: true,
  );
  await workouts.refreshHome();
  return (account: account, workouts: workouts);
}

/// Open the walkthrough with its sample account built and home planned, so
/// it comes in whole rather than as a spinner while the account is made.
Future<void> openTutorial(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  final own = context.read<WorkoutProvider?>();
  TutorialSandbox? sandbox;
  try {
    sandbox = await _buildSandbox(settings);
  } catch (e) {
    AppLogger.instance.warn('Tutorial', 'not built', error: e);
  }
  if (!context.mounted) {
    sandbox?.workouts.dispose();
    unawaited(sandbox?.account.core.close());
    await own?.reloadExercises();
    return;
  }
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'tutorial'),
      builder: (_) => TutorialScreen(sandbox: sandbox),
    ),
  );
  await own?.reloadExercises();
}

class TutorialScreen extends StatefulWidget {
  /// Built before it opened; it builds its own when null.
  final TutorialSandbox? sandbox;

  const TutorialScreen({super.key, this.sandbox});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen>
    with SingleTickerProviderStateMixin {
  final TutorialRegistry _registry = TutorialRegistry();

  /// The sample account, in memory; ready once it's been built.
  final _account = Completer<TutorialAccount>();
  late final WorkoutProvider _workouts;
  late final MultiplayerProvider _multiplayer = MultiplayerProvider(
    MultiplayerServiceWrapper(GrpcClient(host: '127.0.0.1', port: 1)),
  );

  /// Ticks every frame, for [_follow].
  late final AnimationController _frames = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  final GlobalKey _stageKey = GlobalKey();
  int _step = 0;

  /// The step's target, where it is this frame.
  Rect? _target;

  /// Which side of the target the card sits, decided once a step: below,
  /// unless the step's scroll leaves too little room there. Never decided
  /// per frame, so the card doesn't hop sides mid-scroll.
  bool _below = true;

  /// The card's side is settled for this step. Until then it is hidden,
  /// so it doesn't show on one side and jump to the other once the
  /// page has scrolled.
  bool _placed = false;

  /// The sample account is still being built: taps wait.
  bool _busy = true;

  /// The first step has been shown; until then there is nothing to point at.
  bool _started = false;

  List<CopyTutorialStepsItem> get _steps => copy.tutorial.steps;

  @override
  void initState() {
    super.initState();
    _registry.addListener(_measure);
    // Follow the target every frame, so the hole and the card stay on it
    // as the page scrolls or its content settles.
    _frames.addListener(_follow);
    final sandbox = widget.sandbox;
    if (sandbox != null) {
      // Built and planned already: the first step once home has laid out.
      _account.complete(sandbox.account);
      _workouts = sandbox.workouts;
      _busy = false;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _enter(0, forward: true);
        if (mounted) setState(() => _started = true);
      });
      return;
    }
    unawaited(
      TutorialAccount.create(
        context.read<SettingsProvider>().weightUnit,
      ).then(_account.complete),
    );
    _workouts = WorkoutProvider(
      WorkoutServiceWrapper(_SandboxCore(_account.future)),
      context.read<SettingsProvider>(),
      sandbox: true,
    );
    // The sandbox account, then the first step once home has laid out.
    unawaited(
      _workouts.refreshHome().then((_) async {
        _busy = false;
        await _enter(0, forward: true);
        if (mounted) setState(() => _started = true);
      }),
    );
  }

  @override
  void dispose() {
    _registry.removeListener(_measure);
    _registry.dispose();
    _frames.dispose();
    _workouts.dispose();
    unawaited(_account.future.then((account) => account.core.close()));
    _multiplayer.dispose();
    super.dispose();
  }

  /// Move to [index]: give the screen a frame, then scroll the target into
  /// view and measure it.
  Future<void> _enter(int index, {required bool forward}) async {
    if (_busy) return;
    // The old step stays on screen, outline and all, until the new one
    // has been measured; then text and position change in one frame.
    _pending = index;
    final step = _steps[index];
    // Named by position and target, not by the copy, which gets rewritten.
    PageTracker.instance.enter(
      'tutorial/${(index + 1).toString().padLeft(2, '0')}-${step.target}',
    );
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    await _measure();
  }

  /// The step being moved to while its target is measured; null once
  /// shown. Registry notifications re-measure the shown step.
  int? _pending;

  Future<void> _measure() async {
    if (!mounted) return;
    final index = _pending ?? _step;
    final ctx = _registry.contextFor(_steps[index].target);
    // The new step at once: the outline rides its target (`_follow`) while
    // the page scrolls it into view, one motion rather than two.
    setState(() {
      _step = index;
      _pending = null;
      _target = ctx == null ? null : _rectOf(ctx) ?? _target;
      _below = true;
      _placed = ctx == null;
    });
    if (ctx == null) return;
    // Near the top, so the card has room under it.
    await Scrollable.ensureVisible(
      ctx,
      alignment: 0.1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    // Measured once the scroll's last frame is laid out.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final rect = ctx.mounted ? _rectOf(ctx) : null;
    final stage = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (rect == null || stage == null || !stage.hasSize) {
      setState(() => _placed = true);
      return;
    }
    final below = TutorialCard.fitsBelow(
      rect,
      Offset.zero & stage.size,
      MediaQuery.paddingOf(context),
    );
    setState(() {
      _below = below;
      _placed = true;
    });
  }

  /// Where [ctx]'s box is on the stage, or null before it is laid out.
  Rect? _rectOf(BuildContext ctx) {
    final box = ctx.findRenderObject() as RenderBox?;
    final overlay = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize || overlay == null) {
      return null;
    }
    return box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  }

  /// Each frame: where the shown step's target is now, so the outline sits
  /// exactly on it as the page scrolls to it or its content settles.
  void _follow() {
    if (_pending != null || _target == null) return;
    final ctx = _registry.contextFor(_steps[_step].target);
    final now = ctx == null ? null : _rectOf(ctx);
    if (now != null && now != _target) setState(() => _target = now);
  }

  void _next() {
    if (_busy) return;
    if (_step == _steps.length - 1) {
      Navigator.pop(context);
    } else {
      _enter(_step + 1, forward: true);
    }
  }

  void _previous() {
    if (_step > 0) _enter(_step - 1, forward: false);
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<WorkoutProvider>.value(value: _workouts),
        ChangeNotifierProvider<MultiplayerProvider>.value(value: _multiplayer),
      ],
      child: TutorialScope(
        registry: _registry,
        // The sandbox's layout guards the back button for the real app;
        // here it is ours.
        child: PopScope(
          canPop: false,
          // The system back button steps back; on the first step it
          // leaves the tutorial.
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !mounted) return;
            if (_step > 0) {
              _previous();
            } else {
              Navigator.pop(context);
            }
          },
          child: LayoutBuilder(
            key: _stageKey,
            builder: (context, constraints) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  // The real app on the sandbox account, not tappable:
                  // header, home and the bottom bar.
                  const IgnorePointer(
                    child: WorkoutBarFrame(
                      child: MainLayout(child: WorkoutTab()),
                    ),
                  ),
                  // Everything else dims; the target shows through.
                  if (_started) ...[
                    IgnorePointer(
                      child: CustomPaint(
                        painter: SpotlightPainter(
                          scrim: context.tokens.scrim,
                          holes: [
                            if (_target case final target?)
                              _registry.radiusFor(step.target).toRRect(target),
                          ],
                        ),
                      ),
                    ),
                    // The lit-up thing taps on, as the card's button does:
                    // on the last step, Start is what people press.
                    if (_target case final target?)
                      Positioned.fromRect(
                        rect: target,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _next,
                        ),
                      ),
                    // The card places itself on the stage, so it fades in
                    // a layer the stage's size.
                    Positioned.fill(
                      child: AnimatedOpacity(
                        opacity: _placed ? 1 : 0,
                        duration: Duration(milliseconds: _placed ? 150 : 0),
                        child: Stack(
                          children: [
                            TutorialCard(
                              title: step.title,
                              body: step.body,
                              target: _target,
                              bounds: Offset.zero & constraints.biggest,
                              below: _below,
                              onSkip: _step == _steps.length - 1
                                  ? null
                                  : () => Navigator.pop(context),
                              buttons: [
                                OutlinedButton(
                                  onPressed: _step > 0 ? _previous : null,
                                  child: Text(copy.tutorial.previous),
                                ),
                                FilledButton(
                                  onPressed: _next,
                                  child: Text(
                                    _step == _steps.length - 1
                                        ? copy.tutorial.finish
                                        : copy.tutorial.next,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The sample account as a [CoreSource], open once built.
class _SandboxCore implements CoreSource {
  final Future<TutorialAccount> _account;

  const _SandboxCore(this._account);

  @override
  Future<LocalCore> get ready => _account.then((account) => account.core);

  @override
  int get generation => 0;
}
