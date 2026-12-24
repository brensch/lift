/// The page of one lift mid-workout: its weight, its sets, what each counts,
/// the rest between them and their pace, how many are for as many as you can;
/// one set of it; another lift in its place, a superset, or out it goes. Saved
/// for today, or from now on in the programme too. The same page adds a lift.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercise_blocks.dart';
import '../../logic/exercises.dart';
import '../../logic/set_form.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../plate_visualization.dart';
import '../../screens/workout/live_set_circle.dart';
import '../../screens/workout/section_workout.dart';
import '../common/flat.dart';
import '../exercise_picker.dart';
import '../common/unsaved_guard.dart';
import '../common/weight_selector.dart';
import 'confirm_dialog.dart';
import 'keep_buttons.dart';
import 'set_edit_sheet.dart';
import 'set_form_fields.dart';
import 'sheet_stepper.dart';
import 'superset_picker.dart';
import 'workout_page.dart';
import '../../theme/theme_spec.dart';
import '../../theme/app_icons.dart';

/// Open the page of [block] of the live workout. The pencil on the exercise
/// and the one by the weight in the status box both come here.
void editExercise(
  BuildContext context,
  WorkoutProvider wp,
  ExerciseBlock block,
) => showWeightAdjustSheet(context, block: block, provider: wp);

Future<void> showWeightAdjustSheet(
  BuildContext context, {
  required ExerciseBlock block,
  required WorkoutProvider provider,
}) => pushWorkoutPage(
  context,
  provider: provider,
  page: _LiftPage(exercise: block.exercise, sets: block.sets),
);

/// Add [picked] to the live workout: one lift on its own page, where its sets
/// can be changed first; several with a yes. Where nothing can be kept they
/// are simply added.
Future<void> addLifts(
  BuildContext context,
  WorkoutProvider wp,
  List<String> picked,
) async {
  if (picked.isEmpty) return;
  if (!wp.setOptions || (!wp.mayKeep && picked.length > 1)) {
    return wp.addPrescribedExercises(picked);
  }
  final edits = [
    for (final lift in picked)
      LiveEdit(
        add: LiveAdd(lift: LiftAsk(exercise: lift)),
      ),
  ];
  final after = await wp.checkLive(edits);
  if (!context.mounted) return;
  if (after == null || !after.hasWorkoutState()) {
    return wp.addPrescribedExercises(picked);
  }
  if (picked.length == 1) {
    final lift = picked.single;
    return pushWorkoutPage(
      context,
      provider: wp,
      page: _LiftPage(
        exercise: lift,
        adding: true,
        sets: [
          for (final s in after.workoutState.proposedSets)
            if (s.exercise == lift && !s.cancelled) s,
        ],
        planned: after.workoutState.exerciseLogs
            .where((l) => l.decision.exercise == lift)
            .map((l) => l.decision)
            .firstOrNull,
      ),
    );
  }
  final c = copy.adjustWeight;
  final names = picked.map(exerciseName).join(', ');
  final keep = await askKeep(
    context,
    wp,
    title: c.addManyTitle.replaceAll('{n}', '${picked.length}'),
    body: names,
    confirm: c.addConfirm,
    edits: edits,
  );
  if (keep == null) return;
  await wp.saveLive(
    edits,
    keep: keep,
    words: (_, kept) => (kept ? copy.keep.added : copy.keep.addedToday)
        .replaceAll('{exercise}', names),
  );
}

class _LiftPage extends StatefulWidget {
  final String exercise;

  /// Its sets as they are planned.
  final List<ProposedSet> sets;

  /// Not in the workout yet: this page's buttons add it.
  final bool adding;

  /// What was decided for a lift being added.
  final ExerciseDecision? planned;

  const _LiftPage({
    required this.exercise,
    required this.sets,
    this.adding = false,
    this.planned,
  });

  @override
  State<_LiftPage> createState() => _LiftPageState();
}

class _LiftPageState extends State<_LiftPage> {
  String get _exercise => widget.exercise;

  /// The lift as it was when the page opened, and as it is asked to be.
  late final SetForm _from;
  late final SetForm _form;

  /// Its working sets; none while it is still finding its weight.
  late final List<ProposedSet> _working;
  late final int _doneSets;

