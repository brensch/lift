/// What a change waiting for a yes says: what kind it is, and a row for
/// each thing it changes.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import '../screens/muscles/exercise_editor.dart' show equipmentOf, measureOf;
import 'exercises.dart' show exerciseName, kitOf;
import 'muscles.dart';
import 'program_doc.dart' show answersText;
import 'rotation_text.dart' show joinList;
import 'session_state.dart' show formatRestClock;
import 'utils.dart' show dayDate;
import 'weight_units.dart';

/// One thing a change changes, and what becomes of it, a line each:
/// "Deadlift" with "275 → 285 lb, 3 × 3" and "No warm-ups".
/// [heading] is what they come under, where a change has more than one part:
/// this workout, and from now on; '' for none.
typedef ChangeRow = ({String heading, String about, List<String> what});

/// What kind of change it is, its card's title.
String changeHeading(Change change) {
  final c = copy.changes;
  final several = changeThings(change).length;
  if (several > 1) return c.headingMany.replaceAll('{n}', '$several');
  final kinds = {for (final s in change.steps) s.kind};
  return switch (kinds.length == 1 ? kinds.single : '') {
    'workout' => c.headingWorkout,
    'set_program' => c.headingProgram,
    'set_weight' => c.headingSetWeight,
    'body_weight' => c.headingBodyWeight,
    'start_phase' => c.headingPhase,
    'discard' => c.headingDiscard,
    'sort_lift' => c.headingSort,
    'exercise' => _exerciseHeading(change.steps),
    'muscle_groups' => c.headingGroups,
    _ => c.headingOther,
  };
}

/// A thing a change does: what it is called, and whether it is new.
typedef ChangeThing = ({String name, bool made});

/// Each exercise and muscle group [change] makes, changes or takes away, and
/// each other step of it. Empty for one with neither: its rows say it.
List<ChangeThing> changeThings(Change change) {
  if (!change.steps.any(saidByMuscle)) return const [];
  return [
    for (final s in change.steps)
      if (s.hasExerciseEffect())
        (
          name: s.exerciseEffect.hasAfter()
              ? s.exerciseEffect.after.name
              : s.exerciseEffect.before.name,
          made: !s.exerciseEffect.hasBefore(),
        )
      else if (s.kind == 'muscle_groups')
        ..._groupThings(s)
      else
        (name: s.lines.firstOrNull ?? '', made: false),
  ];
}

List<ChangeThing> _groupThings(ChangeStep step) {
  final before = {for (final g in step.groupsBefore) g.id: g};
  final after = {for (final g in step.groupsAfter) g.id};
  final things = [
    for (final g in step.groupsAfter)
      if (before[g.id] != g) (name: g.name, made: !before.containsKey(g.id)),
    for (final g in step.groupsBefore)
      if (!after.contains(g.id)) (name: g.name, made: false),
  ];
  // Only their order.
  return things.isEmpty ? [(name: copy.changes.order, made: false)] : things;
}

/// What became of [change] once it was answered: "Added Sled Drag and Push".
String answeredText(Change change, bool accept) {
  final c = copy.changes;
  if (!accept) return c.denied;
  final things = changeThings(change);
  if (things.isEmpty || !things.every((t) => t.made)) return c.accepted;
  return c.added.replaceAll(
    '{things}',
    things.length > 3
        ? c.thingsCount.replaceAll('{n}', '${things.length}')
        : joinList([for (final t in things) t.name]),
  );
}

/// What Accept does, for a change that does several things; '' for one.
String acceptNote(Change change) {
  final c = copy.changes;
  final things = changeThings(change);
  if (things.length < 2 || change.problem.isNotEmpty) return '';
  final both = things.length == 2;
  final said = things.every((t) => t.made)
      ? (both ? c.addsBoth : c.addsAll)
      : (both ? c.makesBoth : c.makesAll);
  return said.replaceAll('{n}', '${things.length}');
}

