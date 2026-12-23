/// Your data → From another app: a Strong, Hevy or StrongLifts export brought in. The
/// file is read on the phone; the core says what it holds and which of
/// the person's lifts each of its exercises is, the person changes what
/// they like, and its workouts join the history.
library;

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/account.pb.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../logic/exercises.dart';
import '../logic/utils.dart' show shortDate;
import '../logic/weight_units.dart' show formatWeight, kilogramsToPounds;
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/choice.dart';
import '../widgets/common/flat.dart';
import 'sort_lifts_screen.dart';

/// What one of the export's exercises becomes.
const _skip = '';
const _new = '+new';

class OtherAppImportScreen extends StatefulWidget {
  /// The export's text when another app shared it to Schlift; null to
  /// pick the file here.
  final String? csv;

  const OtherAppImportScreen({super.key, this.csv});

  @override
  State<OtherAppImportScreen> createState() => _OtherAppImportScreenState();
}

class _OtherAppImportScreenState extends State<OtherAppImportScreen> {
  String? _csv;
  late WeightUnit _unit;

  /// The person picked [_unit] (it holds whatever the file says), and the
  /// unit the file itself says, if it says one.
  bool _unitChosen = false;
  WeightUnit? _stated;
  PreviewImportResponse? _preview;

  /// Each exercise's choice, by its name in the export: a lift's key,
  /// [_new] or [_skip].
  final Map<String, String> _choice = {};
  bool _busy = false;
  String? _error;
  String? _done;

  @override
  void initState() {
    super.initState();
    _unit = context.read<SettingsProvider>().weightUnit;
    final shared = widget.csv;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (shared == null) {
        _pick();
      } else {
        _csv = shared;
        _read();
      }
    });
  }

  Future<void> _pick() async {
    final c = copy.appImport;
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'CSV',
          extensions: ['csv', 'txt'],
          mimeTypes: ['text/csv', 'text/comma-separated-values', 'text/plain'],
          uniformTypeIdentifiers: ['public.comma-separated-values-text'],
        ),
        // Some file apps label a CSV as anything.
        XTypeGroup(label: '*'),
      ],
    );
    if (file == null) {
      if (mounted && _csv == null) Navigator.pop(context);
      return;
    }
    final String csv;
    try {
      csv = utf8.decode(await file.readAsBytes());
    } on FormatException {
      setState(() => _error = c.notText);
      return;
    }
    _csv = csv;
    await _read();
  }

  /// What the file holds: its weights in [_unit] once picked, until then
  /// in the unit the file says (or [_unit]).
  Future<void> _read() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final preview = await context.read<WorkoutProvider>().previewImport(
        _csv!,
        _unit,
        unitChosen: _unitChosen,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _preview = preview;
        if (!_unitChosen && preview.unitGiven) _stated = preview.unit;
        for (final e in preview.exercises) {
          _choice.putIfAbsent(
            e.name,
            () => e.exercise.isNotEmpty ? e.exercise : _new,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _failed(e);
      });
    }
  }

  static String _failed(Object e) =>
      copy.appImport.failed.replaceAll('{error}', sayError(e));

  Future<void> _import() async {
    final preview = _preview!;
    final exercises = <String, String>{};
    final drafts = <ExerciseDraft>[];
    for (final e in preview.exercises) {
      final choice = _choice[e.name] ?? _skip;
      if (choice == _new) {
        drafts.add(e.draft);
        exercises[e.name] = e.draft.key;
      } else if (choice != _skip) {
        exercises[e.name] = choice;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = await context.read<WorkoutProvider>().importFile(
        _csv!,
        preview.unit,
        exercises,
        drafts,
        // In the unit the preview showed, whatever the file says.
        unitChosen: true,
      );
      if (!mounted) return;
      final said = copy.appImport.done
          .replaceAll('{workouts}', '${done.workouts}')
          .replaceAll('{sets}', '${done.sets}');
      // Its lifts of their own, one by one, while it is fresh.
      if (unsortedLifts.isNotEmpty) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => SortLiftsScreen(done: said)),
        );
        return;
      }
      setState(() {
        _busy = false;
        _done = said;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _failed(e);
      });
    }
  }

  Future<void> _choose(ImportedExercise e) async {
    final c = copy.appImport;
    final picked = await pushPage<String>(
      context,
      page: (context) => FlatPage(
        title: e.name,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (e.exercise.isNotEmpty)
              FlatRow(
                label: c.asLift.replaceAll('{lift}', exerciseName(e.exercise)),
                onTap: () => Navigator.pop(context, e.exercise),
              ),
            FlatRow(
              label: c.chooseNew,
              subtitle: e.draft.name,
              onTap: () => Navigator.pop(context, _new),
            ),
            FlatRow(
              label: c.chooseOther,
              onTap: () async {
                final key = await pickLift(context);
                if (key != null && context.mounted) {
                  Navigator.pop(context, key);
                }
              },
            ),
            FlatRow(
              label: c.chooseSkip,
              onTap: () => Navigator.pop(context, _skip),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _choice[e.name] = picked);
  }

  String _choiceLine(ImportedExercise e) {
    final c = copy.appImport;
    final choice = _choice[e.name] ?? _skip;
    if (choice == _skip) return c.leftOut;
    if (choice == _new) return c.asNew.replaceAll('{lift}', e.draft.name);
    return c.asLift.replaceAll('{lift}', exerciseName(choice));
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.appImport;
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (_error != null) _Note(_error!, error: true),
                if (_done != null) _Note(_done!),
                if (preview == null && _error == null)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(child: Text(c.reading)),
                  ),
                if (preview != null && _done == null) ..._previewRows(preview),
              ],
            ),
          ),
          if (_done == null && preview != null && preview.workouts > 0)
            _ImportBar(onImport: _busy ? null : _import, busy: _busy),
        ],
      ),
    );
  }

  /// The file's heaviest set were its weights in [unit], in the unit the
  /// app shows: the wrong unit makes it plainly wrong.
  String _heaviestAs(PreviewImportResponse p, WeightUnit unit) {
    if (p.heaviestWeight <= 0) return '';
    final pounds = unit == WeightUnit.WEIGHT_UNIT_KG
        ? kilogramsToPounds(p.heaviestWeight)
        : p.heaviestWeight;
    return copy.appImport.unitHeaviest
        .replaceAll('{exercise}', p.heaviestExercise)
        .replaceAll(
          '{weight}',
          formatWeight(
            pounds,
            context.read<SettingsProvider>().weightUnit,
            includeUnit: true,
          ),
        )
        .replaceAll('{reps}', '${p.heaviestReps}');
  }

  static String _unitName(WeightUnit unit) => unit == WeightUnit.WEIGHT_UNIT_KG
      ? copy.appImport.unitKg
      : copy.appImport.unitLb;

  /// The units the file's weights could be in, each with its heaviest set
  /// as that unit reads it.
  List<ChoiceOption<WeightUnit>> _units(PreviewImportResponse p) {
    final c = copy.appImport;
    return [
      for (final unit in [WeightUnit.WEIGHT_UNIT_LB, WeightUnit.WEIGHT_UNIT_KG])
        (
          unit,
          unit == _stated
              ? c.unitStated.replaceAll('{unit}', _unitName(unit))
              : _unitName(unit),
          _heaviestAs(p, unit),
        ),
    ];
  }

  Future<void> _setUnit(WeightUnit picked) async {
    setState(() {
      _unit = picked;
      _unitChosen = true;
    });
    await _read();
  }

  List<Widget> _previewRows(PreviewImportResponse p) {
    final c = copy.appImport;
    final t = context.tokens;
    String date(int ms) {
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      return '${shortDate(d)} ${d.year}';
    }

    return [
      _Note(c.noAchievements),
      _Note(
        p.workouts == 0
            ? c.nothingNew
            : c.summary
                  .replaceAll('{source}', switch (p.source) {
                    'hevy' => 'Hevy',
                    'stronglifts' => 'StrongLifts',
                    _ => 'Strong',
                  })
                  .replaceAll('{workouts}', '${p.workouts}')
                  .replaceAll('{sets}', '${p.sets}')
                  .replaceAll('{from}', date(p.firstAtMs.toInt()))
                  .replaceAll('{to}', date(p.lastAtMs.toInt())),
      ),
      if (p.alreadyHere > 0)
        _Note(c.already.replaceAll('{n}', '${p.alreadyHere}')),
      // Every file: what it says can be wrong (StrongLifts' always says
      // kilograms), and the heaviest set under each shows which is.
      Choice<WeightUnit>(
        title: c.unitTitle,
        selected: p.unit,
        options: _units(p),
        onPicked: _setUnit,
        row: (toggle, open) => FlatRow(
          label: c.unitHeading.replaceAll('{unit}', _unitName(p.unit)),
          subtitle: _heaviestAs(p, p.unit),
          trailing: toggle,
          onTap: _busy ? null : open,
        ),
      ),
      if (p.exercises.isNotEmpty) ...[
        FlatHeading(c.exercisesHeading),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(
            c.exercisesHint,
            style: TextStyle(fontSize: t.size.small, color: t.muted),
          ),
        ),
        for (final e in p.exercises)
          FlatRow(
            label: e.name,
            subtitle: [
              _choiceLine(e),
              c.exerciseSub
                  .replaceAll('{sessions}', '${e.sessions}')
                  .replaceAll('{sets}', '${e.sets}'),
            ].join('\n'),
            onTap: _busy ? null : () => _choose(e),
          ),
      ],
      if (p.problems.isNotEmpty) ...[
        FlatHeading(c.problemsHeading),
        for (final problem in p.problems) _Note(problem),
      ],
    ];
  }
}