  /// It has a number of sets and reps to change. One finding its weight has
  /// not: the ramp decides them. One being added has, for the sets after it.
  bool get _counted => _working.isNotEmpty || widget.adding;

  /// Finding its weight first, in the workout or once it is added.
  bool get _finding => _working.isEmpty;

  /// The warmup in hand as it would be at the weight picked, from the core;
  /// null until the selector has moved (and when there is no such warmup).
  double? _previewWarmupLb;
  bool _previewing = false;

  @override
  void initState() {
    super.initState();
    final wp = context.read<WorkoutProvider>();
    _working = workingSetsOf(widget.sets, _exercise);
    bool isDone(ProposedSet s) => !widget.adding && wp.isSetDone(s.id);
    _doneSets = _working.where(isDone).length;
    if (_working.isNotEmpty) {
      _from = SetForm.lift(
        _working,
        isDone,
        planned: widget.planned?.weight ?? wp.plannedWeightOf(_exercise),
      );
    } else {
      // Mid-ramp, before any working set exists: the rung's weight.
      final rungs = widget.sets.where((s) => s.calibration).toList();
      final planned = widget.planned;
      _from = SetForm(
        weight: rungs.isEmpty ? 0 : rungs.last.targetWeight,
        count: planned?.reps ?? 0,
        rest: planned?.restSeconds ?? 0,
        sets: planned?.sets ?? 0,
      );
    }
    _form = _from.copy();
  }

  /// The selector moved to [lb]: ask the core what the warmup in hand
  /// becomes. Only the answer for the weight still on show is kept.
  Future<void> _setWeight(double lb) async {
    setState(() => _form.weight = lb);
    if (widget.adding) return;
    // One question to the core at a time. A slider passes through dozens of
    // weights a second: asking about each queued them up behind the finger.
    // While one is out, only the latest weight is remembered and asked next.
    if (_previewing) return;
    _previewing = true;
    try {
      final wp = context.read<WorkoutProvider>();
      while (mounted) {
        final asked = _form.weight;
        final preview = await wp.previewSetInHand(_exercise, asked);
        if (!mounted) return;
        // An answer that couldn't be had leaves the last one on show.
        if (preview != null) setState(() => _previewWarmupLb = preview);
        if (_form.weight == asked) break;
      }
    } finally {
      _previewing = false;
    }
  }

  /// What the page asks for; empty with nothing changed.
  List<LiveEdit> get _edits => widget.adding
      ? [LiveEdit(add: LiveAdd(lift: _form.addAs(_exercise, _from)))]
      : [?_form.editLift(_exercise, _from)];

  bool get _dirty => _form.editLift(_exercise, _from) != null;

  bool get _barbell =>
      context.read<WorkoutProvider>().equipmentOf(_exercise) ==
      EquipmentKind.EQUIPMENT_KIND_BARBELL;

  Dumbbells get _dumbbells =>
      context.read<WorkoutProvider>().dumbbellsOf(_exercise);

  /// Its group in this workout, '' when it is in none.
  String get _group {
    for (final s in widget.sets) {
      if (s.group.isNotEmpty) return s.group;
    }
    return '';
  }

  Future<void> _save(bool keep) async {
    final wp = context.read<WorkoutProvider>();
    final saved = await wp.saveLive(
      _edits,
      keep: keep,
      words: widget.adding
          ? (_, kept) => (kept ? copy.keep.added : copy.keep.addedToday)
                .replaceAll('{exercise}', exerciseName(_exercise))
          : _changed(),
    );
    if (saved && mounted) Navigator.pop(context);
  }

  /// What is said of the changes on the page, and [also] this one.
  String Function(Set<String> today, bool kept) _changed([String? also]) =>
      (today, kept) {
        final page = _dirty ? _form.changedFrom(_from, today: today) : '';
        return (kept ? copy.keep.changed : copy.keep.changedToday)
            .replaceAll('{exercise}', exerciseName(_exercise))
            .replaceAll(
              '{what}',
              SetForm.listed([if (page.isNotEmpty) page, ?also]),
            );
      };

