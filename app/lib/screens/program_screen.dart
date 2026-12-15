/// Settings → Program: the document that plans every workout: its phases,
/// settings and workouts, the ones before it, and a way back to the
/// built-in rules.
library;

import 'dart:io';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/phase_strip.dart';
import '../widgets/suggestion_screen.dart';
import '../widgets/waiting_changes.dart';
import '../widgets/common/flat.dart';
import '../widgets/connect_ai.dart';
import 'program/phases_screen.dart';
import 'program/configuration_screen.dart';
import 'program/workouts_screen.dart';
import 'program/rule_fields.dart' show documentForEditor;
import '../widgets/dialogs/confirm_dialog.dart';
import 'program_history_screen.dart';
import 'open_loaded.dart';

class ProgramScreen extends StatefulWidget {
  /// The program, read before the page opened ([openProgram]).
  final GetProgramResponse? loaded;

  const ProgramScreen({super.key, this.loaded});

  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

/// Open the program loaded ([openLoaded]).
Future<void> openProgram(BuildContext context) =>
    openLoaded(context, '/program', context.read<WorkoutProvider>().getProgram);

class _ProgramScreenState extends State<ProgramScreen> {
  late GetProgramResponse? _program = widget.loaded;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.loaded == null) _load();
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

  /// The programme again, as an editor left it.
  Future<void> _load() async {
    final read = await context.read<WorkoutProvider>().getProgram();
    if (mounted) setState(() => _program = read);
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
    final changeCards = waitingChangeCards(context);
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
                // Waiting changes, a card a sender, above what was set
                // before.
                if (changeCards.isNotEmpty) ...[
                  FlatHeading(copy.changes.programHeading),
                  for (final (i, card) in changeCards.indexed) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: context.tokens.hairline,
                      ),
                    card,
                  ],
                ],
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
                FlatRow(
                  icon: AppIcons.history,
                  label: t.historyRow,
                  subtitle: t.historyRowSub,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProgramHistoryScreen(program: program),
                      ),
                    );
                    await _load();
                  },
                ),
              ],
            ),
    );
  }
}
