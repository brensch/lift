/// The workout editor, a page of its own: the name, whether it's a
/// favourite, and its lifts in order, as rows like Your workouts'. That is
/// the whole thing: sets, reps and weight are planned, not written here,
/// and the page shows none, so it opens whole. Tapping a lift opens its
/// settings in this workout (how it progresses, its sets, reps and rest,
/// your own numbers for it). A saved workout's supersets are a page of
/// their own. Nothing here is recorded until Save.
library;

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
import '../../logic/program_doc.dart' show SettingsLevel;
import '../program/rule_fields.dart' show SwitchRow;
import '../program/settings_screen.dart';
import '../program/supersets_screen.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/exercise_picker.dart';
import '../../theme/app_icons.dart';
import '../../widgets/dialogs/workout_sheet.dart';

/// Edit [template] (null: a new one): one of the program's workouts.
Future<void> showTemplateEditor(
  BuildContext context, {
  required WorkoutTemplate? template,
  required WorkoutProvider provider,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/template-editor'),
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: _TemplateEditorSheet(template: template),
      ),
    ),
  );
}

class _TemplateEditorSheet extends StatefulWidget {
  final WorkoutTemplate? template;
  const _TemplateEditorSheet({required this.template});

  @override
  State<_TemplateEditorSheet> createState() => _TemplateEditorSheetState();
}

class _TemplateEditorSheetState extends State<_TemplateEditorSheet> {
  late final TextEditingController _nameController;
  late List<String> _exercises;
  // A new workout starts as a reserve.
  late bool _inRotation;
  bool _isSaving = false;

  bool get _isNew => widget.template == null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.template?.name ?? '');
    _exercises = List.of(widget.template?.exercises ?? const <String>[]);
    _inRotation = widget.template?.inRotation ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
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

  /// Save a copy of this workout as it is on screen, named for it and
  /// numbered ("Day A 2"), and go on editing the original.
  Future<void> _copy() async {
    final base = _nameController.text.trim().isEmpty
        ? widget.template?.name ?? ''
        : _nameController.text.trim();
    if (base.isEmpty || _exercises.isEmpty || _isSaving) return;
    var n = 2;
    while (_taken('$base $n')) {
      n++;
    }
    final name = '$base $n';
    setState(() => _isSaving = true);
    try {
      await context.read<WorkoutProvider>().saveTemplate(
        WorkoutTemplate()
          ..name = name
          ..inRotation = false
          ..notes = widget.template?.notes ?? ''
          ..exercises.addAll(_exercises),
      );
      // The copy is in the workouts: nothing to say.
    } catch (e) {
      if (mounted) {
        _say(copy.templateEditor.saveFailed.replaceAll('{error}', sayError(e)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _exercises.isEmpty || _isSaving) return;
    if (_taken(name, except: widget.template?.id)) {
      _say(copy.templateEditor.nameTaken.replaceAll('{name}', name));
      return;
    }
    setState(() => _isSaving = true);
    try {
      final template = WorkoutTemplate()
        ..id = widget.template?.id ?? ''
        ..name = name
        ..inRotation = _inRotation
        ..notes = widget.template?.notes ?? ''
        ..exercises.addAll(_exercises);
      await context.read<WorkoutProvider>().saveTemplate(template);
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

  void _addExercises() {
    showExercisePicker(
      context: context,
      initialSelected: _exercises.toSet(),
      onSave: (selected) {
        // Keep the existing order for retained exercises; append the newly
        // picked ones in catalog order.
        setState(
          () => _exercises = [
            ..._exercises.where(selected.contains),
            for (final info in exerciseCatalog)
              if (selected.contains(info.key) && !_exercises.contains(info.key))
                info.key,
          ],
        );
      },
    );
  }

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
    final canSave =
        _nameController.text.trim().isNotEmpty && _exercises.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(_isNew ? c.newTitle : c.editTitle),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: c.copy,
              onPressed: _isSaving ? null : _copy,
              icon: const Icon(AppIcons.copy),
            ),
          const AiButton(),
        ],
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
                  SwitchRow(
                    label: copy.rotation.switchLabel,
                    value: _inRotation,
                    onChanged: (v) => setState(() => _inRotation = v),
                  ),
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
                  FlatRow(
                    icon: AppIcons.add,
                    label: c.addExercises,
                    onTap: _addExercises,
                  ),
                  if (!_isNew && _exercises.length > 1)
                    FlatRow(
                      icon: AppIcons.multiplayer,
                      label: copy.rules.groupsHeading,
                      onTap: () => showSupersets(context, widget.template!.id),
                    ),
                ],
              ),
              itemCount: _exercises.length,
              // newIndex is already adjusted for the removed item.
              onReorderItem: (from, to) => setState(() {
                final next = List.of(_exercises);
                next.insert(to, next.removeAt(from));
                _exercises = next;
              }),
              itemBuilder: (context, index) {
                final exercise = _exercises[index];
                return _ExerciseRow(
                  key: ValueKey(exercise),
                  index: index,
                  exercise: exercise,
                  onTap: () => _openLift(exercise),
                  onRemove: () => setState(
                    () => _exercises = List.of(_exercises)..remove(exercise),
                  ),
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
              child: FilledButton(
                onPressed: canSave && !_isSaving ? _save : null,
                child: Text(c.save),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A lift of the workout: its drag handle, its name and what it trains,
/// and a bin that takes it out. Tap for its settings.
class _ExerciseRow extends StatelessWidget {
  final int index;
  final String exercise;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _ExerciseRow({
    super.key,
    required this.index,
    required this.exercise,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final parts = ExerciseCatalog.of(exercise)?.bodyParts ?? const [];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            6,
            FlatSection.margin - 8,
            6,
          ),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(AppIcons.drag, color: t.muted),
                ),
              ),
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
                        [for (final p in parts) bodyPartLabels[p]!].join(' · '),
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: copy.templateEditor.removeLift,
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: Icon(AppIcons.delete, size: 20, color: t.error),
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
