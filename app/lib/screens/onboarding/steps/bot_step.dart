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
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../gen/workout/v1/assistant.pb.dart' show AssistantGrant;
import '../../../gen/workout/v1/workout.pb.dart' show WorkoutTemplate;
import '../../../theme/app_icons.dart';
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

  /// The bots connected: once there is one, the ways to connect one give
  /// way to what to say to it.
  List<String> _bots = connectedBotNames();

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
      children: [
        ConnectedBots(
          watch: true,
          list: widget.listBots,
          onConnected: (bots) {
            if (bots.join('\n') != _bots.join('\n')) {
              setState(() => _bots = bots);
            }
          },
        ),
        // It talked to the bot: what it built, waiting for a yes, then the
        // workouts it set.
        if (widget.changes.isNotEmpty || done)
          BotWin(
            t.talked.replaceAll(
              '{name}',
              _bots.isEmpty ? t.builtSomeone : _bots.first,
            ),
          ),
        if (widget.changes.isNotEmpty) ...[
          FlatSection(
            child: Text(
              t.built,
              style: TextStyle(fontSize: tk.size.bodyLg, height: 1.4),
            ),
          ),
          ...widget.changes,
        ],
        if (done) ...[
          BotWin(t.done),
          for (final w in widget.workouts) FlatRow(label: w.name),
          FlatSection(
            child: Text(
              t.doneAfter,
              style: TextStyle(
                fontSize: tk.size.title,
                fontWeight: tk.weight.bold,
              ),
            ),
          ),
        ] else if (widget.changes.isNotEmpty)
          const SizedBox.shrink()
        else if (_bots.isNotEmpty)
          _AskBot(name: _bots.first)
        else ...[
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
                fontSize: tk.size.title,
                fontWeight: tk.weight.bold,
                height: 1.3,
                color: tk.muted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// What to say to the bot: a line to start the chat with, its goal and
/// equipment cycling through examples, and what else it can do.
class _AskBot extends StatefulWidget {
  final String name;
  const _AskBot({required this.name});

  @override
  State<_AskBot> createState() => _AskBotState();
}

class _AskBotState extends State<_AskBot> {
  static const _every = Duration(milliseconds: 2500);
  final _random = Random();
  late final List<String> _goals = [...copy.onboarding.bot.askGoals]
    ..shuffle(_random);
  late final List<String> _equipment = [...copy.onboarding.bot.askEquipment]
    ..shuffle(_random);
  int _turn = 0;
  Timer? _timer;
  bool _copied = false;

  String get _goal => _goals[_turn % _goals.length];
  String get _kit => _equipment[_turn % _equipment.length];

  /// Which of every goal-with-kit pairing shows ([build]).
  int get _shown =>
      _goals.indexOf(_goal) * _equipment.length + _equipment.indexOf(_kit);

  /// The message as shown, ready to paste into the chat.
  Future<void> _copy() async {
    final t = copy.onboarding.bot;
    await Clipboard.setData(
      ClipboardData(text: '${t.askQuote} $_goal ${t.askQuoteEquipment} $_kit'),
    );
    if (!mounted) return;
    setState(() => _copied = true);
    Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_every, (_) => setState(() => _turn++));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final t = copy.onboarding.bot;
    final said = TextStyle(fontSize: tk.size.bodyLg, height: 1.4);
    final picked = said.copyWith(fontWeight: tk.weight.bold, color: tk.primary);
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.askIntro.replaceAll('{name}', widget.name),
            style: TextStyle(fontSize: tk.size.bodyLg, height: 1.4),
          ),
          const SizedBox(height: 12),
          // Like a message typed into a chat, waiting to be sent.
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 6, 4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: tk.brXl,
              border: Border.all(color: tk.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Every goal with every piece of kit, one shown: the box is
                // as tall as the longest, so it never changes size.
                IndexedStack(
                  index: _shown,
                  children: [
                    for (final goal in _goals)
                      for (final kit in _equipment)
                        Text.rich(
                          TextSpan(
                            style: said,
                            children: [
                              TextSpan(text: '${t.askQuote} '),
                              TextSpan(text: goal, style: picked),
                              TextSpan(text: ' ${t.askQuoteEquipment} '),
                              TextSpan(text: kit, style: picked),
                            ],
                          ),
                        ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: t.askCopy,
                    onPressed: _copy,
                    icon: Icon(
                      _copied ? AppIcons.check : AppIcons.send,
                      color: tk.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t.askExample,
            style: TextStyle(fontSize: tk.size.bodyLg, height: 1.4),
          ),
          const SizedBox(height: 12),
          Text(
            t.askAfter,
            style: TextStyle(
              fontSize: tk.size.body,
              height: 1.4,
              color: tk.muted,
            ),
          ),
        ],
      ),
    );
  }
}
