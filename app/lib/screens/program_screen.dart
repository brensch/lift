/// Settings → Program: the document that plans every workout — who set it
/// (the app, or an assistant over MCP) and why, the ones before it, a way
/// back to the built-in rules — and the assistants allowed to set it.
library;

import 'dart:io';

import 'dart:convert';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/assistant.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/utils.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/phase_strip.dart';
import '../widgets/suggestion_screen.dart';
import '../widgets/common/flat.dart';
import '../widgets/connect_ai.dart';
import 'program/phases_screen.dart';
import 'program/configuration_screen.dart';
import 'program/workouts_screen.dart';
import 'program/rule_fields.dart' show documentForEditor;
import '../widgets/dialogs/confirm_dialog.dart';
import 'program_document_screen.dart';
import 'open_loaded.dart';

class ProgramScreen extends StatefulWidget {
  /// The program, read before the page opened ([openProgram]).
  final GetProgramResponse? loaded;

  const ProgramScreen({super.key, this.loaded});

  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

/// The assistants as the server last listed them: the server's, so a page
/// opens on these and has them again when it answers.
List<AssistantGrant>? _lastGrants;

/// Open the program loaded ([openLoaded]).
Future<void> openProgram(BuildContext context) =>
    openLoaded(context, '/program', context.read<WorkoutProvider>().getProgram);

class _ProgramScreenState extends State<ProgramScreen> {
  late GetProgramResponse? _program = widget.loaded;
  List<AssistantGrant>? _grants = _lastGrants;
  bool _grantsFailed = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(program: widget.loaded == null);
  }

  /// The programme's phases for the strip: each id, name and weeks.
  static List<(String, String, int)> _phases(GetProgramResponse program) {
    final doc = jsonDecode(program.programJson) as Map<String, dynamic>;
    return [
      for (final p in (doc['phases'] as List? ?? const []).cast<Map>())
        (p['id'] as String, p['name'] as String, (p['weeks'] as num).toInt()),
    ];
  }

