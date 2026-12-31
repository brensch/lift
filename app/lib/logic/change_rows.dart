/// What a change waiting for a yes says: what kind it is, and a row for
/// each thing it changes.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import 'program_doc.dart' show answersText;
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
  final kinds = {for (final s in change.steps) s.kind};
  return switch (kinds.length == 1 ? kinds.single : '') {
    'workout' => c.headingWorkout,
    'set_program' => c.headingProgram,
    'set_weight' => c.headingSetWeight,
    'body_weight' => c.headingBodyWeight,
    'start_phase' => c.headingPhase,
    'discard' => c.headingDiscard,
    'sort_lift' => c.headingSort,
    _ => c.headingOther,
  };
}

/// What a change is called on its one line on Home: its title; for the
/// programme changed, that; else its first step's words.
String titleOfChange(Change change) {
  if (change.title.isNotEmpty) return change.title;
  if (change.steps.any((s) => s.kind == 'set_program')) {
    return copy.changes.programChanged;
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
  if (change.problem.isNotEmpty) return change.problem;
  return [
    if (change.nothingNew)
      change.heldByPhase.isEmpty
          ? c.nothingNew
          : c.heldByPhase.replaceAll('{phase}', change.heldByPhase),
    if (change.programMoved) c.programMoved,
  ].join('\n');
}

/// The rows of [change], weights in [unit]: what its steps say, by what
/// it's about, in order.
List<ChangeRow> changeRows(Change change, WeightUnit unit) {
  final c = copy.changes;
  final rows = <(String, String), List<String>>{};
  final kept = change.steps.any((s) => s.inWorkouts.isNotEmpty);
  final parts = {for (final s in change.steps) s.kind}.length > 1;
  for (final step in change.steps) {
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
