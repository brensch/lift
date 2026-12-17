/// The menu's Connect AI: what setup's bot step says, on a page of its own,
/// and the assistants already connected, each one revocable.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/assistant.pb.dart';
import '../logic/utils.dart';
import '../services/grpc_client.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/connect_ai.dart';

/// The assistants as the server last listed them: the server's, so a page
/// opens on these and has them again when it answers.
List<AssistantGrant>? _lastGrants;

class ConnectAiScreen extends StatefulWidget {
  const ConnectAiScreen({super.key});

  @override
  State<ConnectAiScreen> createState() => _ConnectAiScreenState();
}

class _ConnectAiScreenState extends State<ConnectAiScreen> {
  List<AssistantGrant>? _grants = _lastGrants;
  bool _offline = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _list();
  }

  /// The assistants are the server's, so they can be out of reach while
  /// the rest of the page isn't.
  Future<void> _list() async {
    final grpc = context.read<GrpcClient>();
    try {
      final listed = await grpc.assistantService.listAssistants(
        ListAssistantsRequest(),
      );
      _lastGrants = listed.grants;
      if (mounted) {
        setState(() {
          _grants = listed.grants;
          _offline = false;
        });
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
    final tk = context.tokens;
    final t = copy.onboarding.bot;
    final a = copy.connectAi;
    final grants = _grants;
    return Scaffold(
      appBar: AppBar(title: PageTitle(a.title)),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          FlatSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  style: TextStyle(
                    fontSize: tk.size.headline,
                    fontWeight: tk.weight.heavy,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t.body,
                  style: TextStyle(
                    fontSize: tk.size.body,
                    height: 1.4,
                    color: tk.muted,
                  ),
                ),
              ],
            ),
          ),
          const ConnectAiSteps(),
          FlatHeading(a.assistantsHeading),
          _note(a.assistantsBody),
          if (_error != null) _note(_error!, error: true),
          if (grants == null && _offline) ...[
            _note(a.assistantsOffline),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  setState(() => _offline = false);
                  _list();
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
      ),
    );
  }
}