  /// Something else to do with the lift: [ask]ed, then made together with
  /// whatever was changed on the page, which closes.
  Future<void> _also(
    LiveEdit edit, {
    required String title,
    String body = '',
    required String confirm,
    required String Function(Set<String> today, bool kept) words,
    bool withPage = true,
    bool askAlways = true,
  }) async {
    final wp = context.read<WorkoutProvider>();
    final edits = [if (withPage) ..._edits, edit];
    // Said yes to already, with nothing to choose: done.
    final keep = !askAlways && !wp.mayKeep
        ? false
        : await askKeep(
            context,
            wp,
            title: title,
            body: body,
            confirm: confirm,
            edits: edits,
          );
    if (keep == null || !mounted) return;
    final saved = await wp.saveLive(edits, keep: keep, words: words);
    if (saved && mounted) Navigator.pop(context);
  }

  Future<void> _superset() async {
    final wp = context.read<WorkoutProvider>();
    final c = copy.adjustWeight;
    final name = exerciseName(_exercise);
    if (_group.isNotEmpty) {
      return _also(
        LiveEdit(ungroup: LiftNames(exercises: [_exercise])),
        title: c.supersetLeaveTitle.replaceAll('{exercise}', name),
        confirm: c.supersetLeaveConfirm,
        words: _changed(copy.keep.whatNoSuperset),
        askAlways: false,
      );
    }
    final picked = await pickSupersetLifts(context, wp, _exercise);
    if (picked == null || picked.isEmpty || !mounted) return;
    await _also(
      LiveEdit(group: LiveGroup(exercises: [_exercise, ...picked])),
      title: c.supersetTitle.replaceAll(
        '{exercises}',
        [_exercise, ...picked].map(exerciseName).join(' + '),
      ),
      confirm: c.supersetPickConfirm,
      words: _changed(copy.keep.whatSuperset),
      askAlways: false,
    );
  }

  Future<void> _swap() async {
    final wp = context.read<WorkoutProvider>();
    final c = copy.adjustWeight;
    final name = exerciseName(_exercise);
    final info = ExerciseCatalog.of(_exercise);
    final to = await pickExercise(
      context: context,
      title: c.swapTitle.replaceAll('{exercise}', name),
      already: {for (final b in wp.exerciseBlocks) b.exercise},
      first: {
        if (info != null && info.easier.isNotEmpty) info.easier: c.easier,
        if (info != null && info.harder.isNotEmpty) info.harder: c.harder,
      },
    );
    if (to == null || !mounted) return;
    final other = exerciseName(to);
    await _also(
      LiveEdit(
        swap: LiveSwap(
          exercise: _exercise,
          lift: LiftAsk(exercise: to),
        ),
      ),
      title: c.swapAsk.replaceAll('{to}', other).replaceAll('{from}', name),
      body: _doneSets > 0 ? c.swapDone.replaceAll('{exercise}', name) : '',
      confirm: c.swapConfirm,
      words: (_, kept) => (kept ? copy.keep.swapped : copy.keep.swappedToday)
          .replaceAll('{to}', other)
          .replaceAll('{from}', name),
      // Its own numbers are the new lift's to start from: what was changed
      // on this page was this one's.
      withPage: false,
    );
  }

  Future<void> _remove() {
    final c = copy.adjustWeight;
    final name = exerciseName(_exercise);
    return _also(
      LiveEdit(remove: _exercise),
      title: c.removeTitle.replaceAll('{exercise}', name),
      body: _doneSets > 0 ? c.removeBody : '',
      confirm: c.removeConfirm,
      words: (_, kept) => (kept ? copy.keep.removed : copy.keep.removedToday)
          .replaceAll('{exercise}', name),
      withPage: false,
    );
  }

