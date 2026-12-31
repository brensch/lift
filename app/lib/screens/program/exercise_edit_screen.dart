/// A lift of the person's own, or changing one: its name, how it's loaded
/// and what its number counts, its class (how its reps, rest and warmups
/// go), and what one working set counts for each muscle it trains. Saved
/// into the program's document, which the core checks.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/program_doc.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/choice.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/program_lines.dart';
import '../muscles/exercise_editor.dart';
import 'muscles_screen.dart';
import 'rule_fields.dart';
import '../../logic/exercises.dart';

/// Open the editor: for [exerciseKey], or a new lift when null, called
/// [name] to begin with. The lift's key when it was saved.
Future<String?> editExercise(
  BuildContext context, {
  String? exerciseKey,
  String name = '',
}) async {
  if (MuscleCatalog.small) {
    return openExerciseEditor(context, exerciseKey: exerciseKey, name: name);
  }
  final loaded = await documentForEditor(context);
  if (!context.mounted) return null;
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) =>
          ExerciseEditScreen(exerciseKey: exerciseKey, loaded: loaded),
    ),
  );
}

String equipmentName(String key) {
  final n = copy.exerciseEditor.equipmentNames;
  return switch (key) {
    'barbell' => n.barbell,
    'dumbbell' => n.dumbbell,
    'cable' => n.cable,
    'bodyweight' => n.bodyweight,
    'band' => n.band,
    'kettlebell' => n.kettlebell,
    'other' => n.other,
    _ => n.machine,
  };
}

String measureName(String key) {
  final n = copy.exerciseEditor.measureNames;
  return switch (key) {
    'seconds' => n.seconds,
    'metres' => n.metres,
    _ => n.reps,
  };
}

class ExerciseEditScreen extends StatefulWidget {
  final String? exerciseKey;

  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const ExerciseEditScreen({super.key, required this.exerciseKey, this.loaded});

  @override
  State<ExerciseEditScreen> createState() => _ExerciseEditScreenState();
}

