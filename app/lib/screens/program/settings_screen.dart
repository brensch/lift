/// A lift's settings at one level, by hand (the guide's Settings): the
/// programme's defaults, a phase, a lift's usual, or a lift in one
/// workout. Each setting is a row: its value, whose it is (this level's
/// own, or the level under it's), and what a running phase makes it now.
/// Tapped, its editor in a sheet: a change makes it this level's own;
/// "Use every lift's" gives it back to the level under. Nothing changes
/// until Save, which sets the program as a whole.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import 'rule_fields.dart';
import 'scheme_editor_screen.dart';

/// Open the settings at [level], the document read first.
Future<void> showSettings(
  BuildContext context,
  SettingsLevel level, {
  VoidCallback? onOverride,
}) async {
  final wp = context.read<WorkoutProvider>();
  final loaded = await documentForEditor(context);
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/settings-level'),
      builder: (_) => ChangeNotifierProvider.value(
        value: wp,
        child: SettingsScreen(
          level: level,
          onOverride: onOverride,
          loaded: loaded,
        ),
      ),
    ),
  );
}

class SettingsScreen extends StatefulWidget {
  final SettingsLevel level;

  /// Set this lift's own next numbers (the override sheet); no row if null.
  final VoidCallback? onOverride;

  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const SettingsScreen({
    super.key,
    required this.level,
    this.onOverride,
    this.loaded,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ProgramDoc? _doc;
  final _tempo = TextEditingController();
  bool _busy = false;

  /// Bumped on every change, for an open editor sheet to show it.
  final _changed = ValueNotifier(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _changed.value++;
  }

  SettingsLevel get _level => widget.level;

  /// A lift's usual settings: where its tempo, per side and own layout are.
  bool get _usual =>
      _level.lift != null && _level.workout == null && _level.phase == null;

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
    _tempo.dispose();
    _changed.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    _doc = doc;
    if (_usual) {
      _tempo.text = doc.exercise(_level.lift!)?['tempo'] as String? ?? '';
    }
  }

  Future<void> _save() async {
    final doc = _doc!;
    if (_usual) doc.exercise(_level.lift!)!['tempo'] = _tempo.text.trim();
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      await _load();
    }
  }

  /// The phase running, whose settings a workout's lift sits over.
  String? _runningPhase(ProgramDoc doc) {
    final id = context.read<WorkoutProvider>().phase?.phaseId;
    return id != null && doc.phase(id) != null ? id : null;
  }

  /// The levels over this one in force now, first first: for a lift's
  /// usual settings or every lift's, the running phase's (a deload now
  /// changes only the weight).
  List<SettingsLevel> _above(ProgramDoc doc) {
    final phase = _runningPhase(doc);
    if (phase == null || context.read<WorkoutProvider>().phase!.detour) {
      return const [];
    }
    final lift = _level.lift;
    if (_level.isDefaults) return [SettingsLevel.phase(phase)];
    if (_level.workout != null || _level.phase != null) return const [];
    return [SettingsLevel.phase(phase, lift: lift), SettingsLevel.phase(phase)];
  }

  /// What a level over this one makes [field] now, and that level; null
  /// when none does.
  (Object, SettingsLevel)? _over(ProgramDoc doc, String field) {
    for (final level in _above(doc)) {
      if (doc.settingsAt(level)?[field] case final Object value) {
        return (value, level);
      }
    }
    return null;
  }

  String _title(ProgramDoc doc) {
    final r = copy.rules;
    final lift = _level.lift;
    if (_level.isDefaults) return r.settingsDefaultsTitle;
    if (_level.workout != null) {
      return r.settingsInWorkoutTitle
          .replaceAll('{lift}', exerciseName(lift!))
          .replaceAll(
            '{workout}',
            doc.workout(_level.workout!)?['name'] as String? ?? '',
          );
    }
    if (_level.phase != null) {
      final phase = doc.phase(_level.phase!)?['name'] as String? ?? '';
      return lift == null
          ? r.settingsPhaseTitle.replaceAll('{phase}', phase)
          : r.settingsInPhaseTitle
                .replaceAll('{lift}', exerciseName(lift))
                .replaceAll('{phase}', phase);
    }
    return exerciseName(lift!);
  }