/// One of their own made, one there is changed, or one taken away.
String _exerciseHeading(List<ChangeStep> steps) {
  final c = copy.changes;
  final effects = [for (final s in steps) s.exerciseEffect];
  if (effects.every((e) => !e.hasBefore())) return c.headingExercise;
  if (effects.every((e) => !e.hasAfter())) return c.headingExerciseRemove;
  return c.headingExerciseUpdate;
}

/// What a change is called on its one line on Home: its title; for the
/// programme changed, that; else its first step's words.
String titleOfChange(Change change) {
  if (change.title.isNotEmpty) return change.title;
  if (change.steps.any((s) => s.kind == 'set_program')) {
    return copy.changes.programChanged;
  }
  switch (changeThings(change)) {
    // What it works is on its card.
    case [(:final name, made: true)]:
      return copy.changes.made.replaceAll('{name}', name);
    // How many more there are is said after it ([WaitingChangeLine]).
    case [(:final name, made: _), _, ...] when name.isNotEmpty:
      return name;
  }
  for (final s in change.steps) {
    if (s.lines.isNotEmpty) return s.lines.first;
  }
  return changeHeading(change);
}

/// The sender's own words on [change]: its title and note.
String changeNote(Change change) => {
  change.title,
  change.note,
  for (final s in change.steps)
    if (s.kind == 'set_program') s.note,
}.where((s) => s.isNotEmpty).join('\n');

/// What to know before answering [change]: why it can't be made any more,
/// that it would change nothing to come, or that it writes over changes
/// made since it was sent. Empty when there's nothing.
String changeCaution(Change change) {
  final c = copy.changes;
  if (change.problem.isNotEmpty) {
    return switch (change.problemCode) {
      'gone' => c.gone,
      'name_taken' => c.groupTaken,
      'old_muscles' => c.oldMuscles,
      _ => change.problem,
    };
  }
  final effects = [
    for (final s in change.steps)
      if (s.hasExerciseEffect()) s.exerciseEffect,
  ];
  return [
    if (change.steps.any((s) => s.caution == 'name_taken')) c.exerciseTaken,
    // Of several, which one it is like would be anyone's guess.
    if (effects.length == 1 &&
        effects.single.similar.isNotEmpty &&
        change.steps.every((s) => s.caution.isEmpty))
      c.similar.replaceAll(
        '{name}',
        exerciseName(effects.single.similar.first),
      ),
    if (effects.any((e) => e.changesPast)) c.countsPast,
    // An exercise or a group isn't sent to change them.
    if (change.nothingNew && !change.steps.every(saidByMuscle))
      change.heldByPhase.isEmpty
          ? c.nothingNew
          : c.heldByPhase.replaceAll('{phase}', change.heldByPhase),
    if (change.programMoved) c.programMoved,
  ].join('\n');
}

/// Whether [step] is told by [exerciseRows] or [groupRows], not in lines.
bool saidByMuscle(ChangeStep step) =>
    step.hasExerciseEffect() || step.kind == 'muscle_groups';