class _ExerciseEditScreenState extends State<ExerciseEditScreen>
    with Unsaved<ExerciseEditScreen> {
  @override
  Object? get editing => _doc == null
      ? null
      : [
          _e,
          '$_weights',
          _name.text,
          _short.text,
          _description.text,
          _form.text,
        ];

  ProgramDoc? _doc;
  late Json _e;
  bool _busy = false;
  final _name = TextEditingController();
  final _short = TextEditingController();
  final _description = TextEditingController();
  final _form = TextEditingController();

  /// The app's own form cues for a built-in lift that has none of its own:
  /// shown to start from, and saved only once they are changed.
  String _appForm = '';

  bool get _isNew => widget.exerciseKey == null;

  /// The muscles and their shares, most first as loaded; new ones last.
  final List<(String, double)> _weights = [];

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _short, _description, _form]) {
      c.addListener(_typed);
    }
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
    _short.dispose();
    _description.dispose();
    _form.dispose();
    super.dispose();
  }

  /// Typing is a change: Save and back look again.
  void _typed() => setState(() {});

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    final found = widget.exerciseKey == null
        ? null
        : doc.exercise(widget.exerciseKey!);
    final e = found == null
        ? <String, dynamic>{'equipment': 'barbell', 'measure': 'reps'}
        : jsonCopy(found);
    final weights =
        ((e['weights'] as Json?) ?? {}).entries
            .map((w) => (w.key, (w.value as num).toDouble()))
            .toList()
          ..sort((a, b) => b.$2.compareTo(a.$2));
    _doc = doc;
    _e = e;
    _weights
      ..clear()
      ..addAll(weights);
    _name.text = e['name'] as String? ?? '';
    _short.text = e['short_name'] as String? ?? '';
    _description.text = e['description'] as String? ?? '';
    final ownForm = e['form'] as String? ?? '';
    _appForm = ownForm.isEmpty
        ? ExerciseCatalog.of(e['key'] as String? ?? '')?.form ?? ''
        : '';
    _form.text = ownForm.isEmpty ? _appForm : ownForm;
  }

  void _tell(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final doc = _doc!;
    final c = copy.exerciseEditor;
    final name = _name.text.trim();
    if (name.isEmpty) {
      _tell(c.nameNeeded);
      return;
    }
    final weights = {
      for (final (m, s) in _weights)
        if (s > 0) m: s,
    };
    if (weights.isEmpty) {
      _tell(c.musclesNeeded);
      return;
    }
    var short = _short.text.trim();
    if (short.isEmpty) short = name;
    if (short.length > 12) short = short.substring(0, 12).trim();
    final key =
        _e['key'] as String? ?? keyFor(name, (k) => doc.exercise(k) != null);
    _e
      ..['key'] = key
      ..['name'] = name
      ..['short_name'] = short
      ..['description'] = _description.text.trim()
      ..['weights'] = weights;
    // The app's cues left as they were stay the app's.
    final form = _form.text.trim();
    if (form.isEmpty || form == _appForm.trim()) {
      _e.remove('form');
    } else {
      _e['form'] = form;
    }
    // Only a dumbbell lift is done with one dumbbell.
    if (_e['equipment'] != 'dumbbell') _e.remove('one_dumbbell');
    doc.saveExercise(_e);
    setState(() => _busy = true);
    final ok = await saveDocument(context, doc.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context, key);
    } else {
      await _load();
      if (mounted) setState(kept);
    }
  }

  /// A muscle picked from a menu under [anchor], the row tapped.
  Future<void> _addMuscle(BuildContext anchor) async {
    final doc = _doc!;
    final have = {for (final (m, _) in _weights) m};
    final picked = await askChoice<String>(
      anchor,
      copy.exerciseEditor.addMuscle,
      selected: null,
      options: [
        for (final m in doc.muscles)
          if (!have.contains(m['key']))
            (
              m['key'] as String,
              m['name'] as String,
              regionName(m['region'] as String),
            ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _weights.add((picked, _weights.isEmpty ? 1.0 : 0.5)));
  }

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final c = copy.exerciseEditor;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(title: PageTitle(_isNew ? c.newTitle : c.editTitle)),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: _lines(doc),
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy, edited: edited),
              ],
            ),
    );
  }

  /// Each thing about the lift on a line, changed in a page.
  List<Widget> _lines(ProgramDoc doc) {
    final c = copy.exerciseEditor;
    return [
      _text(c.name, _name, 60),
      _text(c.shortName, _short, 12, unset: _name.text.trim()),
      _line(
        c.muscles,
        [
          for (final (m, sets) in _weights)
            '${_muscleName(doc, m)} ${shareText(sets)}',
        ].join(' · '),
        () => _editMuscles(doc),
      ),
      _choice(c.equipment, equipmentKeys, 'equipment', equipmentName),
      _choice(c.measure, measureKeys, 'measure', measureName),
      _flip(c.perSide, 'per_side', c.perSideDetail),
      if (_e['equipment'] == 'dumbbell') _flip(c.oneDumbbell, 'one_dumbbell'),
      if (_isNew) ?_like(doc),
      _text(c.description, _description, 500, lines: 4),
      _text(c.form, _form, 500, lines: 5),
    ];
  }

  static String _muscleName(ProgramDoc doc, String key) =>
      doc.muscle(key)?['name'] as String? ?? key;

  /// One line: [value], or that there is none yet.
  Widget _line(
    String label,
    String value,
    VoidCallback onTap, {
    bool quiet = false,
  }) => ProgramLine(
    label: label,
    labelWidth: 120,
    value: value.isEmpty ? copy.rules.none : value,
    quiet: quiet || value.isEmpty,
    onTap: onTap,
  );

  /// Words typed in a page; [unset] is what stands in for none.
  Widget _text(
    String label,
    TextEditingController field,
    int most, {
    int lines = 1,
    String unset = '',
  }) {
    final text = field.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return _line(label, text.isEmpty ? unset : text, () async {
      final typed = await askText(
        context,
        title: label,
        initial: field.text,
        maxLength: most,
        lines: lines,
      );
      if (mounted) field.text = typed;
    }, quiet: text.isEmpty);
  }

  Widget _choice(
    String label,
    List<String> keys,
    String field,
    String Function(String) name,
  ) => ChoiceLine<String>(
    label: label,
    labelWidth: 120,
    selected: _e[field] as String? ?? keys.first,
    options: [for (final k in keys) (k, name(k), '')],
    onPicked: (picked) => setState(() => _e[field] = picked),
  );

  /// On or off, set on the line itself.
  Widget _flip(String label, String field, [String? detail]) {
    final on = _e[field] == true;
    return ChoiceLine<bool>(
      label: label,
      labelWidth: 120,
      selected: on,
      options: [(true, copy.rules.on, ''), (false, copy.rules.off, '')],
      detail: on ? detail : null,
      onPicked: (now) => setState(() {
        if (now) {
          _e[field] = true;
        } else {
          _e.remove(field);
        }
      }),
    );
  }

  /// A new lift's settings, from a lift it's done like: a heavy barbell
  /// lift, an accessory (the programme's), or a bodyweight lift.
  Widget? _like(ProgramDoc doc) {
    final c = copy.exerciseEditor;
    final likes = [
      for (final key in const ['squat', 'barbell_curl', 'pull_up'])
        if (doc.exercise(key) != null) key,
    ];
    if (likes.isEmpty) return null;
    final own = jsonEncode(_e['settings']);
    final now = likes
        .where((k) => jsonEncode(doc.exercise(k)!['settings']) == own)
        .firstOrNull;
    return Choice<String>(
      title: c.likeHeading,
      selected: now,
      options: [
        for (final key in likes)
          (key, exerciseName(key), _settingsLine(doc.resolved(key))),
      ],
      valueStart: FlatSection.margin + 120,
      onPicked: (picked) => setState(() {
        final settings = doc.exercise(picked)!['settings'];
        if (settings == null) {
          _e.remove('settings');
        } else {
          _e['settings'] = jsonCopy(settings);
        }
      }),
      // Each has a line of what it sets: always the menu.
      row: (_, open) =>
          _line(c.likeHeading, now == null ? '' : exerciseName(now), open!),
    );
  }

  static String _settingsLine(Json s) {
    final rest = (s['rest_seconds'] as num).toInt();
    return copy.rules.settingsLine
        .replaceAll('{sets}', '${s['sets']}')
        .replaceAll('{reps}', repsText(s['reps']))
        .replaceAll(
          '{rest}',
          '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}',
        );
  }

  /// What one set counts for each muscle, and adding one.
  Future<void> _editMuscles(ProgramDoc doc) {
    final c = copy.exerciseEditor;
    final t = context.tokens;
    return editRows(
      context,
      c.musclesHeading,
      change: setState,
      rows: (_, set) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            0,
            FlatSection.margin,
            12,
          ),
          child: Text(
            c.musclesHint,
            style: TextStyle(fontSize: t.size.small, color: t.muted),
          ),
        ),
        for (final (i, (m, sets)) in _weights.indexed)
          _ShareRow(
            name: _muscleName(doc, m),
            sets: sets,
            onChanged: (v) => set(() => _weights[i] = (m, v)),
            onRemove: () => set(() => _weights.removeAt(i)),
          ),
        Builder(
          builder: (anchor) => FlatRow(
            icon: AppIcons.add,
            label: c.addMuscle,
            onTap: () async {
              await _addMuscle(anchor);
              if (mounted) set(() {});
            },
          ),
        ),
      ],
    );
  }
}

/// One muscle's share of a set: its name and the share, a slider under.
class _ShareRow extends StatelessWidget {
  final String name;
  final double sets;
  final ValueChanged<double> onChanged;
  final VoidCallback onRemove;

  const _ShareRow({
    required this.name,
    required this.sets,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(FlatSection.margin, 6, 4, 2),
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.bold,
                  ),
                ),
              ),
              Text(
                shareText(sets),
                style: t.mono(
                  TextStyle(fontSize: t.size.bodyLg, fontWeight: t.weight.bold),
                ),
              ),
              IconButton(
                tooltip: copy.exerciseEditor.removeMuscle,
                onPressed: onRemove,
                icon: const Icon(AppIcons.close),
              ),
            ],
          ),
          Slider(
            value: sets,
            divisions: 20,
            onChanged: (v) => onChanged((v * 20).round() / 20),
          ),
        ],
      ),
    );
  }
}