  String _hint() {
    final r = copy.rules;
    if (_level.isDefaults) return r.settingsDefaultsHint;
    if (_level.workout != null) return r.settingsInWorkoutHint;
    if (_level.phase != null) return r.settingsPhaseHint;
    return r.settingsLiftHint;
  }

  /// Where a setting from [level] comes from, in words.
  String _levelName(ProgramDoc doc, SettingsLevel level) {
    final r = copy.rules;
    if (level.isDefaults) return r.levelDefaults;
    if (level.phase != null) {
      return doc.phase(level.phase!)?['name'] as String? ?? '';
    }
    return r.levelUsual;
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(title: PageTitle(doc == null ? '' : _title(doc))),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const LetAiDoIt(),
                      FlatSection(
                        child: Text(
                          _hint(),
                          style: TextStyle(
                            fontSize: context.tokens.size.small,
                            color: context.tokens.muted,
                          ),
                        ),
                      ),
                      ..._phaseRows(context, doc),
                      if (widget.onOverride != null)
                        FlatRow(
                          icon: AppIcons.edit,
                          label: copy.rules.liftOverride,
                          subtitle: copy.rules.liftOverrideSub,
                          onTap: widget.onOverride,
                        ),
                      ..._fields(context, doc),
                      if (_usual) ..._other(context, doc),
                      if (_level.workout != null)
                        FlatRow(
                          icon: AppIcons.edit,
                          label: copy.rules.usualRow,
                          subtitle: copy.rules.usualRowSub,
                          onTap: () => showSettings(
                            context,
                            SettingsLevel.lift(_level.lift!),
                          ).then((_) => _load()),
                        ),
                    ],
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy),
              ],
            ),
    );
  }

  /// With a phase running over this level: that it is, and (for a lift)
  /// the way to what it does to this lift.
  List<Widget> _phaseRows(BuildContext context, ProgramDoc doc) {
    final above = _above(doc);
    if (above.isEmpty) return const [];
    final r = copy.rules;
    final t = context.tokens;
    final id = above.last.phase!;
    final name = _levelName(doc, above.last);
    final lift = _level.lift;
    return [
      FlatSection(
        child: Text(
          r.phaseRunning.replaceAll('{phase}', name),
          style: TextStyle(
            fontSize: t.size.small,
            fontWeight: t.weight.bold,
            color: t.primary,
          ),
        ),
      ),
      if (lift != null)
        FlatRow(
          icon: AppIcons.clock,
          label: r.phaseLiftRow
              .replaceAll('{lift}', exerciseName(lift))
              .replaceAll('{phase}', name),
          subtitle: r.phaseLiftRowSub,
          onTap: () => showSettings(
            context,
            SettingsLevel.phase(id, lift: lift),
          ).then((_) => _load()),
        ),
    ];
  }

  List<Widget> _fields(BuildContext context, ProgramDoc doc) {
    final r = copy.rules;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final below = doc.below(_level, phase: _runningPhase(doc));
    final here = doc.settingsAt(_level) ?? const <String, dynamic>{};
    // What each setting is: here, or from the level under it.
    Object? value(String f) => here[f] ?? doc.from(f, below).$1;
    final sets = (value('sets') as num).toInt();
    final reps = value('reps');
    return [
      _field(
        doc,
        below,
        'sets',
        r.sets,
        (v) => '$v',
        () => [
          NumberRow(
            label: r.sets,
            value: here['sets'] as num,
            min: 1,
            max: 20,
            onChanged: (v) => _set('sets', v.toInt()),
          ),
        ],
      ),
      _field(doc, below, 'reps', r.reps, repsText, () {
        final (low, high) = repRange(here['reps']);
        return [
          NumberRow(
            label: r.repLow,
            value: low,
            min: 1,
            max: high,
            onChanged: (v) => _set('reps', repsValue(v.toInt(), high)),
          ),
          NumberRow(
            label: r.repHigh,
            value: high,
            min: low,
            max: 100,
            onChanged: (v) => _set('reps', repsValue(low, v.toInt())),
          ),
        ];
      }),
      _field(
        doc,
        below,
        'rest_seconds',
        r.rest,
        (v) => _clock((v as num).toInt()),
        () => [
          NumberRow(
            label: r.rest,
            value: here['rest_seconds'] as num,
            min: 0,
            max: 1800,
            step: 15,
            show: (v) => _clock(v.toInt()),
            onChanged: (v) => _set('rest_seconds', v.toInt()),
          ),
        ],
      ),
      _field(
        doc,
        below,
        'warmups',
        r.warmups,
        (v) => v == true ? r.on : r.off,
        () => [
          SwitchRow(
            label: r.warmups,
            value: here['warmups'] as bool,
            onChanged: (v) => _set('warmups', v),
          ),
        ],
      ),
      _field(
        doc,
        below,
        'progression',
        r.progressionHeading,
        (v) => ruleSentence(v as Json, sets, reps, unit),
        () => _progression(here['progression'] as Json, unit),
      ),
      _field(
        doc,
        below,
        'scheme',
        r.schemeHeading,
        (v) => _schemeLabel(v as String),
        () => _schemes(doc, here['scheme'] as String),
      ),
    ];
  }

  /// Whose a setting set at this level is, in words: "Squat's own".
  String _ownName(ProgramDoc doc) {
    final r = copy.rules;
    if (_level.workout != null) return r.ownWorkout;
    if (_level.phase != null) {
      return r.ownOf.replaceAll(
        '{name}',
        doc.phase(_level.phase!)?['name'] as String? ?? '',
      );
    }
    return r.ownOf.replaceAll(
      '{name}',
      exerciseName(_level.lift!).toLowerCase(),
    );
  }

  /// One setting as a row: what it is, whose, and what a running phase
  /// makes it now. Tapped, its editor.
  Widget _field(
    ProgramDoc doc,
    List<SettingsLevel> below,
    String field,
    String label,
    String Function(Object?) show,
    List<Widget> Function() controls,
  ) {
    final r = copy.rules;
    final t = context.tokens;
    final here = doc.settingsAt(_level)?[field];
    final (inherited, from) = doc.from(field, below);
    final set = here != null;
    final over = _over(doc, field);
    final whose = _level.isDefaults
        ? null
        : set
        ? _ownName(doc)
        : r.fromLevel.replaceAll('{level}', _levelName(doc, from));
    final now = over == null
        ? null
        : r.phaseNow
              .replaceAll('{phase}', _levelName(doc, over.$2))
              .replaceAll('{value}', show(over.$1));
    return InkWell(
      onTap: () => _edit(doc, field, label, inherited, from, show, controls),
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.hairline)),
        ),
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          12,
          FlatSection.margin - 4,
          12,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    show(set ? here : inherited),
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (whose != null)
                    Text(
                      whose,
                      style: TextStyle(fontSize: t.size.small, color: t.muted),
                    ),
                  if (now != null)
                    Text(
                      now,
                      style: TextStyle(
                        fontSize: t.size.small,
                        fontWeight: t.weight.bold,
                        color: t.primary,
                      ),
                    ),
                ],
              ),
            ),
            Icon(AppIcons.opensPage, size: 16, color: t.muted),
          ],
        ),
      ),
    );
  }

  /// [field]'s editor, in a sheet. Not set here, it starts as the level
  /// under has it and becomes this level's own only if it is changed.
  Future<void> _edit(
    ProgramDoc doc,
    String field,
    String label,
    Object? inherited,
    SettingsLevel from,
    String Function(Object?) show,
    List<Widget> Function() controls,
  ) async {
    final r = copy.rules;
    final wasSet = doc.settingsAt(_level)?[field] != null;
    if (!wasSet) {
      setState(() => doc.settingsFor(_level)[field] = jsonCopy(inherited));
    }
    final start = jsonEncode(doc.settingsAt(_level)?[field]);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => ListenableBuilder(
        listenable: _changed,
        builder: (_, _) {
          final own = doc.settingsAt(_level)?[field];
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
              ),
              child: ListView(
                shrinkWrap: true,
                children: [
                  FlatHeading(label),
                  if (own != null) ...controls(),
                  // Back to the level under, saying what that gives.
                  if (!_level.isDefaults && (wasSet || own == null))
                    FlatRow(
                      icon: AppIcons.refresh,
                      label: r.useLevel
                          .replaceAll('{level}', _levelName(doc, from))
                          .replaceAll('{value}', show(inherited)),
                      onTap: () {
                        setState(() => doc.unset(_level, field));
                        Navigator.pop(sheet);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    // Only looked at: still the level under's.
    if (!wasSet && jsonEncode(doc.settingsAt(_level)?[field]) == start) {
      setState(() => doc.unset(_level, field));
    }
  }

  void _set(String field, Object value) =>
      setState(() => _doc!.settingsFor(_level)[field] = value);

  static String _clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  List<Widget> _progression(Json rule, WeightUnit unit) {
    final r = copy.rules;
    final kind = rule['kind'] as String;
    final kinds = [
      ('estimated_max', r.kindEstimatedMax, r.kindEstimatedMaxSub),
      ('linear', r.kindLinear, r.kindLinearSub),
      ('double', r.kindDouble, r.kindDoubleSub),
      ('percent_of_max', r.kindPercentOfMax, r.kindPercentOfMaxSub),
      ('cycle', r.kindCycle, r.kindCycleSub),
      ('fixed', r.kindFixed, r.kindFixedSub),
    ];
    return [
      for (final (k, label, sub) in kinds)
        PickRow(
          label: label,
          sub: sub,
          selected: kind == k,
          onTap: () {
            if (k != kind) _set('progression', ProgramDoc.starter(k, rule));
          },
        ),
      if (kind == 'formula')
        PickRow(label: r.kindFormula, sub: r.kindFormulaSub, selected: true),
      ..._numbers(rule, unit),
    ];
  }

  /// The numbers of [rule]'s kind.
  List<Widget> _numbers(Json rule, WeightUnit unit) {
    final r = copy.rules;
    void set(String k, Object? v) => setState(() => rule[k] = v);
    num n(String k, num d) => rule[k] as num? ?? d;
    final metric = isMetricUnit(unit);
    String w(num v) => formatWeight(
      poundsFromDisplayWeight(v.toDouble(), unit),
      unit,
      includeUnit: false,
    );
    Widget weightRow(String k, String label, {bool zeroAuto = false}) =>
        NumberRow(
          label: label.replaceAll('{unit}', weightUnitSuffix(unit)),
          value: displayWeightFromPounds(n(k, 0).toDouble(), unit),
          min: 0,
          max: metric ? 500 : 1100,
          step: metric ? 2.5 : 5,
          show: (v) => zeroAuto && v == 0 ? '—' : w(v),
          onChanged: (v) => set(k, poundsFromDisplayWeight(v.toDouble(), unit)),
        );
    Widget percentRow(String k, String label, {num lowest = 5}) => NumberRow(
      label: label,
      value: (n(k, 0.5) * 100).round(),
      min: lowest,
      max: 100,
      step: 5,
      onChanged: (v) => set(k, v / 100),
    );
    return switch (rule['kind']) {
      'linear' => [
        weightRow('increment_lb', r.increment, zeroAuto: true),
        NumberRow(
          label: r.deloadAfter,
          value: n('deload_after_fails', 3),
          min: 0,
          max: 20,
          onChanged: (v) => set('deload_after_fails', v),
        ),
        percentRow('deload_factor', r.deloadTo, lowest: 50),
      ],
      'double' => [
        NumberRow(
          label: r.repStep,
          value: n('rep_step', 1),
          min: 1,
          max: 10,
          onChanged: (v) => set('rep_step', v),
        ),
        weightRow('increment_lb', r.increment, zeroAuto: true),
      ],
      'fixed' => [weightRow('weight_lb', r.weight)],
      'percent_of_max' => [percentRow('fraction', r.cycleFraction)],
      'cycle' => _cycleRows(rule),
      _ => const <Widget>[],
    };
  }

  List<Widget> _cycleRows(Json rule) {
    final r = copy.rules;
    final steps = (rule['steps'] as List).cast<Json>();
    return [
      for (var i = 0; i < steps.length; i++) ...[
        FlatRow(
          label: r.cycleStep.replaceAll('{n}', '${i + 1}'),
          trailing: steps.length > 1
              ? TextButton(
                  onPressed: () => setState(() => steps.removeAt(i)),
                  child: Text(r.removeStep),
                )
              : null,
        ),
        NumberRow(
          label: r.sets,
          value: steps[i]['sets'] as num,
          min: 1,
          max: 20,
          onChanged: (v) => setState(() => steps[i]['sets'] = v),
        ),
        NumberRow(
          label: r.reps,
          value: steps[i]['reps'] as num,
          min: 1,
          max: 100,
          onChanged: (v) => setState(() => steps[i]['reps'] = v),
        ),
        NumberRow(
          label: r.cycleFraction,
          value: ((steps[i]['fraction'] as num) * 100).round(),
          min: 5,
          max: 150,
          step: 5,
          onChanged: (v) => setState(() => steps[i]['fraction'] = v / 100),
        ),
      ],
      FlatRow(
        icon: AppIcons.addCircle,
        label: r.addStep,
        onTap: () =>
            setState(() => steps.add({'sets': 3, 'reps': 5, 'fraction': 0.8})),
      ),
    ];
  }

  String _schemeLabel(String name) {
    final n = copy.rules.schemeNames;
    return switch (name) {
      'straight' => n.straight,
      'top_backoff' => n.topBackoff,
      'plus_set' => n.plusSet,
      'pyramid' => n.pyramid,
      'drop_finish' => n.dropFinish,
      'myo' => n.myo,
      'cluster' => n.cluster,
      'emom' => n.emom,
      _ when _usual && name == ProgramDoc.ownSchemeName(_level.lift!) =>
        copy.rules.schemeOwn,
      _ => name,
    };
  }

  List<Widget> _schemes(ProgramDoc doc, String current) {
    final r = copy.rules;
    final straight = {
      'steps': [
        {'role': 'working', 'count': 'rest'},
      ],
    };
    final names = [
      'straight',
      ...doc.schemes.keys.where((n) => n != 'straight'),
    ];
    Json scheme(String name) => doc.schemes[name] as Json? ?? straight;
    return [
      for (final name in names)
        PickRow(
          label: _schemeLabel(name),
          sub: schemeSentence(scheme(name)),
          selected: current == name,
          onTap: () => _set('scheme', name),
        ),
      // A lift's own steps, kept as a layout of its own.
      if (_usual)
        FlatRow(
          icon: AppIcons.edit,
          label: r.schemeEdit,
          subtitle: schemeSentence(scheme(current)),
          onTap: () async {
            final steps = await editSchemeSteps(
              context,
              (scheme(current)['steps'] as List).cast<Json>(),
            );
            if (steps == null) return;
            final own = ProgramDoc.ownSchemeName(_level.lift!);
            setState(() {
              doc.schemes[own] = {'steps': steps};
              doc.settingsFor(_level)['scheme'] = own;
            });
          },
        ),
    ];
  }

  List<Widget> _other(BuildContext context, ProgramDoc doc) {
    final r = copy.rules;
    final ex = doc.exercise(_level.lift!)!;
    return [
      FlatHeading(r.otherHeading),
      FlatSection(
        child: TextField(
          controller: _tempo,
          decoration: InputDecoration(
            labelText: r.tempo,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      SwitchRow(
        label: r.perSide,
        value: ex['per_side'] as bool? ?? false,
        onChanged: (v) => setState(() => ex['per_side'] = v),
      ),
    ];
  }
}
