/// Onboarding, before the rotation: let a bot write the program. The steps
/// to connect one over MCP are all here (the address to copy and buttons to
/// where it goes); the person allows it on the server's
/// connect page and tells it their goals, and the program it sets streams
/// back here. While this page is up it looks again every few seconds and
/// each time the app comes back to the front: the bots connected show at
/// the top as they connect, then any change of theirs waiting for a yes,
/// and once workouts arrive it lists them and finishing keeps them (the
/// core adds no library templates to a program that already has workouts).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../gen/workout/v1/assistant.pb.dart' show AssistantGrant;
import '../../../gen/workout/v1/workout.pb.dart' show WorkoutTemplate;
import '../../../theme/theme_spec.dart';
import '../../../widgets/common/flat.dart';
import '../../../widgets/connect_ai.dart';
import '../widgets/onboarding_page.dart';

/// How often to look for the bot's program while this page is up.
const _poll = Duration(seconds: 4);

class BotStep extends StatefulWidget {
  /// The program's workouts as they are now: empty until a bot sets some.
  final List<WorkoutTemplate> workouts;

  /// The changes waiting for a yes, the bot's programme among them.
  final List<Widget> changes;

  /// Look again for workouts (the home, refreshed).
  final Future<void> Function() onRefresh;

  /// The bots connected; the server's, unless given.
  final Future<List<AssistantGrant>> Function()? listBots;
  final bool isSaving;
  final VoidCallback onBack;

  /// On to picking a rotation from the library.
  final VoidCallback onSkip;

  /// Finish setup with the workouts the bot set.
  final VoidCallback onFinish;

  const BotStep({
    super.key,
    required this.workouts,
    required this.changes,
    required this.onRefresh,
    this.listBots,
    required this.isSaving,
    required this.onBack,
    required this.onSkip,
    required this.onFinish,
  });

  @override
  State<BotStep> createState() => _BotStepState();
}

class _BotStepState extends State<BotStep> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_refresh()));
    if (widget.workouts.isEmpty) {
      _timer = Timer.periodic(_poll, (_) => unawaited(_refresh()));
    }
  }

  @override
  void didUpdateWidget(BotStep old) {
    super.didUpdateWidget(old);
    // It arrived: nothing more to wait for.
    if (widget.workouts.isNotEmpty) _stopPolling();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stopPolling();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (widget.workouts.isNotEmpty) return;
    await widget.onRefresh();
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final t = copy.onboarding.bot;
    final done = widget.workouts.isNotEmpty;

    return OnboardingPage(
      title: t.title,
      body: t.body,
      onBack: widget.onBack,
      backEnabled: !widget.isSaving,
      primary: done
          ? OnboardingNext(
              label: t.finish,
              onPressed: widget.onFinish,
              busy: widget.isSaving,
            )
          : OutlinedButton(onPressed: widget.onSkip, child: Text(t.skip)),
      children: done
          ? [
              ConnectedBots(watch: true, list: widget.listBots),
              ...widget.changes,
              FlatHeading(t.done),
              for (final w in widget.workouts) FlatRow(label: w.name),
            ]
          : [
              ConnectedBots(watch: true, list: widget.listBots),
              ...widget.changes,
              const ConnectAiSteps(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FlatSection.margin,
                  10,
                  FlatSection.margin,
                  10,
                ),
                child: Text(
                  t.waiting,
                  style: TextStyle(
                    fontSize: tk.size.small,
                    height: 1.4,
                    color: tk.muted,
                  ),
                ),
              ),
            ],
    );
  }
}
