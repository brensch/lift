/// One set's page mid-workout, from a long press on its circle. A set to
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
import '../../logic/exercise_blocks.dart' show isWorkingSet;
import '../../logic/exercises.dart';
import '../../logic/session_state.dart' show formatRestClock;
import '../../logic/set_form.dart';
import '../../logic/set_labels.dart' show setNumber;
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../common/flat.dart';
import '../common/unsaved_guard.dart';
import '../common/weight_selector.dart';
import 'keep_buttons.dart';
import 'set_form_fields.dart';
import 'sheet_stepper.dart';
import 'workout_page.dart';

/// Open [set]'s page on the live workout.
Future<void> editSet(
  BuildContext context,
  WorkoutProvider wp,
  ProposedSet set,
) {
  return pushWorkoutPage(
    context,
    provider: wp,
    page: _SetEditSheet(set: set),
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

  /// The set as it was when the page opened, and as it is asked to be: what
  /// was done, for a done one.
  late final SetForm _from;
  late final SetForm _form;

  ProposedSet get set => widget.set;

  @override
  void initState() {
    super.initState();
    final wp = context.read<WorkoutProvider>();
    for (final c in wp.completedSets) {
      if (c.proposedSetId == set.id && c.endedAtMs != Int64.ZERO) _done = c;
    }
    _from = SetForm.of(set);
    if (_done case final done?) {
      _from
        ..weight = done.actualWeight
        ..count = done.actualReps
        ..every = 0
        ..rest = ((done.restUntilMs - done.endedAtMs).toInt() / 1000)
            .round()
            .clamp(0, 3600);
    }
    _form = _from.copy();
  }

  /// A set to do that is one of the lift's own: the change can be kept.
  bool get _ofTheLift => _done == null && isWorkingSet(set);

  List<LiveEdit> get _edits => [?_form.editSet(set.id, _from)];

  Future<void> _save(bool keep) async {
    final wp = context.read<WorkoutProvider>();
    if (_done case final done?) {
      final made = <String>[];
      if ((_from.weight - _form.weight).abs() > 0.01 ||
          _from.count != _form.count) {
        made.addAll(await wp.editDoneSet(done.id, _form.count, _form.weight));
      }
      if (_from.rest != _form.rest) {
        made.addAll(
          await wp.planSets([
            SetPlan(proposedSetId: set.id, restSeconds: _form.rest),
          ]),
        );
      }
      wp.sayUndo(copy.keep.setCorrected, made);
      if (mounted) Navigator.pop(context);
      return;
    }
    final saved = await wp.saveLive(
      _edits,
      keep: keep,
      words: (today, kept) =>
          (kept ? copy.keep.changed : copy.keep.changedToday)
              .replaceAll('{exercise}', exerciseName(set.exercise))
              .replaceAll('{what}', _form.changedFrom(_from, today: today)),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  /// A set to do: skipped, or put back (a warmup), or taken out.
  Future<void> _plan(SetPlan plan) async {
    final wp = context.read<WorkoutProvider>();
    // One working set fewer is a change of shape: asked about while
    // following a partner, or their next change would bring it back.
    if (plan.cancelled && isWorkingSet(set) && !await wp.mayEditShape()) return;
    if (!mounted) return;
    Navigator.pop(context);
    final made = await wp.planSets([plan..proposedSetId = set.id]);
    final k = copy.keep;
    wp.sayUndo(
      plan.cancelled
          ? k.setRemoved
          : plan.skipped
          ? k.setSkipped
          : k.setUnskipped,
      made,
    );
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
    final which = (set.warmup ? c.warmup : c.working).replaceAll(
      '{n}',
      '${setNumber(set, wp.proposedSets)}',
    );
    return UnsavedGuard(
      edited: _edits.isNotEmpty,
      child: FlatPage(
        title: [
          exerciseName(set.exercise),
          which,
          if (done != null) c.done,
        ].join(' · '),
        footer: KeepButtons(
          provider: wp,
          edits: _edits,
          onSave: _save,
          doneLabel: c.close,
          onDone: () => Navigator.pop(context),
          plain: !_ofTheLift,
          unchecked: done != null,
          tooLong: _form.tooLong,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WeightSelector(
              weightLb: _form.weight,
              stepLb: wp.weightStepOf(set.exercise),
              barbell:
                  wp.equipmentOf(set.exercise) ==
                  EquipmentKind.EQUIPMENT_KIND_BARBELL,
              dumbbells: wp.dumbbellsOf(set.exercise),
              onChanged: (lb) => setState(() => _form.weight = lb),
            ),
            SetFormFields(
              form: _form,
              from: _from,
              change: setState,
              options: wp.setOptions && _ofTheLift,
              restLabel: c.restAfter,
              least: done == null ? 1 : 0,
            ),
            if (_ofTheLift)
              // Its own Material: the page's colour would hide its ink.
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  title: Text(c.amrap),
                  value: _form.amrap != AmrapSets.none,
                  onChanged: (v) => setState(
                    () => _form.amrap = v ? AmrapSets.every : AmrapSets.none,
                  ),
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
          ],
        ),
      ),
    );
  }
}

/// The rest running now: its length in all, a step shorter or longer at a
/// tap (each tap lands at once), or over now.
Future<void> editRestNow(BuildContext context, WorkoutProvider wp) {
  return pushWorkoutPage(context, provider: wp, page: const _RestNowSheet());
}

class _RestNowSheet extends StatelessWidget {
  const _RestNowSheet();

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final c = copy.restNow;
    final rest = wp.restNowSeconds;
    return FlatPage(
      title: c.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