/// One of the person's lifts, picked from a searchable list: any, or
/// those [where] keeps.
Future<String?> pickLift(
  BuildContext context, {
  bool Function(CatalogExercise)? where,
}) => pushPage<String>(context, page: (_) => _LiftList(where: where));

class _LiftList extends StatefulWidget {
  final bool Function(CatalogExercise)? where;

  const _LiftList({this.where});

  @override
  State<_LiftList> createState() => _LiftListState();
}

class _LiftListState extends State<_LiftList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final lifts = [
      for (final e in exerciseCatalog)
        if ((widget.where?.call(e) ?? true) &&
            (q.isEmpty || e.name.toLowerCase().contains(q)))
          e,
    ];
    return FlatPage(
      title: copy.appImport.pickLift,
      scrolls: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search),
                hintText: copy.exercisePicker.searchHint,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final e in lifts)
                  FlatRow(
                    label: e.name,
                    onTap: () => Navigator.pop(context, e.key),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final bool error;

  const _Note(this.text, {this.error = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.body,
          color: error ? Theme.of(context).colorScheme.error : t.text,
          height: 1.35,
        ),
      ),
    );
  }
}

class _ImportBar extends StatelessWidget {
  final VoidCallback? onImport;
  final bool busy;

  const _ImportBar({required this.onImport, required this.busy});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.appImport;
    return DecoratedBox(
      decoration: BoxDecoration(border: RowLines(t.hairline, under: false)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: onImport,
              child: Text(
                busy ? c.importing : c.import,
                style: TextStyle(fontWeight: t.weight.heavy),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
