/// Connecting an AI over MCP, the same wherever it is offered (setup's bot
/// step, the menu's Connect AI page): a button that adds it to Claude, what
/// to say to it, and the address to copy for another AI. And
/// the line at the top of the screens a person edits their program on,
/// pointing at it.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/assistant.pb.dart';
import '../logic/utils.dart';
import '../logic/website.dart';
import '../screens/connect_ai_screen.dart';
import '../services/grpc_client.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// The address an AI connects to: the MCP endpoint of this build's server.
final _mcpAddress = websiteUri('/api/mcp').toString();

/// Claude's page for adding a custom connector, filled in with this one.
final _addToClaude = Uri.https('claude.ai', '/customize/connectors', {
  'modal': 'add-custom-connector',
  'connectorName': 'Schlift',
  'connectorUrl': _mcpAddress,
});

/// One tap that adds it to Claude, or one that copies the connector's
/// address for any other AI.
class ConnectAiSteps extends StatelessWidget {
  const ConnectAiSteps({super.key});

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final t = copy.onboarding.bot;
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: () =>
                launchUrl(_addToClaude, mode: LaunchMode.externalApplication),
            icon: const Icon(AppIcons.openExternal),
            label: Text(t.addToClaude),
          ),
          const SizedBox(height: 8),
          Text(
            t.claudeFree,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: tk.size.title,
              fontWeight: tk.weight.bold,
              color: tk.primary,
            ),
          ),
          const SizedBox(height: 12),
          const _CopyAddress(),
        ],
      ),
    );
  }
}

/// For an AI other than Claude: a button that copies the connector's
/// address, and under it who it's for, then, once copied, what to do with
/// it.
class _CopyAddress extends StatefulWidget {
  const _CopyAddress();

  @override
  State<_CopyAddress> createState() => _CopyAddressState();
}

class _CopyAddressState extends State<_CopyAddress> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _mcpAddress));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final t = copy.onboarding.bot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _copy,
          icon: Icon(_copied ? AppIcons.check : AppIcons.copy),
          label: Text(t.otherAi),
        ),
        const SizedBox(height: 4),
        Text(
          _copied ? t.otherAiCopied : t.otherAiNote,
          textAlign: TextAlign.center,
          style: _copied
              ? TextStyle(fontSize: tk.size.body, height: 1.4)
              : TextStyle(fontSize: tk.size.caption, color: tk.muted),
        ),
      ],
    );
  }
}

/// Whether the "let an AI do it" line was put away, kept on the phone:
/// read once at start, so the pages open with it settled.
class AiHint {
  static const _key = 'ai_hint_dismissed';
  static final dismissed = ValueNotifier(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    dismissed.value = prefs.getBool(_key) ?? false;
  }

  static Future<void> dismiss() async {
    dismissed.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

/// Connecting an AI, on the root navigator: the editors these sit on
/// (the workout editor) are pushed there, over the router's pages, so a
/// router push would land underneath them.
void _openConnectAi(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/connect-ai'),
        builder: (_) => const ConnectAiScreen(),
      ),
    );

/// In a programme page's title row, at the right: connect an AI, always
/// there once the line under the title is put away.
class AiButton extends StatelessWidget {
  const AiButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: copy.connectAi.peasantButton,
    onPressed: () => _openConnectAi(context),
    icon: Icon(AppIcons.bot, color: context.tokens.primary),
  );
}

