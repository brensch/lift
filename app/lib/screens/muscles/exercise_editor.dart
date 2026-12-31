/// An exercise of the person's own, or how they have one of the app's: its
/// name, the muscles it works, how it's loaded and counted, and its words.
/// Saved as the small edits an assistant would send, only what changed; for
/// an account that counts by small muscles (screens/program/
/// exercise_edit_screen.dart is the one before).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/clock.dart';
import '../../logic/exercises.dart';
import '../../logic/muscles.dart';
import '../../logic/program_doc.dart' show keyFor, measureKeys;
import '../../logic/rotation_text.dart' show joinList;
import '../../logic/say_error.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/choice.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/confirm_dialog.dart';
import '../../widgets/muscle_ticks.dart';
import '../../widgets/program_lines.dart';
import '../program/exercise_edit_screen.dart' show equipmentName, measureName;
import '../program/rule_fields.dart' show SaveBar, Unsaved;

const _equipment = {
  'barbell': EquipmentKind.EQUIPMENT_KIND_BARBELL,
  'dumbbell': EquipmentKind.EQUIPMENT_KIND_DUMBBELL,
  'machine': EquipmentKind.EQUIPMENT_KIND_MACHINE,
  'cable': EquipmentKind.EQUIPMENT_KIND_CABLE,
  'bodyweight': EquipmentKind.EQUIPMENT_KIND_BODYWEIGHT,
  'kettlebell': EquipmentKind.EQUIPMENT_KIND_KETTLEBELL,
  'band': EquipmentKind.EQUIPMENT_KIND_BAND,
  'other': EquipmentKind.EQUIPMENT_KIND_OTHER,
};

const _measures = {
  'reps': Measure.MEASURE_UNSPECIFIED,
  'seconds': Measure.MEASURE_SECONDS,
  'metres': Measure.MEASURE_METRES,
};

/// The key of [value] among [names], as the document says it.
String _keyOf<T>(Map<String, T> names, T value) =>
    names.entries.where((e) => e.value == value).firstOrNull?.key ??
    names.keys.first;

/// What loads an exercise, in words; '' when the core didn't say.
String equipmentOf(EquipmentKind kind) =>
    kind == EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED
    ? ''
    : equipmentName(_keyOf(_equipment, kind));

String measureOf(Measure measure) => measureName(_keyOf(_measures, measure));

/// The editor for [exerciseKey], or a new one called [name]. The key when it
/// was saved, or of the one there is already that they chose instead.
Future<String?> openExerciseEditor(
  BuildContext context, {
  String? exerciseKey,
  String name = '',
}) async {
  GetExerciseResponse? loaded;
  if (exerciseKey != null) {
    try {
      loaded = await context.read<WorkoutProvider>().service.getExercise(
        exerciseKey,
      );
    } catch (e) {
      if (context.mounted) _tell(context, sayError(e));
      return null;
    }
  }
  if (!context.mounted) return null;
  return pushPage<String>(
    context,
    name: 'page/exercise-editor',
    page: (_) => ExerciseEditor(loaded: loaded, name: name),
  );
}

