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
import '../../theme/app_theme.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import 'muscles_screen.dart';
import 'rule_fields.dart';
import '../../logic/exercises.dart';

/// Open the editor: for [exerciseKey], or a new lift when null. The lift's
/// key when it was saved.
Future<String?> editExercise(
  BuildContext context, {
  String? exerciseKey,
}) async {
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

  Future<void> _addMuscle() async {
    final doc = _doc!;
    final have = {for (final (m, _) in _weights) m};
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: SheetScroll(
          top: AppTheme.sheetHandle(context, gap: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in doc.muscles)
                if (!have.contains(m['key']))
                  FlatRow(
                    label: m['name'] as String,
                    subtitle: regionName(m['region'] as String),
                    onTap: () => Navigator.pop(context, m['key'] as String),
                  ),
            ],
          ),
        ),
      ),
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
                    children: [
                      TextFieldRow(
                        controller: _name,
                        label: c.name,
                        maxLength: 60,
                      ),
                      TextFieldRow(
                        controller: _short,
                        label: c.shortName,
                        maxLength: 12,
                      ),
                      ..._muscles(doc),
                      ..._choices(
                        c.equipment,
                        equipmentKeys,
                        'equipment',
                        equipmentName,
                      ),
                      ..._choices(
                        c.measure,
                        measureKeys,
                        'measure',
                        measureName,
                      ),
                      SwitchRow(
                        label: c.perSide,
                        value: _e['per_side'] == true,
                        onChanged: (v) => setState(() => _e['per_side'] = v),
                      ),
                      if (_e['equipment'] == 'dumbbell')
                        SwitchRow(
                          label: c.oneDumbbell,
                          value: _e['one_dumbbell'] == true,
                          onChanged: (v) => setState(() {
                            if (v) {
                              _e['one_dumbbell'] = true;
                            } else {
                              _e.remove('one_dumbbell');
                            }
                          }),
                        ),
                      if (widget.exerciseKey == null) ..._likes(doc),
                      TextFieldRow(
                        controller: _description,
                        label: c.description,
                        maxLines: 4,
                        maxLength: 500,
                      ),
                      TextFieldRow(
                        controller: _form,
                        label: c.form,
                        maxLines: 5,
                        maxLength: 500,
                      ),
                    ],
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy, edited: edited),
              ],
            ),
    );
  }

  List<Widget> _choices(
    String heading,
    List<String> keys,
    String field,
    String Function(String) name,
  ) => [
    FlatHeading(heading),
    for (final k in keys)
      PickRow(
        label: name(k),
        sub: '',
        selected: (_e[field] ?? keys.first) == k,
        onTap: () => setState(() => _e[field] = k),
      ),
  ];

  /// A new lift's settings, from a lift it's done like: a heavy barbell
  /// lift, an accessory (the programme's), or a bodyweight lift.
  List<Widget> _likes(ProgramDoc doc) {
    final c = copy.exerciseEditor;
    final own = _e['settings'];
    return [
      FlatHeading(c.likeHeading),
      for (final key in const ['squat', 'barbell_curl', 'pull_up'])
        if (doc.exercise(key) != null)
          PickRow(
            label: c.likeLift.replaceAll('{lift}', exerciseName(key)),
            sub: _settingsLine(doc.resolved(key)),
            selected:
                jsonEncode(own) == jsonEncode(doc.exercise(key)!['settings']),
            onTap: () => setState(() {
              final settings = doc.exercise(key)!['settings'];
              if (settings == null) {
                _e.remove('settings');
              } else {
                _e['settings'] = jsonCopy(settings);
              }
            }),
          ),
    ];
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

  List<Widget> _muscles(ProgramDoc doc) {
    final c = copy.exerciseEditor;
    final t = context.tokens;
    return [
      FlatHeading(c.musclesHeading),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          10,
          FlatSection.margin,
          4,
        ),
        child: Text(
          c.musclesHint,
          style: TextStyle(fontSize: t.size.small, color: t.muted),
        ),
      ),
      for (var i = 0; i < _weights.length; i++)
        _ShareRow(
          name:
              doc.muscle(_weights[i].$1)?['name'] as String? ?? _weights[i].$1,
          sets: _weights[i].$2,
          onChanged: (v) => setState(() => _weights[i] = (_weights[i].$1, v)),
          onRemove: () => setState(() => _weights.removeAt(i)),
        ),
      FlatRow(icon: AppIcons.add, label: c.addMuscle, onTap: _addMuscle),
    ];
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