  /// One of its sets, on its own page in this one's place. What was changed
  /// here and not saved is asked about first.
  Future<void> _openSet(ProposedSet set) async {
    final wp = context.read<WorkoutProvider>();
    if (_dirty) {
      final u = copy.unsaved;
      final leave = await confirmDialog(
        context,
        title: u.title,
        body: u.body,
        confirm: u.leave,
        cancel: u.stay,
      );
      if (!leave || !mounted) return;
    }
    final navigator = Navigator.of(context)..pop();
    await editSet(navigator.context, wp, set);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.adjustWeight;
    final name = exerciseName(_exercise);
    final unit = context.watch<SettingsProvider>().weightUnit;
    final wp = context.watch<WorkoutProvider>();
    // The set in hand, when it is one of this exercise's warmups.
    final inHand = wp.doneTargetSet;
    final warmupNow =
        !widget.adding &&
            inHand != null &&
            inHand.warmup &&
            inHand.exercise == _exercise
        ? inHand
        : null;
    // What that warmup would weigh at the working weight on the selector,
    // as the core works it out; the warmup's own weight until it answers.
    final warmupLb =
        _previewWarmupLb ?? warmupNow?.targetWeight.toDouble() ?? 0;
    final options = wp.setOptions;

    return UnsavedGuard(
      edited: _dirty,
      child: FlatPage(
        title: widget.adding ? c.addTitle.replaceAll('{exercise}', name) : name,
        footer: KeepButtons(
          provider: wp,
          edits: _edits,
          onSave: _save,
          doneLabel: c.done,
          onDone: () => Navigator.pop(context),
          saveLabel: widget.adding ? c.addConfirm : null,
          tooLong: _form.tooLong,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // During a warmup the set in hand is not the one this page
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
            if (!widget.adding || !_finding)
              WeightSelector(
                weightLb: _form.weight,
                stepLb: context.read<WorkoutProvider>().weightStepOf(_exercise),
                barbell: _barbell,
                dumbbells: _dumbbells,
                onChanged: _setWeight,
              ),
            if (widget.adding && _finding)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Text(
                  c.addFinding,
                  style: TextStyle(fontSize: t.size.body, color: t.muted),
                ),
              ),
            // Straight under the selector, whose last line is the one over
            // these: no second line, no gap. No sets or reps while ramping:
            // the core keeps a rung's reps, and the ramp decides the rest.
            // Nor the rest, once it is under way: the ramp has its own.
            if (widget.adding || !_finding)
              SetFormFields(
                form: _form,
                from: _from,
                change: setState,
                counted: _counted,
                options: options && !_finding,
                restLabel: c.rest,
                sets: SheetStepper(
                  label: c.sets,
                  value: '${_form.sets}',
                  number: _form.sets,
                  onType: (n) =>
                      setState(() => _form.typeSets(n, least: _doneSets)),
                  onDown: () =>
                      setState(() => _form.stepSets(-1, least: _doneSets)),
                  onUp: () =>
                      setState(() => _form.stepSets(1, least: _doneSets)),
                ),
              ),
            if (!_finding) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SectionLabel(c.amrap),
              ),
              FlatTabs(
                labels: [
                  c.amrapNone,
                  if (_form.sets > 1) c.amrapLast,
                  c.amrapEvery,
                ],
                selected: _form.sets > 1
                    ? _form.amrap.index
                    : _form.amrap == AmrapSets.none
                    ? 0
                    : 1,
                onSelect: (i) => setState(
                  () => _form.amrap = _form.sets > 1
                      ? AmrapSets.values[i]
                      : i == 0
                      ? AmrapSets.none
                      : AmrapSets.every,
                ),
              ),
            ],
            if (!widget.adding) ...[
              if (_working.length > 1 && _doneSets < _working.length) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: SectionLabel(c.oneSet),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    spacing: 8,
                    children: [
                      for (final set in _working)
                        LiveSetCircle(
                          workout: SectionWorkout.mine(wp),
                          set: set,
                          onTap: () => _openSet(set),
                        ),
                    ],
                  ),
                ),
              ],
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: t.hairline)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (options && (_finding || _doneSets < _working.length))
                      FlatRow(icon: AppIcons.swap, label: c.swap, onTap: _swap),
                    // In a superset: take it out. Otherwise: pick lifts to
                    // superset it with.
                    FlatRow(
                      icon: AppIcons.link,
                      label: _group.isEmpty ? c.superset : c.supersetLeave,
                      chevron: _group.isEmpty,
                      onTap: _superset,
                    ),
                    FlatRow(
                      icon: AppIcons.delete,
                      label: c.remove,
                      chevron: false,
                      onTap: _remove,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