/// What proposing [effect]'s exercise says of it under its name: how much it
/// works what, and how it's loaded and counted; of one there is, only what
/// changes, and what it was.
List<ChangeRow> exerciseRows(ExerciseEffect effect) {
  final c = copy.changes;
  final e = copy.exerciseEditor;
  if (!effect.hasAfter()) return const [];
  final now = effect.after;
  final was = effect.hasBefore() ? effect.before : null;
  final (worksNow, worksWas) = (_works(now), was == null ? null : _works(was));
  ChangeRow row(String about, String what, [String? before]) => (
    heading: '',
    about: about,
    what: [
      what,
      if (before != null && before.isNotEmpty)
        c.was.replaceAll('{before}', before),
    ],
  );
  String onOff(bool on) => on ? copy.rules.on : copy.rules.off;
  final amounts = {...worksNow.keys, ...?worksWas?.keys}.toList()
    ..sort((a, b) => b.compareTo(a));
  final (load, loadWas) = (
    equipmentOf(kitOf(now)),
    was == null ? null : kitOf(was),
  );
  return [
    if (was != null && was.name != now.name) row(e.name, now.name, was.name),
    for (final sets in amounts)
      if (was == null || worksNow[sets] != worksWas![sets])
        row(
          amountText(sets),
          worksNow[sets] ?? copy.rules.none,
          was == null ? null : worksWas![sets] ?? copy.rules.none,
        ),
    if (load.isNotEmpty && loadWas != kitOf(now))
      row(c.equipment, load, loadWas == null ? null : equipmentOf(loadWas)),
    if (was == null
        ? now.measure != Measure.MEASURE_UNSPECIFIED
        : was.measure != now.measure)
      row(
        e.measure,
        measureOf(now.measure),
        was == null ? null : measureOf(was.measure),
      ),
    if ((was?.perSide ?? false) != now.perSide)
      row(e.perSide, onOff(now.perSide)),
    if ((was?.oneDumbbell ?? false) != now.oneDumbbell)
      row(e.oneDumbbell, onOff(now.oneDumbbell)),
    if (was != null &&
        (was.form != now.form || was.description != now.description))
      row(c.words, c.wordsChanged),
  ];
}

/// What [e] works at each amount, by standard group where all of one is.
Map<double, String> _works(ExerciseInfo e) {
  final by = <double, List<String>>{};
  for (final w in e.trains) {
    (by[w.sets] ??= []).add(w.muscle);
  }
  return {
    for (final MapEntry(:key, :value) in by.entries)
      key: namesOf(value, Muscles.standard, main: true).join(', '),
  };
}

/// What [step] does to the person's muscle groups: each one's rows under its
/// name.
List<ChangeRow> groupRows(ChangeStep step) {
  final c = copy.changes;
  final before = {for (final g in step.groupsBefore) g.id: g};
  final after = {for (final g in step.groupsAfter) g.id: g};
  String members(MuscleGroup g) => namesOf(
    g.muscles,
    Muscles.standard.where((s) => s.id != g.id),
  ).join(', ');
  String target(MuscleGroup g) => c.targetValue
      .replaceAll('{low}', '${g.targetLow}')
      .replaceAll('{high}', '${g.targetHigh}');
  String onHome(MuscleGroup g) => g.onHome ? copy.rules.on : copy.rules.off;
  final rows = <ChangeRow>[];
  for (final g in step.groupsAfter) {
    final was = before[g.id];
    void row(String about, String Function(MuscleGroup) said) {
      final (now, then) = (said(g), was == null ? null : said(was));
      if (now == then) return;
      rows.add((
        heading: c.thing
            .replaceAll('{name}', g.name)
            .replaceAll('{what}', was == null ? c.groupNew : c.groupChanged),
        about: about,
        what: [now, if (then != null) c.was.replaceAll('{before}', then)],
      ));
    }

    // A new one's is over its rows.
    if (was != null) row(copy.muscles.name, (g) => g.name);
    row(c.members, members);
    if (g.onHome) row(c.target, target);
    row(c.onHome, onHome);
  }
  for (final g in step.groupsBefore) {
    if (!after.containsKey(g.id)) {
      rows.add((heading: '', about: g.name, what: [c.workoutRemoved]));
    }
  }
  // The same ones, and nothing of any of them: another order.
  if (rows.isEmpty) {
    rows.add((
      heading: '',
      about: c.order,
      what: [
        for (final g in step.groupsAfter)
          if (g.onHome) g.name,
      ],
    ));
  }
  return rows;
}

/// The one group [step] makes or changes; null for several, or none.
MuscleGroup? onlyGroup(ChangeStep step) {
  final before = {for (final g in step.groupsBefore) g.id: g};
  final changed = [
    for (final g in step.groupsAfter)
      if (before[g.id] != g) g,
  ];
  return changed.length == 1 ? changed.single : null;
}

