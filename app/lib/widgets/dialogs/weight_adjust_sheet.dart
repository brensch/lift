/// The edit sheet for an exercise mid-workout: its weight, reps and how many
/// sets for the rest of this workout, or remove it. Warmups regenerate for the new
/// weight automatically. The change is recorded in the workout's weight
/// log; the next plan reads what was lifted.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../lift_guide.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercise_blocks.dart';
import '../../logic/exercises.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../plate_visualization.dart';
import '../../theme/app_theme.dart';
import '../common/flat.dart';
import '../common/weight_selector.dart';
import 'confirm_dialog.dart';
import 'workout_sheet.dart';
import '../../theme/theme_spec.dart';
import '../../theme/app_icons.dart';

/// Open the edit sheet for [block] of the live workout; its bin asks before
/// removing the exercise. The pencil on the exercise and the one by the
/// weight in the status box both come here.
void editExercise(
  BuildContext context,
  WorkoutProvider wp,
  ExerciseBlock block,
) {
  showWeightAdjustSheet(
    context,
    block: block,
    provider: wp,
    onDelete: () async {
      final confirmed = await showDeleteExerciseDialog(
        context,
        exerciseName(block.exercise),
      );
      if (confirmed != true || !context.mounted) return;
      unawaited(wp.removeExercise(block.exercise));
    },
  );
}

Future<void> showWeightAdjustSheet(
  BuildContext context, {
  required ExerciseBlock block,
  required WorkoutProvider provider,
  required VoidCallback onDelete,
}) {
  return showWorkoutSheet(
    context,
    provider: provider,
    child: _WeightAdjustSheet(block: block, onDelete: onDelete),
  );
}

class _WeightAdjustSheet extends StatefulWidget {
  final ExerciseBlock block;
  final VoidCallback onDelete;
  const _WeightAdjustSheet({required this.block, required this.onDelete});

  @override
  State<_WeightAdjustSheet> createState() => _WeightAdjustSheetState();
}

class _WeightAdjustSheetState extends State<_WeightAdjustSheet> {
  /// The working weight (lb) and reps being edited.
  late double _weight;
  late int _reps;
  late final double _startWeight;
  late final int _startReps;

  /// How many working sets it has in all, and how many of them are done:
  /// it can't have fewer than those. 0 while it is still ramping: there
  /// are no working sets to count yet.
  late int _sets;
  late final int _startSets;
  late final int _doneSets;
  bool _isSaving = false;

  /// The warmup in hand as it would be at [_weight], from the core; null
  /// until the selector has moved (and when there is no such warmup).
  double? _previewWarmupLb;

  /// The selector moved to [lb]: ask the core what the warmup in hand
  /// becomes. Only the answer for the weight still on show is kept.
  Future<void> _setWeight(double lb) async {
    setState(() => _weight = lb);
    // One question to the core at a time. A slider passes through dozens of
    // weights a second: asking about each queued them up behind the finger.
    // While one is out, only the latest weight is remembered and asked next.
    if (_previewing) return;
    _previewing = true;
    try {
      final wp = context.read<WorkoutProvider>();
      while (mounted) {
        final asked = _weight;
        final preview = await wp.previewSetInHand(widget.block.exercise, asked);
        if (!mounted) return;
        // An answer that couldn't be had leaves the last one on show.
        if (preview != null) setState(() => _previewWarmupLb = preview);
        if (_weight == asked) break;
      }
    } finally {
      _previewing = false;
    }
  }

  bool _previewing = false;

  /// The sets the weight is read from: the working sets, or — mid-ramp,
  /// before any exist — the calibration rungs.
  List<ProposedSet> get _workingSets {
    final working = widget.block.workingSets.toList();
    return working.isNotEmpty ? working : widget.block.calibrationSets.toList();
  }

  @override
  void initState() {
    super.initState();
    final sets = _workingSets;
    _weight = sets.isEmpty ? 0 : sets.last.targetWeight.toDouble();
    final working = widget.block.workingSets.toList();
    // The reps the row shows: the working sets', or mid-ramp the rung's.
    // A ramp's reps are its own and the working sets' come from where it
    // settles, so this sheet shows no reps to change until then.
    _reps = sets.isEmpty ? 0 : sets.last.targetReps;
    _startWeight = _weight;
    _startReps = _reps;
    final wp = context.read<WorkoutProvider>();
    _sets = working.length;
    _startSets = _sets;
    _doneSets = working.where((s) => wp.isSetDone(s.id)).length;
  }

  /// At least one set, and never fewer than are already done.
  int get _minSets => _doneSets < 1 ? 1 : _doneSets;

  /// The most the core gives an exercise by hand (`MAX_WORKING_SETS`).
  static const _maxSets = 20;

  bool get _barbell =>
      context.read<WorkoutProvider>().equipmentOf(widget.block.exercise) ==
      EquipmentKind.EQUIPMENT_KIND_BARBELL;

  Dumbbells get _dumbbells =>
      context.read<WorkoutProvider>().dumbbellsOf(widget.block.exercise);

  bool get _dirty =>
      (_startWeight - _weight).abs() > 0.01 ||
      _startReps != _reps ||
      _startSets != _sets;

