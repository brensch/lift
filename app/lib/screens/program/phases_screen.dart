/// The programme's phases, by hand (the guide's `phases`): stretches of
/// training that run in order and repeat, each changing settings while it
/// runs. The strip shows where they are; each phase opens to its name,
/// weeks, how much lighter it is and what it changes; "Deload now" runs a
/// deload and comes back.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/phase_strip.dart';
import '../../widgets/program_lines.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../providers/settings_provider.dart';
import 'rule_fields.dart';
import 'settings_screen.dart';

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

  Future<void> _open(String? id) async {
    final wp = context.read<WorkoutProvider>();
    final loaded = await documentForEditor(context);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: wp,
          child: PhaseScreen(id: id, loaded: loaded),
        ),
      ),
    );
    await _load();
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
                  onTap: () => _open(null),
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

/// One phase: its name, weeks and how much lighter, what it changes for
/// every lift and for some, and starting it now. [id] null: a new one.
class PhaseScreen extends StatefulWidget {
  final String? id;
  final Json? loaded;

  const PhaseScreen({super.key, this.id, this.loaded});

  @override
  State<PhaseScreen> createState() => _PhaseScreenState();
}

class _PhaseScreenState extends State<PhaseScreen> {
  ProgramDoc? _doc;
  Json? _phase;
  final _name = TextEditingController();
  bool _busy = false;

  /// A phase saved in the programme: one whose settings open, and that
  /// can start.
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    final id = _phase?['id'] as String? ?? widget.id;
    _saved = id != null && doc.phase(id) != null;
    _phase = _saved ? doc.phase(id!) : doc.addPhase(copy.phases.newName);
    _name.text = _phase!['name'] as String;
    _doc = doc;
  }

  /// Set the programme with this phase as it is; true when it was.
  Future<bool> _store() async {
    _phase!['name'] = _name.text.trim();
    setState(() => _busy = true);
    final ok = await saveDocument(context, _doc!.doc);
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  Future<void> _save() async {
    if (await _store() && mounted) Navigator.pop(context);
  }

  /// The settings at [level], this phase stored first so they open on it.
  Future<void> _settings(SettingsLevel level) async {
    if (!await _store() || !mounted) return;
    await showSettings(context, level);
    await _load();
  }

  Future<void> _pickLift() async {
    final doc = _doc!;
    final lift = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final key in doc.trainedLifts())
              FlatRow(
                label: exerciseName(key),
                onTap: () => Navigator.pop(context, key),
              ),
          ],
        ),
      ),
    );
    if (lift != null) {
      await _settings(SettingsLevel.phase(_phase!['id'] as String, lift: lift));
    }
  }

  Future<void> _start() async {
    if (!await _store() || !mounted) return;
    await context.read<WorkoutProvider>().startPhase(
      phaseId: _phase!['id'] as String,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _remove() async {
    _doc!.phases.removeWhere((p) => p['id'] == _phase!['id']);
    setState(() => _busy = true);
    final ok = await saveDocument(context, _doc!.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  /// What settings change, in a few words: "5×5 · 3:00 rest", or none.
  static String _changes(Json? s, WeightUnit unit) {
    if (s == null || s.isEmpty) return copy.phases.noChanges;
    final rest = s['rest_seconds'] as num?;
    return [
      if (s['sets'] != null && s['reps'] != null)
        '${s['sets']}×${repsText(s['reps'])}'
      else ...[
        if (s['sets'] != null)
          copy.phases.setsN.replaceAll('{n}', '${s['sets']}'),
        if (s['reps'] != null)
          copy.phases.repsN.replaceAll('{n}', repsText(s['reps'])),
      ],
      if (rest != null)
        copy.phases.restN.replaceAll(
          '{rest}',
          '${rest ~/ 60}:${(rest % 60).toInt().toString().padLeft(2, '0')}',
        ),
      if (s['progression'] case final Json rule) ruleShort(rule, unit),
      if (s['scheme'] case final String scheme) scheme,
      if (s['warmups'] case final bool on)
        on ? copy.phases.warmupsOn : copy.phases.warmupsOff,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = copy.phases;
    final phase = _phase;
    if (phase == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final id = phase['id'] as String;
    final scale = phase['scale'] as num? ?? 1;
    final lifts = ((phase['lifts'] as Json?) ?? const {}).keys.toList();
    final unit = context.watch<SettingsProvider>().weightUnit;
    return Scaffold(
      appBar: AppBar(title: PageTitle(_name.text), actions: const [AiButton()]),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                FlatSection(
                  child: TextField(
                    controller: _name,
                    decoration: InputDecoration(
                      labelText: p.name,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                NumberRow(
                  label: p.weeksLabel,
                  value: phase['weeks'] as num,
                  min: 1,
                  max: 26,
                  onChanged: (v) => setState(() => phase['weeks'] = v.toInt()),
                ),
                NumberRow(
                  label: p.scaleLabel,
                  value: (scale * 100).round(),
                  min: 30,
                  max: 100,
                  step: 5,
                  show: (v) => '$v%',
                  onChanged: (v) => setState(() {
                    if (v >= 100) {
                      phase.remove('scale');
                    } else {
                      phase['scale'] = v / 100;
                    }
                  }),
                ),
                FlatHeading(p.changesHeading),
                ProgramLine(
                  label: p.everyLift,
                  labelWidth: 130,
                  value: _changes(phase['settings'] as Json?, unit),
                  quiet: (phase['settings'] as Json?)?.isEmpty ?? true,
                  onTap: () => _settings(SettingsLevel.phase(id)),
                ),
                for (final lift in lifts)
                  ProgramLine(
                    label: exerciseName(lift),
                    labelWidth: 130,
                    value: _changes(
                      (phase['lifts'] as Json)[lift] as Json?,
                      unit,
                    ),
                    onTap: () => _settings(SettingsLevel.phase(id, lift: lift)),
                  ),
                FlatRow(
                  icon: AppIcons.addCircle,
                  label: p.oneLift,
                  subtitle: _saved ? null : p.saveFirst,
                  onTap: _pickLift,
                ),
                if (_saved) ...[
                  FlatHeading(p.nowHeading),
                  FlatRow(
                    icon: AppIcons.play,
                    label: p.start,
                    subtitle: p.startSub,
                    onTap: _busy ? null : _start,
                  ),
                  FlatRow(
                    icon: AppIcons.delete,
                    label: p.remove,
                    onTap: _busy ? null : _remove,
                  ),
                ],
              ],
            ),
          ),
          SaveBar(onSave: _save, busy: _busy),
        ],
      ),
    );
  }
}
