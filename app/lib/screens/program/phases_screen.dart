/// The programme's phases, by hand (the guide's `phases`): stretches of
/// training that run in order and repeat, each changing settings while it
/// runs. The strip shows where they are; the phases, dragged into their
/// order, each open the configuration on their tab; "Deload now" runs a
/// deload and comes back.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/program_doc.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/phase_strip.dart';
import '../../widgets/program_lines.dart';
import 'configuration_screen.dart';
import 'rule_fields.dart';

class PhasesScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const PhasesScreen({super.key, this.loaded});

  @override
  State<PhasesScreen> createState() => _PhasesScreenState();
}

class _PhasesScreenState extends State<PhasesScreen> {
  ProgramDoc? _doc;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _doc = ProgramDoc(loaded);
    }
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _doc = ProgramDoc(doc));
  }

  /// The configuration, on phase [id]'s tab: where a phase is set.
  Future<void> _open(String id) async {
    final wp = context.read<WorkoutProvider>();
    final loaded = await documentForEditor(context);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: wp,
          child: ConfigurationScreen(loaded: loaded, phase: id),
        ),
      ),
    );
    await _load();
  }

  /// A new phase, kept, then opened to be set.
  Future<void> _add() async {
    final doc = _doc!;
    final phase = doc.addPhase(copy.phases.newName);
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      await _open(phase['id'] as String);
    } else {
      await _load();
    }
  }

  /// The phase at [from] put at [to], saved at once; put back when the
  /// save is refused.
  Future<void> _move(int from, int to) async {
    final doc = _doc!;
    final before = [...doc.phases];
    final moved = doc.phases.removeAt(from);
    doc.phases.insert(to, moved);
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) {
        doc.phases
          ..clear()
          ..addAll(before);
      }
    });
  }

  Future<void> _deloadNow() async {
    setState(() => _busy = true);
    try {
      await context.read<WorkoutProvider>().startPhase(deload: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(copy.rules.failed.replaceAll('{error}', '$e')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = copy.phases;
    final doc = _doc;
    final status = context.watch<WorkoutProvider>().phase;
    return Scaffold(
      appBar: AppBar(title: PageTitle(p.title), actions: const [AiButton()]),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                const LetAiDoIt(),
                if (doc.phases.isNotEmpty)
                  PhaseStrip(
                    phases: [
                      for (final ph in doc.phases)
                        (
                          ph['id'] as String,
                          ph['name'] as String,
                          (ph['weeks'] as num).toInt(),
                        ),
                    ],
                    status: status,
                  )
                else
                  FlatSection(
                    child: Text(
                      p.none,
                      style: TextStyle(
                        fontSize: context.tokens.size.small,
                        color: context.tokens.muted,
                      ),
                    ),
                  ),
                FlatHeading(p.heading),
                // Dragged by the grip into the order they run in.
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: _busy ? (_, _) {} : _move,
                  children: [
                    for (final (i, ph) in doc.phases.indexed)
                      ProgramLine(
                        key: ValueKey(ph['id']),
                        label: ph['name'] as String,
                        labelWidth: 130,
                        value: copy.phases.weeks.replaceAll(
                          '{n}',
                          '${ph['weeks']}',
                        ),
                        tags: [
                          if ((ph['scale'] as num? ?? 1) < 1)
                            Tag('${((ph['scale'] as num) * 100).round()}%'),
                          if (status != null &&
                              !status.detour &&
                              status.phaseId == ph['id'])
                            Tag(copy.phases.now, strong: true),
                        ],
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: Icon(
                            AppIcons.drag,
                            color: context.tokens.muted,
                          ),
                        ),
                        onTap: () => _open(ph['id'] as String),
                      ),
                  ],
                ),
                FlatRow(
                  icon: AppIcons.addCircle,
                  label: p.add,
                  onTap: _busy ? null : _add,
                ),
                FlatHeading(p.deloadHeading),
                FlatRow(
                  icon: AppIcons.refresh,
                  label: p.deloadNow,
                  subtitle: status?.detour == true
                      ? phaseLine(status!)
                      : p.deloadNowSub
                            .replaceAll('{weeks}', '${doc.deload['weeks']}')
                            .replaceAll(
                              '{pct}',
                              '${((doc.deload['scale'] as num) * 100).round()}',
                            ),
                  onTap: _busy || status?.detour == true ? null : _deloadNow,
                ),
              ],
            ),
    );
  }
}