/// The rows of [change], weights in [unit]: what its steps say, by what
/// it's about, in order.
List<ChangeRow> changeRows(Change change, WeightUnit unit) {
  final c = copy.changes;
  final rows = <(String, String), List<String>>{};
  final kept = change.steps.any((s) => s.inWorkouts.isNotEmpty);
  final parts = {for (final s in change.steps) s.kind}.length > 1;
  for (final step in change.steps) {
    if (saidByMuscle(step)) continue;
    // Said apart: what is only today's, and what stays.
    final heading = !kept && !parts
        ? ''
        : step.kind == 'workout'
        ? c.partWorkout
        : step.kind == 'set_program'
        ? c.partAlways
        : '';
    void addTo(String heading, String about, Iterable<String> what) =>
        (rows[(heading, about)] ??= []).addAll(what);
    void add(String about, Iterable<String> what) =>
        addTo(heading, about, what);
    void addLine(String heading, String line) {
      final at = line.indexOf(': ');
      at < 0
          ? addTo(heading, line, const [])
          : addTo(heading, line.substring(0, at), [line.substring(at + 2)]);
    }

    for (final w in step.inWorkouts) {
      final under = c.partIn.replaceAll('{workout}', w.name);
      for (final line in w.lines) {
        addLine(under, line);
      }
    }
    if (step.kind == 'discard' && step.workoutName.isNotEmpty) {
      final day = DateTime.fromMillisecondsSinceEpoch(
        step.workoutStartedAtMs.toInt(),
      );
      add('${step.workoutName}, ${dayDate(day)}', [copy.changes.discarded]);
      continue;
    }
    for (final line in step.lines) {
      addLine(heading, line);
    }
    if (step.hasDiff() && change.problem.isEmpty) {
      // The sets and rest a workout's own lines say are not said again.
      final said = {
        for (final w in step.inWorkouts)
          for (final line in w.lines) line.split(': ').first,
      };
      _programRows(step.diff, unit, add, said);
    }
  }
  return [
    for (final MapEntry(:key, :value) in rows.entries)
      (heading: key.$1, about: key.$2, what: value),
  ];
}

/// What a changed programme changes: the week before and after, the
/// workouts, how each lift's progression moves, and the other numbers.
void _programRows(
  ProgramDiff diff,
  WeightUnit unit,
  void Function(String about, Iterable<String> what) add,
  Set<String> said,
) {
  final c = copy.changes;
  final before = diff.rotationBefore.join(' · ');
  final after = diff.rotationAfter.join(' · ');
  if (before != after) {
    add(c.week, [
      if (after.isNotEmpty) after,
      if (before.isNotEmpty) c.was.replaceAll('{before}', before),
    ]);
  }
  for (final w in diff.workouts) {
    add(w.name, [
      switch (w.verb) {
        ChangeVerb.CHANGE_VERB_ADD => c.workoutAdded,
        ChangeVerb.CHANGE_VERB_REMOVE => c.workoutRemoved,
        _ => c.workoutChanged,
      },
      // One new, with each lift's sets.
      if (w.exercisesDone.isNotEmpty)
        ...w.exercisesDone
      else if (w.exercises.isNotEmpty)
        w.exercises.join(', '),
    ]);
  }
  for (final l in diff.lifts) {
    final now = ruleText(l.after, unit);
    if (!l.hasBefore()) {
      add(l.name, [c.ruleNewLift, _sets(l.after), now]);
      continue;
    }
    final was = ruleText(l.before, unit);
    final (setsWas, setsNow) = (_sets(l.before), _sets(l.after));
    final moved = [
      if (setsWas != setsNow && !said.contains(l.name))
        c.numberLine
            .replaceAll('{before}', setsWas)
            .replaceAll('{after}', setsNow),
      // The rule when it moved (a rest alone says only the rest).
      if (was != now) ...[now, c.was.replaceAll('{before}', was)],
      if (l.before.restSeconds != l.after.restSeconds && !said.contains(l.name))
        c.ruleRest
            .replaceAll('{before}', formatRestClock(l.before.restSeconds))
            .replaceAll('{after}', formatRestClock(l.after.restSeconds)),
      if (l.before.answers != l.after.answers)
        c.ruleAnswers.replaceAll('{answers}', _answers(l.after)),
      if (l.before.hint != l.after.hint)
        l.after.hint.isEmpty
            ? c.ruleHintGone
            : c.ruleHint.replaceAll('{hint}', l.after.hint),
    ];
    if (moved.isEmpty && said.contains(l.name)) continue;
    add(l.name, moved.isEmpty ? [c.ruleOther] : moved);
  }
  for (final n in diff.numbers) {
    add(_words(n.path), [
      c.numberLine
          .replaceAll('{before}', _number(n.before))
          .replaceAll('{after}', _number(n.after)),
    ]);
  }
}

