/// The programme's configuration: what it sets, by version. Tabs for its
/// usual settings and each phase (the one running marked); on a phase's
/// tab the phase itself first (its name, weeks and weight, starting it,
/// removing it); then every lift and each lift on a line, dark where this
/// version sets something, grey where it borrows. A lift opens its own
/// page on this version, with a tab for each workout it is in. Then the
/// programme's rules and its muscles.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/dialogs/confirm_dialog.dart';
import '../../widgets/phase_strip.dart' show weeksText;
import '../../widgets/program_lines.dart';
import 'muscles_screen.dart';
import 'program_rules_screen.dart';
import 'rule_fields.dart';
import 'settings_screen.dart';

class ConfigurationScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  /// The phase whose tab it opens on; null: the one running, else the
  /// usual settings.
  final String? phase;

  const ConfigurationScreen({super.key, this.loaded, this.phase});

  @override
  State<ConfigurationScreen> createState() => _ConfigurationScreenState();
}

class _ConfigurationScreenState extends State<ConfigurationScreen> {
  ProgramDoc? _doc;
  bool _busy = false;

  /// The tab shown: a phase's id, or null for the usual settings.
  String? _tab;

  @override
  void initState() {
    super.initState();
    final status = context.read<WorkoutProvider>().phase;
    _tab =
        widget.phase ??
        (status == null || status.detour || status.phaseId.isEmpty
            ? null
            : status.phaseId);
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    _doc = doc;
    if (_tab != null && doc.phase(_tab!) == null) _tab = null;
  }

  /// Set the programme as it is now; read again when that is refused.
  Future<void> _store() async {
    setState(() => _busy = true);
    final ok = await saveDocument(context, _doc!.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) await _load();
  }