void _tell(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// An exercise's fields as its document has them, by the name an edit calls
/// each.
Map<String, Object> _fieldsOf(ExerciseInfo e) => {
  'name': e.name,
  'short_name': e.shortName,
  'description': e.description,
  'form': e.form,
  // '' until it is picked.
  'equipment': kitOf(e) == EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED
      ? ''
      : _keyOf(_equipment, kitOf(e)),
  'measure': _keyOf(_measures, e.measure),
  'per_side': e.perSide,
  'one_dumbbell': e.oneDumbbell,
};

class ExerciseEditor extends StatefulWidget {
  /// The exercise as it is; null for a new one.
  final GetExerciseResponse? loaded;

  /// What a new one is called to begin with.
  final String name;

  const ExerciseEditor({super.key, this.loaded, this.name = ''});

  @override
  State<ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<ExerciseEditor>
    with Unsaved<ExerciseEditor> {
  late final ExerciseInfo? _was = widget.loaded?.exercise;

  /// One of the app's as the app has it; null for the person's own.
  late final ExerciseInfo? _apps = switch (widget.loaded) {
    final l? when l.hasApp() => l.app,
    final l? when l.exercise.builtin => l.exercise,
    _ => null,
  };

  late final Map<String, Object> _wasFields = _fieldsOf(_was ?? ExerciseInfo());
  late final Map<String, Object>? _appsFields = switch (_apps) {
    final apps? => _fieldsOf(apps),
    null => null,
  };

  late final Map<String, Object> _now = {
    ..._wasFields,
    if (_isNew) 'name': widget.name.trim(),
    // Only the name, cut: it goes where the name goes.
    if (_was != null && _was.shortName == _cut(_was.name)) 'short_name': '',
  };
  late final Amounts _works = _amounts(_was);

  static String _cut(String name) => name.characters.take(12).toString().trim();

  bool _busy = false;

  /// An exercise there is already that is called what this one is.
  String? _taken;

  bool get _isNew => _was == null;

  static Amounts _amounts(ExerciseInfo? e) => Amounts({
    for (final w in e?.trains ?? const <MuscleWeight>[]) w.muscle: w.sets,
  });

  @override
  Object? get editing => [_now, _sorted(_works)];

  static Object _sorted(Amounts a) =>
      (a.of.entries.map((e) => '${e.key} ${e.value}').toList()..sort());

  @override
  void initState() {
    super.initState();
    // What it opened with is what is unchanged, but for a name come from a
    // search, which is something to save.
    if (_isNew && widget.name.trim().isNotEmpty) {
      final name = _now['name']!;
      _now['name'] = '';
      edited;
      _now['name'] = name;
      _lookForName();
    } else {
      edited;
    }
  }

  String _text(String field) => (_now[field]! as String).trim();

  /// Whether another exercise is called this already, said under the name.
  Future<void> _lookForName() async {
    final name = _text('name');
    if (name.isEmpty || name == _wasFields['name']) {
      return setState(() => _taken = null);
    }
    String? taken;
    try {
      final would = await context.read<WorkoutProvider>().service.editProgram([
        if (_isNew)
          {
            'set': 'exercises[${_newKey()}]',
            // Only its name is asked about: any equipment will do.
            'value': {
              ..._document(),
              if (!_loaded) 'equipment': _equipment.keys.first,
            },
          }
        else
          {'set': 'exercises[${_was!.key}].name', 'value': name},
      ], check: true);
      taken = would.problems
          .where((p) => p.code == 'name_taken' && p.other.isNotEmpty)
          .firstOrNull
          ?.other;
    } catch (_) {
      // Saving says it.
    }
    if (mounted && name == _text('name')) setState(() => _taken = taken);
  }

  String _newKey() =>
      keyFor(_text('name'), (k) => ExerciseCatalog.of(k) != null);

  String get _shortName {
    final own = _text('short_name');
    return _cut(own.isEmpty ? _text('name') : own);
  }

  /// Whether its equipment is picked.
  bool get _loaded => _now['equipment'] != '';

  /// Whether it is done with one or two of something.
  bool get _dumbbell =>
      const {'dumbbell', 'kettlebell'}.contains(_now['equipment']);

  /// A new one whole.
  Map<String, Object> _document() => {
    'name': _text('name'),
    'short_name': _shortName,
    'equipment': _now['equipment']!,
    'trains': _works.of,
    'description': _text('description'),
    if (_text('form').isNotEmpty) 'form': _text('form'),
    if (_now['measure'] != 'reps') 'measure': _now['measure']!,
    if (_now['per_side'] == true) 'per_side': true,
    if (_dumbbell && _now['one_dumbbell'] == true) 'one_dumbbell': true,
  };

  /// What changed, a field at a time; one back to the app's as that.
  List<Map<String, Object?>> _edits() {
    if (_isNew) {
      return [
        {'set': 'exercises[${_newKey()}]', 'value': _document()},
      ];
    }
    final at = 'exercises[${_was!.key}]';
    final now = {
      ..._now,
      for (final field in ['name', 'description', 'form']) field: _text(field),
      'short_name': _shortName,
      if (!_dumbbell) 'one_dumbbell': false,
    };
    Map<String, Object?> edit(
      String field,
      Object value, {
      bool apps = false,
    }) =>
        apps ? {'unset': '$at.$field'} : {'set': '$at.$field', 'value': value};
    return [
      for (final MapEntry(:key, :value) in now.entries)
        if (value != _wasFields[key])
          edit(key, value, apps: value == _appsFields?[key]),
      if (!_works.sameAs(_amounts(_was)))
        edit('trains', _works.of, apps: _worksAsApps),
    ];
  }

  bool get _worksAsApps => _apps != null && _works.sameAs(_amounts(_apps));

  /// What it still lacks; null once it can be saved.
  String? get _needs {
    final c = copy.exerciseEditor;
    final needs = [
      if (_text('name').isEmpty) c.nameNeeded,
      if (_works.isEmpty) c.tickOne,
      if (!_loaded) c.equipmentNeeded,
    ];
    if (needs.isEmpty) return _works.worksOne ? null : c.tickMore;
    return joinList([
      for (final (i, need) in needs.indexed)
        i == 0 ? need : '${need[0].toLowerCase()}${need.substring(1)}',
    ]);
  }

  Future<void> _save() async {
    final key = _was?.key ?? _newKey();
    if (await _send(_edits()) && mounted) Navigator.pop(context, key);
  }

  /// [edits] made; false, and why said, when they weren't. The page keeps
  /// what was typed either way.
  Future<bool> _send(List<Map<String, Object?>> edits) async {
    if (edits.isEmpty) return true;
    final c = copy.exerciseEditor;
    setState(() => _busy = true);
    try {
      final wrong = await context.read<WorkoutProvider>().editProgram(edits);
      if (wrong.isEmpty) return true;
      if (mounted) {
        _tell(context, switch (wrong.first.code) {
          'name_taken' => c.nameTaken,
          'name' => c.nameNeeded,
          'no_muscles' => c.tickMore,
          'has_history' => c.hasHistory,
          _ => c.failed,
        });
      }
    } catch (e) {
      if (mounted) _tell(context, sayError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return false;
  }

  Future<void> _remove() async {
    final c = copy.exerciseEditor;
    final sure = await confirmDialog(
      context,
      title: c.removeTitle.replaceAll('{name}', _was!.name),
      body: c.removeBody,
      confirm: c.removeConfirm,
      cancel: c.cancel,
      destructive: true,
    );
    if (!sure || !mounted) return;
    final gone = await _send([
      {'remove': 'exercises[${_was.key}]'},
    ]);
    if (gone && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final c = copy.exerciseEditor;
    return Scaffold(
      appBar: AppBar(title: PageTitle(_isNew ? c.newTitle : c.editTitle)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: _lines()),
          ),
          SaveBar(onSave: _save, busy: _busy, edited: edited, needs: _needs),
        ],
      ),
    );
  }

  static const _label = 120.0;

  List<Widget> _lines() {
    final c = copy.exerciseEditor;
    return [
      _words(c.name, 'name', 60, prompt: c.nameNeeded, then: _lookForName),
      if (_taken case final taken?)
        FlatRow(
          label: c.exists.replaceAll('{name}', exerciseName(taken)),
          subtitle: _isNew ? c.existsUse : null,
          onTap: _isNew ? () => Navigator.pop(context, taken) : null,
        ),
      _line(
        c.muscles,
        _works.line,
        _tick,
        prompt: c.musclesPrompt,
        wraps: true,
        back: _apps == null || _worksAsApps
            ? null
            : () {
                final apps = _amounts(_apps);
                _works.of
                  ..clear()
                  ..addAll(apps.of);
              },
      ),
      ChoiceLine<String>(
        label: c.equipment,
        labelWidth: _label,
        selected: _loaded ? _now['equipment']! as String : null,
        prompt: c.equipmentPrompt,
        options: [for (final k in _equipment.keys) (k, equipmentName(k), '')],
        trailing: _back('equipment'),
        onPicked: (picked) => setState(() => _now['equipment'] = picked),
      ),
      ChoiceLine<String>(
        label: c.measure,
        labelWidth: _label,
        selected: _now['measure']! as String,
        options: [for (final k in measureKeys) (k, measureName(k), '')],
        trailing: _back('measure'),
        onPicked: (picked) => setState(() => _now['measure'] = picked),
      ),
      _flip(c.perSide, 'per_side', c.perSideDetail),
      if (_dumbbell)
        _flip(
          _now['equipment'] == 'kettlebell' ? c.oneKettlebell : c.oneDumbbell,
          'one_dumbbell',
        ),
      _words(c.whatItIs, 'description', 500, lines: 4),
      _words(c.howTo, 'form', 500, lines: 6),
      _words(c.shortName, 'short_name', 12, unset: _shortName),
      if (_was?.removable ?? false)
        FlatRow(
          icon: AppIcons.delete,
          label: c.remove,
          chevron: false,
          onTap: _busy ? null : _remove,
        ),
    ];
  }

  /// Back to the app's [field], at the line's end once it is another; null
  /// while it is the app's, or for the person's own.
  Widget? _back(String field, [VoidCallback? undo]) {
    final apps = _appsFields?[field];
    final now = field == 'short_name' ? _shortName : _now[field];
    if (undo == null && (apps == null || apps == now)) return null;
    return IconButton(
      tooltip: copy.exerciseEditor.schlifts,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 44),
      onPressed: () => setState(undo ?? () => _now[field] = apps!),
      icon: Icon(
        AppIcons.refresh,
        size: context.tokens.size.title,
        color: context.tokens.muted,
      ),
    );
  }

  Widget _line(
    String label,
    String value,
    VoidCallback onTap, {
    bool quiet = false,
    String? prompt,
    String field = '',
    VoidCallback? back,
    bool wraps = false,
  }) => ProgramLine(
    wraps: wraps,
    label: label,
    labelWidth: _label,
    value: value.isEmpty ? prompt ?? copy.exerciseEditor.optional : value,
    quiet: quiet || value.isEmpty,
    trailing: _back(field, back),
    onTap: onTap,
  );

  /// Words typed on a page of their own; [unset] stands in for none, or
  /// [prompt] asks for them.
  Widget _words(
    String label,
    String field,
    int most, {
    int lines = 1,
    String unset = '',
    String? prompt,
    VoidCallback? then,
  }) {
    final text = _text(field).replaceAll(RegExp(r'\s+'), ' ');
    return _line(
      label,
      text.isEmpty ? unset : text,
      () async {
        final typed = await askText(
          context,
          title: label,
          initial: _now[field]! as String,
          maxLength: most,
          lines: lines,
        );
        if (!mounted) return;
        setState(() => _now[field] = typed);
        then?.call();
      },
      quiet: text.isEmpty,
      prompt: prompt,
      field: field,
    );
  }

  /// On or off, set on the line itself.
  Widget _flip(String label, String field, [String? detail]) {
    final on = _now[field] == true;
    return ChoiceLine<bool>(
      label: label,
      labelWidth: _label,
      selected: on,
      options: [(true, copy.rules.on, ''), (false, copy.rules.off, '')],
      detail: on ? detail : null,
      trailing: _back(field),
      onPicked: (now) => setState(() => _now[field] = now),
    );
  }

  Future<void> _tick() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final done = _was == null
        ? 0
        : ExerciseCatalog.of(_was.key)?.lastDoneMs ?? 0;
    final week = Clock.nowMs() - const Duration(days: 7).inMilliseconds;
    return tickWorks(
      context,
      amounts: _works,
      onChanged: () => setState(() {}),
      note: done > week ? copy.exerciseEditor.worksPast : null,
    );
  }
}