/// What each answer to "How was that?" is worth: "🍰 2 · 👌 1 · 🥵 0".
String _answers(RuleSummary r) => answersText(
  r.hasAnswers()
      ? <String, dynamic>{
          'easy': r.answers.easy,
          'perfect': r.answers.perfect,
          'hard': r.answers.hard,
        }
      : null,
);

/// A lift's sets and reps: "3 × 5", "3 × 8–12".
String _sets(RuleSummary r) =>
    '${r.sets} × '
    '${r.repHigh > r.repLow ? '${r.repLow}–${r.repHigh}' : '${r.repLow}'}';

/// A progression in a sentence: "5 reps a set; hit them all and it adds
/// 5 lb", then its deload and its scheme when it has them.
String ruleText(RuleSummary r, WeightUnit unit) {
  final c = copy.changes;
  final step = r.incrementLb > 0
      ? formatWeight(r.incrementLb, unit, includeUnit: true)
      : c.ruleStepDefault;
  final main = switch (r.kind) {
    'fixed' =>
      c.ruleFixed
          .replaceAll('{sets}', '${r.sets}')
          .replaceAll('{reps}', '${r.reps}')
          .replaceAll(
            '{weight}',
            formatWeight(r.weightLb, unit, includeUnit: true),
          ),
    'linear' =>
      c.ruleLinear.replaceAll('{reps}', '${r.reps}').replaceAll('{step}', step),
    'double' =>
      c.ruleDouble
          .replaceAll('{low}', '${r.repLow}')
          .replaceAll('{high}', '${r.repHigh}')
          .replaceAll('{step}', step),
    'percent_of_max' =>
      c.rulePercentOfMax
          .replaceAll('{sets}', '${r.sets}')
          .replaceAll('{reps}', '${r.reps}')
          .replaceAll('{percent}', '${(r.fraction * 100).round()}%'),
    'cycle' => c.ruleCycle.replaceAll('{n}', '${r.cycleSteps}'),
    'formula' => r.note.isNotEmpty ? r.note : c.ruleFormula,
    _ => c.ruleEstimatedMax,
  };
  return [
    main,
    if (r.kind == 'linear' && r.deloadAfterFails > 0)
      c.ruleDeload
          .replaceAll('{n}', '${r.deloadAfterFails}')
          .replaceAll('{pct}', '${(r.deloadFactor * 100).round()}'),
    if (r.scheme.isNotEmpty && r.scheme != 'straight')
      c.ruleScheme.replaceAll('{scheme}', _words(r.scheme)),
  ].join('. ');
}

/// A key or path as words: "defaults.rest_seconds" → "Rest seconds".
String _words(String key) {
  final parts = key
      .replaceAll(RegExp(r'\[\d+\]'), '')
      .split('.')
      .where((p) => p != 'defaults' && p != 'settings' && p.isNotEmpty)
      .map((p) => p.replaceAll('_', ' '));
  final text = parts.join(' ');
  return text.isEmpty ? key : text[0].toUpperCase() + text.substring(1);
}

String _number(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2);