  /// This workout's remaining sets take the new numbers.
  Future<void> _apply() async {
    if (!_dirty || _isSaving) {
      if (mounted && !_isSaving) Navigator.pop(context);
      return;
    }
    setState(() => _isSaving = true);
    final wp = context.read<WorkoutProvider>();
    final exercise = widget.block.exercise;
    try {
      await wp.adjustExerciseWeight(
        exercise,
        _weight,
        // Mid-ramp there are no working sets' reps to give.
        targetReps: _startSets > 0 ? _reps : 0,
        sets: _sets == _startSets ? 0 : _sets,
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = exerciseName(widget.block.exercise);
    final unit = context.watch<SettingsProvider>().weightUnit;
    // The set in hand, when it is one of this exercise's warmups.
    final inHand = context.watch<WorkoutProvider>().doneTargetSet;
    final warmupNow =
        inHand != null &&
            inHand.warmup &&
            inHand.exercise == widget.block.exercise
        ? inHand
        : null;
    // What that warmup would weigh at the working weight on the selector,
    // as the core works it out; the warmup's own weight until it answers.
    final warmupLb =
        _previewWarmupLb ?? warmupNow?.targetWeight.toDouble() ?? 0;

    Widget stepper(
      String label,
      String value,
      VoidCallback onDown,
      VoidCallback onUp, {
      bool last = false,
    }) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          border: Border(
            right: last ? BorderSide.none : BorderSide(color: t.hairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(label),
            const SizedBox(height: 10),
            Row(
              children: [
                _StepButton(icon: AppIcons.remove, onTap: onDown),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: t.mono(
                        TextStyle(
                          fontSize: t.size.titleLg,
                          fontWeight: t.weight.bold,
                          color: t.text,
                        ),
                      ),
                    ),
                  ),
                ),
                _StepButton(icon: AppIcons.add, onTap: onUp),
              ],
            ),
          ],
        ),
      ),
    );

    return Container(
      color: AppTheme.sheetColor(context),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      // It scrolls when it is taller than the screen (two sections during a
      // warmup, on a short phone) rather than running off the bottom.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTheme.sheetHandle(context, gap: 0),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
              child: Row(
                children: [
                  Expanded(child: PageTitle(name)),
                  IconButton(
                    tooltip: copy.adjustWeight.removeTooltip,
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onDelete();
                    },
                    icon: Icon(AppIcons.delete, color: t.error),
                  ),
                ],
              ),
            ),
            // The lift's guide moving through a rep, for a lift that has
            // one.
            if (hasLiftGuide(widget.block.exercise))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: LiftGuide(exercise: widget.block.exercise, size: 150),
                ),
              ),
            // During a warmup the set in hand is not the one this sheet
            // sets: it says what the warmup is, then what it changes.
            // One line for it: "This warmup", its weight, the end of the
            // bar with its plates. The selector under it is the working sets.
            if (warmupNow != null) ...[
              FlatHeading(copy.adjustWeight.warmupNow),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: Row(
                  children: [
                    // The weight on the left; on the right the same block
                    // the selector has: the bar's end and the plates for
                    // each side, never changing size. No text is scaled to
                    // fit, so nothing shifts as the slider moves.
                    Expanded(
                      child: Text(
                        formatWeight(warmupLb, unit, includeUnit: true),
                        maxLines: 1,
                        softWrap: false,
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.headline,
                            fontWeight: t.weight.bold,
                            color: t.text,
                          ),
                        ),
                      ),
                    ),
                    if (_barbell && warmupLb > 0)
                      PlateSummary(weightLb: warmupLb)
                    else if (_dumbbells != Dumbbells.none && warmupLb > 0)
                      DumbbellSummary(
                        weightLb: warmupLb,
                        dumbbells: _dumbbells,
                      ),
                  ],
                ),
              ),
              FlatHeading(copy.adjustWeight.working),
            ],
            WeightSelector(
              weightLb: _weight,
              stepLb: context.read<WorkoutProvider>().weightStepOf(
                widget.block.exercise,
              ),
              barbell: _barbell,
              dumbbells: _dumbbells,
              topLine: warmupNow == null,
              onChanged: _setWeight,
            ),
            // Straight under the selector, whose last line is the one over
            // these: no second line, no gap. Not while ramping: the core
            // keeps a rung's reps, and the ramp decides the working sets'.
            if (_startSets > 0)
              Container(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Row(
                  children: [
                    stepper(
                      copy.adjustWeight.sets,
                      '$_sets',
                      () => setState(
                        () => _sets = (_sets - 1).clamp(_minSets, _maxSets),
                      ),
                      () => setState(
                        () => _sets = (_sets + 1).clamp(_minSets, _maxSets),
                      ),
                    ),
                    stepper(
                      copy.adjustWeight.reps,
                      '$_reps',
                      () => setState(() => _reps = (_reps - 1).clamp(1, 100)),
                      () => setState(() => _reps = (_reps + 1).clamp(1, 100)),
                      last: true,
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: _isSaving ? null : _apply,
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _dirty
                              ? copy.adjustWeight.save
                              : copy.adjustWeight.done,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A square − / + for the steppers.
class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _StepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: t.outline),
        borderRadius: t.brMd,
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: t.size.title, color: t.text),
        ),
      ),
    );
  }
}

/// Confirm removing an exercise's remaining sets from the session.
Future<bool> showDeleteExerciseDialog(
  BuildContext context,
  String exerciseName,
) => confirmDialog(
  context,
  title: copy.adjustWeight.removeTitle.replaceAll('{exercise}', exerciseName),
  body: copy.adjustWeight.removeBody,
  confirm: copy.adjustWeight.removeConfirm,
  cancel: copy.adjustWeight.removeCancel,
  destructive: true,
);
