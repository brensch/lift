/// The workout editor, a page of its own: the name and its lifts in
/// order, as rows like Your workouts'. That is
/// the whole thing: sets, reps and weight are planned, not written here,
/// and the page shows none, so it opens whole. Tapping a lift opens its
/// settings in this workout (how it progresses, its sets, reps and rest,
/// your own numbers for it). Lifts done as a superset are joined by a line
/// down the left, as Home's card has them, and dragged as one; they are
/// ticked together, and their rest set, right here. Nothing here is
/// recorded until Save.
library;

import 'dart:convert' show jsonEncode;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/say_error.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../gen/copy.dart';
import '../../logic/exercises.dart';
import '../../logic/plan_text.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../logic/program_doc.dart';
import '../program/settings_screen.dart';
import '../program/rule_fields.dart' show NumberRow, saveDocument;
import '../../theme/theme_spec.dart';
import '../../widgets/exercise_picker.dart';
import '../../widgets/template_row.dart' show SelectBox;
import '../../theme/app_icons.dart';
import '../../widgets/dialogs/workout_sheet.dart';

/// Edit [template] (null: a new one): one of the program's workouts.
Future<void> showTemplateEditor(
  BuildContext context, {
  required WorkoutTemplate? template,
  required WorkoutProvider provider,
}) async {
  // Its supersets are in the programme's document: read first, so the page
  // opens whole.
  var groups = template == null ? <Json>[] : null;
  if (template != null) {
    try {
      groups = _groupsIn(await provider.programDocument(), template.id);
    } catch (e) {
      debugPrint('Reading the supersets failed: $e');
    }
  }
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/template-editor'),
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: _TemplateEditorSheet(template: template, groups: groups),
      ),
    ),
  );
}

/// Workout [id]'s supersets in the programme [doc].
List<Json> _groupsIn(Json doc, String id) => [
  for (final w in ProgramDoc(doc).workouts)
    if (w['id'] == id) ...((w['groups'] as List?) ?? const []).cast<Json>(),
];

/// One entry of the list: a lift, or the lifts of a superset.
class _Block {
  final List<String> lifts;

  /// The superset as the programme has it (its rest), but for its lifts.
  final Json group;

  _Block(this.lifts, [this.group = const {}]);

  bool get joined => lifts.length > 1;
  num? get rest => group['rest_seconds'] as num?;
  Json get json => {...group, 'exercises': lifts};
}

class _TemplateEditorSheet extends StatefulWidget {
  final WorkoutTemplate? template;

  /// Its supersets; null when they couldn't be read (they're then neither
  /// shown nor touched).
  final List<Json>? groups;

  const _TemplateEditorSheet({required this.template, required this.groups});

  @override
  State<_TemplateEditorSheet> createState() => _TemplateEditorSheetState();
}

class _TemplateEditorSheetState extends State<_TemplateEditorSheet> {
  late final TextEditingController _nameController;
  late List<_Block> _blocks;

  /// The lifts ticked for a superset; null while none is being made.
  Set<String>? _ticked;

  /// The saved workout's id, "" until it has one.
  late String _id = widget.template?.id ?? '';
  bool _isSaving = false;