/// At the top of a screen that edits the program by hand: why not let an
/// AI do it, and a way to connect one, until it is put away (the title
/// row's [AiButton] stays). A full-width row like the rest, a line above
/// and below.
class LetAiDoIt extends StatelessWidget {
  const LetAiDoIt({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: AiHint.dismissed,
    builder: (context, dismissed, _) =>
        dismissed ? const SizedBox.shrink() : _line(context),
  );

  Widget _line(BuildContext context) {
    final tk = context.tokens;
    final t = copy.connectAi;
    return Material(
      color: tk.primary.withValues(alpha: 0.08),
      child: InkWell(
        onTap: () => _openConnectAi(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(FlatSection.margin, 12, 4, 12),
          decoration: BoxDecoration(border: RowLines(tk.hairline)),
          child: Row(
            children: [
              Icon(AppIcons.bot, size: tk.size.title, color: tk.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t.peasant,
                  style: TextStyle(
                    fontSize: tk.size.body,
                    fontWeight: tk.weight.bold,
                    height: 1.3,
                  ),
                ),
              ),
              IconButton(
                tooltip: t.dismiss,
                onPressed: AiHint.dismiss,
                icon: Icon(
                  AppIcons.close,
                  size: tk.size.title,
                  color: tk.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A step with a bot done, ticked: "Nice, you connected Claude".
class BotWin extends StatelessWidget {
  final String text;
  const BotWin(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return FlatSection(
      child: Row(
        children: [
          Icon(AppIcons.check, color: tk.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: tk.size.title,
                fontWeight: tk.weight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The assistants as the server last listed them: the server's, so a page
/// opens on these and has them again when it answers.
List<AssistantGrant>? _lastGrants;

/// The names of the assistants connected when the server last listed them.
List<String> connectedBotNames() => [
  for (final g in _lastGrants ?? const <AssistantGrant>[]) g.clientName,
];

/// The assistants connected to this account, each one revocable: on the
/// menu's Connect AI page, and on setup's bot step, where it [watch]es,
/// asking again every few seconds and when the app comes back to the
/// front, so one connected meanwhile shows up there.
class ConnectedBots extends StatefulWidget {
  /// Look again while it is up; setup's bot step, waiting for one.
  final bool watch;

  /// Where they come from: the server, unless given.
  final Future<List<AssistantGrant>> Function()? list;

  /// Told the names of those connected, each time they are listed again.
  final ValueChanged<List<String>>? onConnected;

  const ConnectedBots({
    super.key,
    this.watch = false,
    this.list,
    this.onConnected,
  });

  @override
  State<ConnectedBots> createState() => _ConnectedBotsState();
}

class _ConnectedBotsState extends State<ConnectedBots> {
  static const _poll = Duration(seconds: 4);

  List<AssistantGrant>? _grants = _lastGrants;
  bool _offline = false;
  String? _error;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_list());
    if (widget.watch) {
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(_list()));
      _timer = Timer.periodic(_poll, (_) => unawaited(_list()));
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _timer?.cancel();
    super.dispose();
  }

  /// The assistants are the server's, so they can be out of reach while
  /// the rest of the page isn't.
  Future<void> _list() async {
    final grpc = widget.list == null ? context.read<GrpcClient>() : null;
    try {
      final grants =
          await widget.list?.call() ??
          (await grpc!.assistantService.listAssistants(
            ListAssistantsRequest(),
          )).grants;
      _lastGrants = grants;
      if (mounted) {
        setState(() {
          _grants = grants;
          _offline = false;
        });
        widget.onConnected?.call([for (final g in grants) g.clientName]);
      }
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    }
  }

  Future<void> _revoke(AssistantGrant grant) async {
    final grpc = context.read<GrpcClient>();
    setState(() => _error = null);
    try {
      await grpc.assistantService.revokeAssistant(
        RevokeAssistantRequest(grantId: grant.grantId),
      );
      if (mounted) {
        setState(() {
          _grants = [
            for (final g in _grants ?? const <AssistantGrant>[])
              if (g.grantId != grant.grantId) g,
          ];
          _lastGrants = _grants;
        });
        widget.onConnected?.call([
          for (final g in _grants ?? const <AssistantGrant>[]) g.clientName,
        ]);
      }
    } catch (_) {
      if (mounted) setState(() => _error = copy.connectAi.revokeFailed);
    }
  }

  Widget _grantRow(AssistantGrant g) {
    final t = copy.connectAi;
    return FlatRow(
      icon: AppIcons.bot,
      label: g.clientName,
      subtitle: g.lastUsedAt > 0
          // The server's own time of it: unix seconds.
          ? t.lastUsed.replaceAll(
              '{date}',
              dayDate(
                DateTime.fromMillisecondsSinceEpoch(
                  g.lastUsedAt.toInt() * 1000,
                ),
              ),
            )
          : t.neverUsed,
      trailing: TextButton(onPressed: () => _revoke(g), child: Text(t.revoke)),
    );
  }

  /// A quiet line of text in a section.
  Widget _note(String text, {bool error = false}) {
    final tk = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: tk.size.body,
          color: error ? Theme.of(context).colorScheme.error : tk.muted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = copy.connectAi;
    final grants = _grants;
    // Waiting for one (setup): nothing to show until one is connected, then
    // a line for each, no more.
    if (widget.watch) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in grants ?? const <AssistantGrant>[])
            BotWin(
              copy.onboarding.bot.connected.replaceAll('{name}', g.clientName),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Ends in a line: the first assistant's top line.
        FlatSection(
          child: Text(
            a.assistantsBody,
            style: TextStyle(fontSize: context.tokens.size.bodyLg, height: 1.4),
          ),
        ),
        if (_error != null) _note(_error!, error: true),
        if (grants == null && _offline) ...[
          _note(a.assistantsOffline),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                setState(() => _offline = false);
                unawaited(_list());
              },
              child: Text(copy.startup.retry),
            ),
          ),
        ] else if (grants == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (grants.isEmpty)
          _note(a.assistantsEmpty)
        else
          for (final g in grants) _grantRow(g),
      ],
    );
  }
}
