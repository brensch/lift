/// A workout's supersets and circuits, by hand: lifts whose sets alternate,
/// each group with the rest after a round, as the guide's `groups` has
/// them. Nothing changes until Save.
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
import '../../widgets/template_row.dart' show SelectBox;
import 'rule_fields.dart';

Future<void> showSupersets(BuildContext context, String workoutId) async {
  final wp = context.read<WorkoutProvider>();
  final loaded = await documentForEditor(context);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/supersets'),
      builder: (_) => ChangeNotifierProvider.value(
        value: wp,
        child: SupersetsScreen(workoutId: workoutId, loaded: loaded),
      ),
    ),
  );
}

class SupersetsScreen extends StatefulWidget {
  final String workoutId;

  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const SupersetsScreen({super.key, required this.workoutId, this.loaded});

  @override
  State<SupersetsScreen> createState() => _SupersetsScreenState();
}

class _SupersetsScreenState extends State<SupersetsScreen>
    with Unsaved<SupersetsScreen> {
  @override
  Object? get editing => _doc?.doc;

  ProgramDoc? _doc;
  Json? _workout;
  bool _busy = false;

  /// Lifts ticked for a new group.
  final _picked = <String>[];
  bool _adding = false;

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

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json raw) {
    final doc = ProgramDoc(raw);
    _doc = doc;
    _workout = doc.workouts
        .where((w) => w['id'] == widget.workoutId)
        .firstOrNull;
    _workout?['groups'] ??= <dynamic>[];
    // None yet: straight to picking the first.
    _adding = _workout != null && _groups.isEmpty;
  }

  List<Json> get _groups => (_workout!['groups'] as List).cast<Json>();
  List<String> get _lifts => (_workout!['exercises'] as List).cast<String>();
  Set<String> get _grouped => {
    for (final g in _groups) ...(g['exercises'] as List).cast<String>(),
  };

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await saveDocument(context, _doc!.doc);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      await _load();
      if (mounted) setState(kept);
    }
  }

  /// What a superset is, from the title's info button.
  Future<void> _explain() => showModalBottomSheet<void>(
    context: context,
    routeSettings: const RouteSettings(name: 'sheet/supersets-info'),
    builder: (_) => SafeArea(
      child: SheetScroll(
        top: SheetTop(title: copy.rules.groupsHeading),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            0,
            FlatSection.margin,
            24,
          ),
          child: Text(
            copy.rules.groupsHint,
            style: TextStyle(fontSize: context.tokens.size.body),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final r = copy.rules;
    final t = context.tokens;
    final w = _workout;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: PageTitle(r.groupsHeading)),
            IconButton(
              tooltip: r.groupsInfo,
              onPressed: _explain,
              icon: Icon(AppIcons.info, size: t.size.title, color: t.muted),
            ),
          ],
        ),
        actions: const [AiButton()],
      ),
      body: w == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const LetAiDoIt(),
                      for (var i = 0; i < _groups.length; i++) ...[
                        FlatRow(
                          label: (_groups[i]['exercises'] as List)
                              .cast<String>()
                              .map(exerciseShortName)
                              .join(' + '),
                          trailing: IconButton(
                            tooltip: r.groupRemove,
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                setState(() => _groups.removeAt(i)),
                            icon: Icon(
                              AppIcons.delete,
                              size: 20,
                              color: t.error,
                            ),
                          ),
                        ),
                        NumberRow(
                          label: r.groupRest,
                          value: _groups[i]['rest_seconds'] as num? ?? 90,
                          min: 0,
                          max: 1800,
                          step: 15,
                          onChanged: (v) =>
                              setState(() => _groups[i]['rest_seconds'] = v),
                        ),
                      ],
                      if (!_adding && _lifts.length - _grouped.length >= 2)
                        FlatRow(
                          icon: AppIcons.addCircle,
                          label: r.groupAdd,
                          onTap: () => setState(() {
                            _adding = true;
                            _picked.clear();
                          }),
                        )
                      else if (_adding) ...[
                        for (final ex in _lifts)
                          if (!_grouped.contains(ex))
                            FlatRow(
                              label: exerciseName(ex),
                              chevron: false,
                              onTap: () => setState(
                                () => _picked.contains(ex)
                                    ? _picked.remove(ex)
                                    : _picked.add(ex),
                              ),
                              trailing: SelectBox(
                                selected: _picked.contains(ex),
                              ),
                            ),
                        FlatSection(
                          child: FilledButton(
                            onPressed: _picked.length < 2
                                ? null
                                : () => setState(() {
                                    // In the workout's order, as the
                                    // guide asks.
                                    _groups.add({
                                      'exercises': [
                                        for (final ex in _lifts)
                                          if (_picked.contains(ex)) ex,
                                      ],
                                      'rest_seconds': 90,
                                    });
                                    _adding = false;
                                  }),
                            child: Text(r.groupAdd),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy, edited: edited),
              ],
            ),
    );
  }
}