  /// A page of the hand editors; the program again when it's closed.
  Future<void> _open(Widget Function(Map<String, dynamic>? loaded) page) async {
    final wp = context.read<WorkoutProvider>();
    final loaded = await documentForEditor(context);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChangeNotifierProvider.value(value: wp, child: page(loaded)),
      ),
    );
    await _load();
  }

  /// The program is the phone's own (the core); the assistants are the
  /// server's, so they can be out of reach while the program isn't.
  /// [program]: read the program again too (not just the assistants).
  Future<void> _load({bool program = true}) async {
    final provider = context.read<WorkoutProvider>();
    final grpc = context.read<GrpcClient>();
    if (program) {
      final read = await provider.getProgram();
      if (mounted) setState(() => _program = read);
    }
    try {
      final listed = await grpc.assistantService.listAssistants(
        ListAssistantsRequest(),
      );
      _lastGrants = listed.grants;
      if (mounted) {
        setState(() {
          _grants = listed.grants;
          _grantsFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _grantsFailed = true);
    }
  }

  Future<void> _reset() async {
    final t = copy.program;
    final provider = context.read<WorkoutProvider>();
    final sure = await confirmDialog(
      context,
      title: t.resetTitle,
      body: t.resetBody,
      confirm: t.resetConfirm,
      cancel: copy.home.deleteCancel,
      destructive: true,
    );
    if (!sure) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await provider.resetProgram();
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = t.resetFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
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
        setState(
          () => _grants = [
            for (final g in _grants ?? const <AssistantGrant>[])
              if (g.grantId != grant.grantId) g,
          ],
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = copy.program.revokeFailed);
    }
  }

  /// Who an author is, in words: the app, Schlift, or the assistant's name.
  static String _author(String author) {
    final t = copy.program;
    if (author.startsWith('mcp:')) return author.substring(4);
    // Accepted from someone's suggestion: them, by name.
    if (author.startsWith('person:')) return author.substring(7);
    return switch (author) {
      'app' => t.authorApp,
      'migration' || 'builtin' || '' => t.authorBuiltin,
      _ => author,
    };
  }

  /// Who set [s] and when: the time too, as several are often set in a
  /// day.
  String _byline(ProgramSummary s) {
    final t = copy.program;
    if (s.id.isEmpty) return t.builtin;
    final at = DateTime.fromMillisecondsSinceEpoch(s.setAtMs.toInt());
    return [
      t.setBy.replaceAll('{author}', _author(s.author)),
      if (s.setAtMs > 0)
        t.setOn
            .replaceAll('{date}', dayDate(at))
            .replaceAll('{time}', TimeOfDay.fromDateTime(at).format(context)),
    ].join(' ');
  }

  /// One program: its name, who set it and when, and its note. Tapped, it
  /// opens: the program in use with its document in hand, an earlier one
  /// read, with a way back to it.
  Widget _summaryRow(
    ProgramSummary s, {
    required IconData icon,
    required bool current,
  }) {
    final by = _byline(s);
    return FlatRow(
      icon: icon,
      label: s.name.isEmpty ? copy.program.builtin : s.name,
      subtitle: s.note.isEmpty ? by : '$by\n${s.note}',
      onTap: () async {
        final changed = await showProgramDocument(
          context,
          summary: s,
          byline: by,
          json: current ? _program?.programJson : null,
          current: current,
        );
        if (changed) await _load();
      },
    );
  }

  /// The programme in use, as a header: Current, its name under it, and
  /// a way to send its document on. It opens nothing; the rows under it
  /// are its parts.
  Widget _currentRow(GetProgramResponse program) {
    final s = program.summary;
    return FlatRow(
      icon: AppIcons.program,
      label: copy.program.currentHeading,
      subtitle: s.name.isEmpty ? copy.program.authorBuiltin : s.name,
      trailing: IconButton(
        key: const ValueKey('program-export'),
        icon: const Icon(AppIcons.export),
        tooltip: copy.program.export,
        onPressed: () => _export(program.programJson),
      ),
    );
  }

  /// The programme's document, as a file to the share sheet.
  Future<void> _export(String json) async {
    final box = context.findRenderObject() as RenderBox?;
    final file = File(
      '${(await getTemporaryDirectory()).path}/schlift-programme.json',
    );
    await file.writeAsString(json);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Widget _grantRow(AssistantGrant g) {
    final t = copy.program;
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
  Widget _note(BuildContext context, String text, {bool error = false}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: context.tokens.size.body,
          color: error ? cs.error : cs.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = copy.program;
    final program = _program;
    return Scaffold(
      appBar: AppBar(title: PageTitle(t.title), actions: const [AiButton()]),
      body: program == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const LetAiDoIt(),
                _currentRow(program),
                // The cycle at a glance, when it has phases.
                if (_phases(program) case final phases when phases.isNotEmpty)
                  PhaseStrip(
                    phases: phases,
                    status: context.watch<WorkoutProvider>().phase,
                  ),
                // Three views: the phases' order, what the programme sets,
                // and the workouts it makes of that.
                FlatRow(
                  icon: AppIcons.clock,
                  label: copy.phases.row,
                  subtitle: switch (_phases(program)) {
                    final phases when phases.isNotEmpty => [
                      for (final (_, name, _) in phases) name,
                    ].join(' → '),
                    _ => copy.phases.rowNone,
                  },
                  onTap: () => _open((doc) => PhasesScreen(loaded: doc)),
                ),
                FlatRow(
                  icon: AppIcons.edit,
                  label: copy.rules.programRow,
                  subtitle: copy.rules.programRowSub,
                  onTap: () => _open((doc) => ConfigurationScreen(loaded: doc)),
                ),
                FlatRow(
                  icon: AppIcons.progress,
                  label: copy.workouts.row,
                  subtitle: copy.workouts.rowSub,
                  onTap: () => _open((doc) => WorkoutsScreen(loaded: doc)),
                ),
                if (!program.summary.builtinRules)
                  FlatRow(
                    icon: AppIcons.refresh,
                    label: t.reset,
                    onTap: _busy ? null : _reset,
                  ),
                if (_error != null) _note(context, _error!, error: true),
                // Waiting suggestions, above what was set before.
                if (context
                    .watch<WorkoutProvider>()
                    .pendingSuggestions
                    .isNotEmpty) ...[
                  FlatHeading(copy.suggestions.programHeading),
                  for (final suggestion
                      in context.watch<WorkoutProvider>().pendingSuggestions)
                    FlatRow(
                      icon: AppIcons.multiplayer,
                      label: suggestion.title,
                      subtitle: [
                        copy.suggestions.from.replaceAll(
                          '{name}',
                          suggestion.fromName,
                        ),
                        if (suggestion.note.isNotEmpty) suggestion.note,
                      ].join('\n'),
                      onTap: () => openSuggestion(context, suggestion),
                    ),
                ],
                FlatHeading(t.historyHeading),
                if (program.history.isEmpty) _note(context, t.historyEmpty),
                for (final s in program.history)
                  _summaryRow(
                    s,
                    icon: AppIcons.history,
                    current: s.id == program.summary.id,
                  ),
                FlatHeading(t.assistantsHeading),
                _note(context, t.assistantsBody),
                if (_grantsFailed)
                  _note(context, t.assistantsOffline)
                else if (_grants == null)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_grants!.isEmpty)
                  _note(context, t.assistantsEmpty)
                else
                  for (final g in _grants!) _grantRow(g),
                FlatRow(
                  icon: AppIcons.bot,
                  label: t.assistantsConnect,
                  subtitle: t.assistantsConnectSub,
                  onTap: () => context.push('/connect-ai'),
                ),
              ],
            ),
    );
  }
}