  Future<void> _open(Widget Function(Json? loaded) page) async {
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

  Future<void> _openSettings(SettingsLevel level) async {
    await showSettings(context, level);
    await _load();
  }

  /// `5×5 · 3:00`.
  static String _line(Json s) {
    final rest = (s['rest_seconds'] as num).toInt();
    return '${s['sets']}×${repsText(s['reps'])} · '
        '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}';
  }

  /// A line of settings on this tab: [level]'s, resolved, dark when
  /// [level] sets anything itself.
  Widget _row(
    ProgramDoc doc,
    String label,
    SettingsLevel level,
    Json resolved,
    WeightUnit unit,
  ) {
    final own = doc.settingsAt(level);
    return ProgramLine(
      label: label,
      labelWidth: 140,
      strongLabel: true,
      value: _line(resolved),
      quiet: !level.isDefaults && (own == null || own.isEmpty),
      detail: ruleShort(resolved['progression'] as Json, unit),
      onTap: () => _openSettings(level),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = copy.rules;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final status = context.watch<WorkoutProvider>().phase;
    final running = status == null || status.detour ? null : status.phaseId;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(r.configTitle),
        actions: const [AiButton()],
      ),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                const LetAiDoIt(),
                if (doc.phases.isNotEmpty)
                  VersionTabs(
                    tabs: [
                      (r.versionUsual, false),
                      for (final ph in doc.phases)
                        (ph['name'] as String, ph['id'] == running),
                    ],
                    selected: _tab == null
                        ? 0
                        : 1 + doc.phases.indexWhere((ph) => ph['id'] == _tab),
                    onSelect: (i) => setState(
                      () => _tab = i == 0
                          ? null
                          : doc.phases[i - 1]['id'] as String,
                    ),
                  ),
                if (_tab case final id?) ..._phaseRows(doc, id, running),
                ColumnHeads(
                  label: r.headLift,
                  value: _tab == null
                      ? r.versionUsual
                      : doc.phase(_tab!)!['name'] as String,
                  labelWidth: 140,
                ),
                _row(
                  doc,
                  r.settingsDefaultsTitle,
                  _tab == null
                      ? const SettingsLevel.defaults()
                      : SettingsLevel.phase(_tab!),
                  {
                    ...doc.defaults,
                    if (_tab != null)
                      ...?doc.phase(_tab!)!['settings'] as Json?,
                  },
                  unit,
                ),
                for (final key in doc.trainedLifts())
                  _row(
                    doc,
                    exerciseName(key),
                    _tab == null
                        ? SettingsLevel.lift(key)
                        : SettingsLevel.phase(_tab!, lift: key),
                    doc.resolved(key, phase: _tab),
                    unit,
                  ),
                if (doc.trainedLifts().isEmpty)
                  FlatSection(child: Text(r.liftsEmpty)),
                if (_tab case final id?)
                  FlatRow(
                    icon: AppIcons.delete,
                    label: copy.phases.remove,
                    onTap: _busy ? null : () => _remove(id),
                  ),
                FlatHeading(r.moreHeading),
                FlatRow(
                  icon: AppIcons.edit,
                  label: r.homeRow,
                  subtitle: r.homeRowSub,
                  onTap: () => _open((doc) => ProgramRulesScreen(loaded: doc)),
                ),
                FlatRow(
                  icon: AppIcons.bodyWeight,
                  label: copy.muscles.row,
                  subtitle: copy.muscles.rowSub,
                  onTap: () => _open((doc) => MusclesScreen(loaded: doc)),
                ),
              ],
            ),
    );
  }

  /// A phase's own lines: its name, weeks and weight, each changed in a
  /// sheet and kept at once; starting it now; removing it.
  List<Widget> _phaseRows(ProgramDoc doc, String id, String? running) {
    final p = copy.phases;
    final phase = doc.phase(id)!;
    final scale = phase['scale'] as num? ?? 1;
    return [
      ProgramLine(
        label: p.name,
        value: phase['name'] as String,
        onTap: () => _rename(phase),
      ),
      ProgramLine(
        label: p.weeksLabel,
        value: weeksText(phase['weeks'] as num),
        onTap: () => _number(
          p.weeksLabel,
          (phase['weeks'] as num).toInt(),
          min: 1,
          max: 26,
          show: weeksText,
          set: (v) => phase['weeks'] = v,
        ),
      ),
      ProgramLine(
        label: p.scaleLabel,
        value: '${(scale * 100).round()}%',
        quiet: scale >= 1,
        onTap: () => _number(
          p.scaleLabel,
          (scale * 100).round(),
          min: 30,
          max: 100,
          step: 5,
          show: (v) => '$v%',
          set: (v) =>
              v >= 100 ? phase.remove('scale') : phase['scale'] = v / 100,
        ),
      ),
      if (id != running)
        FlatRow(
          icon: AppIcons.play,
          label: p.start,
          subtitle: p.startSub,
          onTap: _busy ? null : () => _start(id),
        ),
    ];
  }

  Future<void> _rename(Json phase) async {
    final name = (await askText(
      context,
      title: copy.phases.name,
      initial: phase['name'] as String,
    )).trim();
    if (!mounted) return;
    if (name.isEmpty || name == phase['name']) return;
    setState(() => phase['name'] = name);
    await _store();
  }

  /// A number in a sheet, kept when it changed.
  Future<void> _number(
    String label,
    int value, {
    required int min,
    required int max,
    int step = 1,
    required String Function(int) show,
    required void Function(int) set,
  }) async {
    var picked = value;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTop(title: label),
              NumberRow(
                label: label,
                value: picked,
                min: min,
                max: max,
                step: step,
                show: (v) => show(v.toInt()),
                onChanged: (v) => setSheet(() => picked = v.toInt()),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == value || !mounted) return;
    setState(() => set(picked));
    await _store();
  }

  Future<void> _start(String id) async {
    setState(() => _busy = true);
    await context.read<WorkoutProvider>().startPhase(phaseId: id);
    if (mounted) setState(() => _busy = false);
  }

  /// Asked first: when it's the phase running, the core says where they
  /// go on from.
  Future<void> _remove(String id) async {
    final p = copy.phases;
    final name = _doc!.phase(id)?['name'] as String? ?? '';
    final next = jsonDecode(jsonEncode(_doc!.doc)) as Json;
    (next['phases'] as List).removeWhere((ph) => (ph as Json)['id'] == id);
    final problems = await context.read<WorkoutProvider>().checkProgramDocument(
      next,
    );
    if (!mounted) return;
    final moves = problems.where((q) => !q.error && q.path == 'phases');
    final ok = await confirmDialog(
      context,
      title: p.removeTitle.replaceAll('{name}', name),
      body: moves.isEmpty ? p.removeBody : moves.first.message,
      confirm: p.removeConfirm,
      cancel: p.removeCancel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _doc!.phases.removeWhere((ph) => ph['id'] == id);
      _tab = null;
    });
    await _store();
  }
}
