/// One set's sheet mid-workout, from a long press on its circle. A set to
/// do: its weight, reps and the rest after it, as many as you can, and
/// skipping (a warmup) or removing it. A done set: what was done, the rest
/// after it, and undoing it. And the rest running now, from a tap on the
/// band while resting: shorter, longer, or over.
library;

import 'package:fixnum/fixnum.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/clock.dart';
import '../../logic/exercises.dart';
import '../../logic/session_state.dart' show formatRestClock;
import '../../logic/set_labels.dart' show isAmrap;
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../common/flat.dart';
import '../common/weight_selector.dart';
import 'sheet_stepper.dart';
import 'workout_sheet.dart';

/// Open [set]'s sheet on the live workout.
Future<void> editSet(
  BuildContext context,
  WorkoutProvider wp,
  ProposedSet set,
) {
  return showWorkoutSheet(
    context,
    provider: wp,
    child: _SetEditSheet(set: set),
  );
}

class _SetEditSheet extends StatefulWidget {
  final ProposedSet set;
  const _SetEditSheet({required this.set});

  @override
  State<_SetEditSheet> createState() => _SetEditSheetState();
}

class _SetEditSheetState extends State<_SetEditSheet> {
  /// Its record, when it is done.
  CompletedSet? _done;
  late double _weight;
  late int _reps;
  late int _rest;
  late bool _amrap;
  late final double _startWeight;
  late final int _startReps;
  late final int _startRest;
  late final bool _startAmrap;
  bool _saving = false;

  ProposedSet get set => widget.set;

  @override
  void initState() {
    super.initState();
    final wp = context.read<WorkoutProvider>();
    for (final c in wp.completedSets) {
      if (c.proposedSetId == set.id && c.endedAtMs != Int64.ZERO) _done = c;
    }
    final done = _done;
    _weight = done?.actualWeight ?? set.targetWeight;
    _reps = done?.actualReps ?? set.targetReps;
    _rest = done == null
        ? set.restSeconds
        : ((done.restUntilMs - done.endedAtMs).toInt() / 1000).round().clamp(
            0,
            3600,
          );
    _amrap = isAmrap(set);
    _startWeight = _weight;
    _startReps = _reps;
    _startRest = _rest;
    _startAmrap = _amrap;
  }

  bool get _recordDirty =>
      (_startWeight - _weight).abs() > 0.01 || _startReps != _reps;

  bool get _dirty =>
      _recordDirty || _startRest != _rest || _startAmrap != _amrap;

  Future<void> _save() async {
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = true);
    final wp = context.read<WorkoutProvider>();
    final done = _done;
    final plan = SetPlan()..proposedSetId = set.id;
    if (_startRest != _rest) plan.restSeconds = _rest;
    if (done != null) {
      if (_recordDirty) await wp.editDoneSet(done.id, _reps, _weight);
    } else {
      if ((_startWeight - _weight).abs() > 0.01) plan.targetWeight = _weight;
      if (_startReps != _reps) plan.targetReps = _reps;
      if (_startAmrap != _amrap) plan.amrap = _amrap;
    }
    if (plan.hasRestSeconds() ||
        plan.hasTargetWeight() ||
        plan.hasTargetReps() ||
        plan.hasAmrap()) {
      await wp.planSets([plan]);
    }
    if (mounted) Navigator.pop(context);
  }

  /// A set to do: skipped, or put back (a warmup), or taken out.
  Future<void> _plan(SetPlan plan) async {
    final wp = context.read<WorkoutProvider>();
    Navigator.pop(context);
    await wp.planSets([plan..proposedSetId = set.id]);
  }

  Future<void> _undo() async {
    final wp = context.read<WorkoutProvider>();
    final done = _done;
    Navigator.pop(context);
    if (done != null) await wp.deleteCompletedSet(done.id);
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.read<WorkoutProvider>();
    final c = copy.setEdit;
    final done = _done;
    final kind = done != null
        ? c.done
        : set.warmup
        ? c.warmup
        : c.working;
    return Container(
      color: AppTheme.sheetColor(context),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTheme.sheetHandle(context, gap: 0),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: PageTitle('${exerciseName(set.exercise)} · $kind'),
            ),
            FlatHeading(c.weight),
            WeightSelector(
              weightLb: _weight,
              stepLb: wp.weightStepOf(set.exercise),
              barbell:
                  wp.equipmentOf(set.exercise) ==
                  EquipmentKind.EQUIPMENT_KIND_BARBELL,
              dumbbells: wp.dumbbellsOf(set.exercise),
              onChanged: (lb) => setState(() => _weight = lb),
            ),
            SheetStepperRow(
              children: [
                SheetStepper(
                  label: c.reps,
                  value: '$_reps',
                  onDown: () =>
                      setState(() => _reps = (_reps - 1).clamp(0, 1000)),
                  onUp: () =>
                      setState(() => _reps = (_reps + 1).clamp(0, 1000)),
                ),
                SheetStepper(
                  label: c.restAfter,
                  value: formatRestClock(_rest),
                  onDown: () => setState(
                    () => _rest = (_rest - restStepSeconds).clamp(0, 3600),
                  ),
                  onUp: () => setState(
                    () => _rest = (_rest + restStepSeconds).clamp(0, 3600),
                  ),
                  last: true,
                ),
              ],
            ),
            if (done == null && !set.warmup)
              // Its own Material: the sheet's colour would hide its ink.
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  title: Text(c.amrap),
                  value: _amrap,
                  onChanged: (v) => setState(() => _amrap = v),
                ),
              ),
            if (done == null && set.warmup)
              FlatRow(
                icon: AppIcons.skip,
                label: set.skipped ? c.unskip : c.skip,
                chevron: false,
                onTap: () => _plan(SetPlan()..skipped = !set.skipped),
              ),
            if (done == null)
              FlatRow(
                icon: AppIcons.delete,
                label: c.remove,
                chevron: false,
                onTap: () => _plan(SetPlan()..cancelled = true),
              ),
            if (done != null)
              FlatRow(
                icon: AppIcons.undo,
                label: c.undo,
                chevron: false,
                onTap: _undo,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_dirty ? c.save : c.close),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The rest running now: its length in all, a step shorter or longer at a
/// tap (each tap lands at once), or over now.
Future<void> editRestNow(BuildContext context, WorkoutProvider wp) {
  return showWorkoutSheet(context, provider: wp, child: const _RestNowSheet());
}

class _RestNowSheet extends StatelessWidget {
  const _RestNowSheet();

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final c = copy.restNow;
    final rest = wp.restNowSeconds;
    return Container(
      color: AppTheme.sheetColor(context),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTheme.sheetHandle(context, gap: 0),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: PageTitle(c.title),
          ),
          SheetStepperRow(
            children: [
              SheetStepper(
                label: c.title,
                value: formatRestClock(rest),
                onDown: () => wp.setRestNow(rest - restStepSeconds),
                onUp: () => wp.setRestNow(rest + restStepSeconds),
                last: true,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        // Over now: as long as it has run.
                        final last = wp.lastDoneSet;
                        if (last == null) return;
                        final ran =
                            (Clock.nowMs() - last.endedAtMs.toInt()) ~/ 1000;
                        wp.setRestNow(ran);
                      },
                      child: Text(c.end),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(c.done),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