  bool get _isNew => widget.template == null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.template?.name ?? '');
    _blocks = _blocksOf(widget.template?.exercises ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  List<String> get _exercises => [for (final b in _blocks) ...b.lifts];

  /// [exercises] as the list shows them: each superset's together, where
  /// its first lift is.
  List<_Block> _blocksOf(List<String> exercises) {
    final left = List.of(exercises);
    final blocks = <_Block>[];
    while (left.isNotEmpty) {
      final lift = left.first;
      final group = widget.groups
          ?.where((g) => (g['exercises'] as List).contains(lift))
          .firstOrNull;
      final lifts = group == null
          ? [lift]
          : [
              for (final l in (group['exercises'] as List).cast<String>())
                if (left.contains(l)) l,
            ];
      blocks.add(_Block(lifts, group ?? const {}));
      left.removeWhere(lifts.contains);
    }
    return blocks;
  }

  /// The lifts ticked made a superset, where the first of them is.
  void _join() {
    final ticked = _ticked!;
    final at = _blocks.indexWhere((b) => ticked.contains(b.lifts.first));
    setState(() {
      _blocks = [
        for (final (i, b) in _blocks.indexed)
          if (i == at)
            _Block(
              [
                for (final l in _exercises)
                  if (ticked.contains(l)) l,
              ],
              {'rest_seconds': 90},
            )
          else if (!ticked.contains(b.lifts.first))
            b,
      ];
      _ticked = null;
    });
  }

  void _replace(_Block block, List<_Block> by) => setState(
    () => _blocks = [
      for (final b in _blocks)
        if (identical(b, block)) ...by else b,
    ],
  );

  /// A superset's rest, and splitting it up.
  Future<void> _editSuperset(_Block block) async {
    final c = copy.templateEditor;
    var rest = block.rest;
    var split = false;
    await showModalBottomSheet<void>(
      context: context,
      routeSettings: const RouteSettings(name: 'sheet/superset'),
      builder: (sheet) => SafeArea(
        child: StatefulBuilder(
          builder: (_, redraw) => SheetScroll(
            top: SheetTop(
              title: block.lifts.map(exerciseShortName).join(' + '),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NumberRow(
                  label: c.supersetRest,
                  value: rest ?? 90,
                  min: 0,
                  max: 1800,
                  step: 15,
                  onChanged: (v) => redraw(() => rest = v),
                ),
                FlatRow(
                  label: c.supersetSplit,
                  chevron: false,
                  onTap: () {
                    split = true;
                    Navigator.pop(sheet);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (split) {
      _replace(block, [
        for (final l in block.lifts) _Block([l]),
      ]);
    } else if (rest != block.rest) {
      _replace(block, [
        _Block(block.lifts, {...block.group, 'rest_seconds': rest}),
      ]);
    }
  }

  /// Write the supersets on screen to the saved workout, if they aren't as
  /// it has them. True unless that failed (and was said).
  Future<bool> _saveGroups() async {
    if (widget.groups == null) return true;
    final doc = await context.read<WorkoutProvider>().programDocument();
    final groups = [
      for (final b in _blocks)
        if (b.joined) b.json,
    ];
    if (jsonEncode(groups) == jsonEncode(_groupsIn(doc, _id))) return true;
    ProgramDoc(doc).workouts.firstWhere((w) => w['id'] == _id)['groups'] =
        groups;
    if (!mounted) return false;
    return saveDocument(context, doc);
  }

  /// Another workout is called [name] (case and spaces aside): each has
  /// its own name.
  bool _taken(String name, {String? except}) =>
      context.read<WorkoutProvider>().templates.any(
        (t) =>
            t.id != except &&
            t.name.trim().toLowerCase() == name.trim().toLowerCase(),
      );

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _exercises.isEmpty || _isSaving) return;
    if (_taken(name, except: _id)) {
      _say(copy.templateEditor.nameTaken.replaceAll('{name}', name));
      return;
    }
    setState(() => _isSaving = true);
    try {
      final template = WorkoutTemplate()
        ..id = _id
        ..name = name
        // Dragged between the two on Your workouts; a new one starts out
        // of the favourites.
        ..inRotation = widget.template?.inRotation ?? false
        ..notes = widget.template?.notes ?? ''
        ..exercises.addAll(_exercises);
      final saved = await context.read<WorkoutProvider>().saveTemplate(
        template,
      );
      _id = saved.id;
      if (!mounted) return;
      if (await _saveGroups() && mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy.templateEditor.saveFailed.replaceAll('{error}', sayError(e)),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _addExercises() => showExercisePicker(
    context: context,
    already: _exercises.toSet(),
    onAdd: (picked) => setState(
      () => _blocks = [
        ..._blocks,
        for (final l in picked) _Block([l]),
      ],
    ),
  );

  /// How [exercise] is done in this workout; a workout not saved yet has
  /// the lift's usual settings.
  Future<void> _openLift(String exercise) => showSettings(
    context,
    _isNew
        ? SettingsLevel.lift(exercise)
        : SettingsLevel.inWorkout(widget.template!.id, exercise),
    onOverride: () => _editOverride(exercise),
  );

  Future<void> _editOverride(String exercise) async {
    final wp = context.read<WorkoutProvider>();
    final unit = context.read<SettingsProvider>().weightUnit;
    ExercisePlan? plan;
    try {
      // As this workout does it, in the list on screen.
      final planned = await wp.planTemplate(
        _exercises,
        templateId: widget.template?.id ?? '',
      );
      plan = planned.plans
          .where((p) => p.decision.exercise == exercise)
          .firstOrNull;
    } catch (e) {
      debugPrint('Template plan failed: $e');
    }
    plan ??= wp.planFor(exercise);
    if (plan == null || !mounted) return;
    await showOverrideSheet(context, plan: plan, unit: unit, provider: wp);
  }

  Widget _name(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(
      fontSize: t.size.titleLg,
      fontWeight: t.weight.bold,
      color: t.text,
    );
    return DecoratedBox(
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: TextField(
        controller: _nameController,
        textCapitalization: TextCapitalization.words,
        style: style,
        decoration: InputDecoration(
          hintText: copy.templateEditor.nameHint,
          hintStyle: style.copyWith(
            color: t.hint,
            fontWeight: t.weight.regular,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: FlatSection.margin,
            vertical: 14,
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.templateEditor;
    final ticked = _ticked;
    final canSave =
        _nameController.text.trim().isNotEmpty && _exercises.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(_isNew ? c.newTitle : c.editTitle),
        actions: const [AiButton()],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LetAiDoIt(),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _name(context),
                  if (_exercises.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(FlatSection.margin),
                      child: Text(
                        c.empty,
                        style: TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                    ),
                ],
              ),
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_ticked == null) ...[
                    FlatRow(
                      icon: AppIcons.add,
                      label: c.addExercises,
                      onTap: _addExercises,
                    ),
                    if (widget.groups != null &&
                        _blocks.where((b) => !b.joined).length > 1)
                      FlatRow(
                        icon: AppIcons.link,
                        label: c.superset,
                        subtitle: c.supersetSub,
                        chevron: false,
                        onTap: () => setState(() => _ticked = {}),
                      ),
                  ],
                ],
              ),
              itemCount: _blocks.length,
              // newIndex is already adjusted for the removed item.
              onReorderItem: (from, to) => setState(() {
                final next = List.of(_blocks);
                next.insert(to, next.removeAt(from));
                _blocks = next;
              }),
              itemBuilder: (context, index) {
                final block = _blocks[index];
                return _BlockRow(
                  key: ValueKey(block.lifts.first),
                  index: index,
                  block: block,
                  ticked: _ticked,
                  onTick: (lift) => setState(() {
                    if (!_ticked!.remove(lift)) _ticked!.add(lift);
                  }),
                  onOpen: _openLift,
                  onRemove: (lift) {
                    final left = [
                      for (final l in block.lifts)
                        if (l != lift) l,
                    ];
                    _replace(block, [
                      if (left.isNotEmpty)
                        _Block(left, left.length > 1 ? block.group : const {}),
                    ]);
                  },
                  onSuperset: () => _editSuperset(block),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                8,
                FlatSection.margin,
                0,
              ),
              child: ticked == null
                  ? FilledButton(
                      onPressed: canSave && !_isSaving ? _save : null,
                      child: Text(c.save),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _ticked = null),
                            child: Text(c.supersetCancel),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            // At most 8 in one (the programme's rule).
                            onPressed: ticked.length < 2 || ticked.length > 8
                                ? null
                                : _join,
                            child: Text(c.supersetJoin),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One entry of the list: its drag handle, then its lift, or a superset's
/// lifts joined by a line down the left with its rest under them. Each lift
/// says what it trains and has a bin that takes it out; tapped, it opens
/// its settings. While a superset is being made, lone lifts have a tick box
/// instead.
class _BlockRow extends StatelessWidget {
  final int index;
  final _Block block;
  final Set<String>? ticked;
  final ValueChanged<String> onTick;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onRemove;
  final VoidCallback onSuperset;

  const _BlockRow({
    super.key,
    required this.index,
    required this.block,
    required this.ticked,
    required this.onTick,
    required this.onOpen,
    required this.onRemove,
    required this.onSuperset,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.templateEditor;
    final small = TextStyle(fontSize: t.size.small, color: t.muted);
    final ticking = ticked != null;

    Widget lift(String exercise) {
      final parts = ExerciseCatalog.of(exercise)?.bodyParts ?? const [];
      return InkWell(
        onTap: !ticking
            ? () => onOpen(exercise)
            : block.joined
            ? null
            : () => onTick(exercise),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exerciseName(exercise),
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.heavy,
                          color: t.text,
                        ),
                      ),
                      if (parts.isNotEmpty)
                        Text(
                          [
                            for (final p in parts) bodyPartLabels[p]!,
                          ].join(' · '),
                          style: small,
                        ),
                    ],
                  ),
                ),
                if (!ticking)
                  IconButton(
                    tooltip: c.removeLift,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onRemove(exercise),
                    icon: Icon(AppIcons.delete, size: 20, color: t.error),
                  )
                else if (!block.joined)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SelectBox(selected: ticked!.contains(exercise)),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.only(
          left: FlatSection.margin,
          right: FlatSection.margin - 8,
        ),
        decoration: BoxDecoration(border: RowLines(t.hairline)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReorderableDragStartListener(
                index: index,
                enabled: !ticking,
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(AppIcons.drag, color: t.muted),
                ),
              ),
              // A superset's line, as on Home's card.
              if (block.joined)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 10, 8),
                  child: SizedBox(
                    width: 3,
                    child: ColoredBox(color: t.primary),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final l in block.lifts) lift(l),
                    if (block.joined)
                      InkWell(
                        onTap: ticking ? null : onSuperset,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  block.rest == null
                                      ? c.supersetLine
                                      : c.supersetLineRest.replaceAll(
                                          '{rest}',
                                          '${block.rest}',
                                        ),
                                  style: small.copyWith(color: t.primary),
                                ),
                              ),
                              Icon(
                                AppIcons.edit,
                                size: t.size.bodyLg,
                                color: t.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Override sheet ───────────────────────────────────────────────────────────

/// Set your own weight and reps (and optionally sets) for one exercise, or
/// hand it back to the plan. An override follows the exercise everywhere —
/// templates hold no numbers — and the plan carries on from it.
Future<void> showOverrideSheet(
  BuildContext context, {
  required ExercisePlan plan,
  required WeightUnit unit,
  required WorkoutProvider provider,
}) {
  return showWorkoutSheet(
    context,
    provider: provider,
    name: 'sheet/override',
    child: _OverrideSheet(plan: plan, unit: unit),
  );
}

class _OverrideSheet extends StatefulWidget {
  final ExercisePlan plan;
  final WeightUnit unit;
  const _OverrideSheet({required this.plan, required this.unit});

  @override
  State<_OverrideSheet> createState() => _OverrideSheetState();
}

class _OverrideSheetState extends State<_OverrideSheet> {
  late final TextEditingController _weightController;
  late int _reps;
  late int _sets;
  // Off: the lift's rule, or the program's sets a lift, decides the sets.
  bool _fixSets = false;
  bool _isSaving = false;

  ExerciseDecision get _decision => widget.plan.decision;
  bool get _bodyweight =>
      widget.plan.equipment == EquipmentKind.EQUIPMENT_KIND_BODYWEIGHT;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: formatWeight(_decision.weight, widget.unit),
    );
    _reps = _decision.reps > 0 ? _decision.reps : _decision.repLow;
    _sets = _decision.sets;
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _write(Future<void> Function(WorkoutProvider wp) write) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await write(context.read<WorkoutProvider>());
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy.templateEditor.saveFailed.replaceAll('{error}', sayError(e)),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // A loaded lift needs a weight: blank or 0 would plan it at nothing.
  bool get _canSave =>
      _bodyweight || (parseDisplayWeight(_weightController.text) ?? 0) > 0;

  Future<void> _save() {
    final display = parseDisplayWeight(_weightController.text) ?? 0;
    return _write(
      (wp) => wp.setOverride(
        exercise: _decision.exercise,
        weightLb: _bodyweight
            ? 0
            : poundsFromDisplayWeight(display, widget.unit),
        reps: _reps,
        sets: _fixSets ? _sets : null,
      ),
    );
  }

  Future<void> _remove() =>
      _write((wp) => wp.removeOverride(_decision.exercise));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final o = copy.plan.override;
    final name = exerciseName(_decision.exercise);
    final reasons = reasonLines(_decision, widget.unit);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.sheetColor(context),
        borderRadius: context.tokens.brMd,
        border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 20,
        right: 20,
        top: 8,
      ),
      // Its own Material: the switch row paints on it, not under the panel.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: AppTheme.sheetHandle(context, inset: 20)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: context.tokens.size.subtitle,
                      fontWeight: context.tokens.weight.heavy,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            // The next plan, and why.
            Text(
              planLine(_decision, widget.unit),
              style: context.tokens.mono(
                TextStyle(
                  fontSize: context.tokens.size.body,
                  fontWeight: context.tokens.weight.bold,
                ),
              ),
            ),
            for (final line in reasons)
              Text(
                line,
                style: TextStyle(
                  fontSize: context.tokens.size.small,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              o.body,
              style: TextStyle(
                fontSize: context.tokens.size.small,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 16),
            if (!_bodyweight) ...[
              TextField(
                controller: _weightController,
                style: context.tokens.mono(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: o.weight,
                  suffixText: weightUnitSuffix(widget.unit),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
            ],
            _Stepper(
              label: o.reps,
              value: _reps,
              min: 1,
              max: 30,
              onChanged: (v) => setState(() => _reps = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _fixSets ? o.sets : o.setsAuto,
                style: TextStyle(
                  fontSize: context.tokens.size.body,
                  fontWeight: context.tokens.weight.bold,
                ),
              ),
              value: _fixSets,
              onChanged: (v) => setState(() => _fixSets = v),
            ),
            if (_fixSets)
              _Stepper(
                label: o.sets,
                value: _sets,
                min: 1,
                max: 8,
                onChanged: (v) => setState(() => _sets = v),
              ),
            const SizedBox(height: 16),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _isSaving || !_canSave ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        o.save,
                        style: TextStyle(
                          fontWeight: context.tokens.weight.heavy,
                          fontSize: context.tokens.size.bodyLg,
                        ),
                      ),
              ),
            ),
            if (widget.plan.overridden) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isSaving ? null : _remove,
                child: Text(o.remove),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: context.tokens.size.body,
              fontWeight: context.tokens.weight.bold,
            ),
          ),
        ),
        IconButton(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(AppIcons.removeCircle),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: context.tokens.mono(
              TextStyle(
                fontSize: context.tokens.size.bodyLg,
                fontWeight: context.tokens.weight.heavy,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(AppIcons.addCircle),
        ),
      ],
    );
  }
}
