/// What a page asks of a lift's sets, or of one set, as it is edited: what it
/// was when the page opened, what it is now, and the change between the two
/// as the core takes it.
library;

import '../gen/copy.dart' as gen show copy;
import '../gen/workout/v1/workout.pb.dart';
import 'exercise_blocks.dart' show isWorkingSet;
import 'set_labels.dart' show isAmrap, isPartial;

/// Which of a lift's sets are for as many as they can.
enum AmrapSets { none, last, every }

class SetForm {
  double weight;

  /// The number [measure] counts.
  int count;
  Measure measure;
  int rest;

  /// The next set starts this long after this one started, in place of
  /// [rest]; 0: it rests.
  int every;

  /// A rep every this many ms; 0: no pace.
  int repMs;
  AmrapSets amrap;

  /// How many working sets the lift has in all.
  int sets;

  /// Its sets don't all count the same thing: a number given to them all
  /// says what it counts.
  final bool mixed;

  SetForm({
    required this.weight,
    required this.count,
    this.measure = Measure.MEASURE_UNSPECIFIED,
    required this.rest,
    this.every = 0,
    this.repMs = 0,
    this.amrap = AmrapSets.none,
    this.sets = 1,
    this.mixed = false,
  });

  /// One set as it is planned.
  factory SetForm.of(ProposedSet set, {bool mixed = false}) => SetForm(
    mixed: mixed,
    weight: set.targetWeight,
    count: set.targetReps,
    measure: set.measure,
    rest: set.restSeconds,
    every: set.everySeconds,
    repMs: set.repMs,
    amrap: isAmrap(set) ? AmrapSets.every : AmrapSets.none,
  );

  /// A lift as its [working] sets are planned, [isDone] saying which are
  /// done: the next one to do speaks for the lift, drops and the like
  /// aside, which follow the set before them. Its weight is the lift's, of
  /// which a back-off or a pyramid's step is a share: that of a set done at
  /// all of it, or, with none, what the workout has it [planned] at.
  factory SetForm.lift(
    List<ProposedSet> working,
    bool Function(ProposedSet) isDone, {
    double planned = 0,
  }) {
    if (working.isEmpty) return SetForm(weight: 0, count: 0, rest: 0, sets: 0);
    final mains = working.where((s) => !isPartial(s)).toList();
    if (mains.isEmpty) mains.addAll(working);
    final next = mains.where((s) => !isDone(s)).firstOrNull ?? mains.last;
    final mixed = mains.any((s) => s.measure != next.measure);
    bool whole(ProposedSet s) => s.fraction <= 0 || s.fraction == 1;
    final at =
        mains.where((s) => whole(s) && !isDone(s)).firstOrNull ??
        mains.where(whole).lastOrNull;
    return SetForm.of(next, mixed: mixed)
      ..weight =
          at?.targetWeight ??
          (planned > 0 ? planned : next.targetWeight / next.fraction)
      ..sets = working.length
      ..amrap = mains.every(isAmrap)
          ? AmrapSets.every
          : isAmrap(mains.last)
          ? AmrapSets.last
          : AmrapSets.none;
  }

  /// What is changed since [from], in words: "reps and rest". What the core
  /// kept [today] only (its fields' names) is left out.
  String changedFrom(SetForm from, {Set<String> today = const {}}) {
    final c = gen.copy.keep;
    bool of(String field) => !today.contains(field);
    return listed([
      if ((weight - from.weight).abs() > 0.01 && of('weight_lb')) c.whatWeight,
      if (sets != from.sets && of('sets')) c.whatSets,
      if ((count != from.count || measure != from.measure) && of('reps'))
        switch (measure) {
          Measure.MEASURE_SECONDS => c.whatSeconds,
          Measure.MEASURE_METRES => c.whatMetres,
          _ => c.whatReps,
        },
      if (every != from.every && of('every_seconds'))
        every > 0 ? c.whatEvery : c.whatRest
      else if (every == 0 && rest != from.rest && of('rest_seconds'))
        c.whatRest,
      if (repMs != from.repMs && of('rep_seconds'))
        repMs > 0 ? c.whatPace : c.whatNoPace,
      if (amrap != from.amrap && of('amrap'))
        amrap == AmrapSets.none ? c.whatNoAmrap : c.whatAmrap,
    ]);
  }

  /// "sets, reps and rest".
  static String listed(List<String> what) => what.length < 2
      ? what.join()
      : gen.copy.keep.whatAnd
            .replaceAll('{some}', what.sublist(0, what.length - 1).join(', '))
            .replaceAll('{last}', what.last);

  /// Its reps at that pace, with the count-in, take longer than there is
  /// before the next set starts: the core refuses it.
  bool get tooLong =>
      every > 0 &&
      repMs > 0 &&
      measure == Measure.MEASURE_UNSPECIFIED &&
      _countInMs + repMs * count > every * 1000;
  static const _countInMs = 3000;

  SetForm copy() => SetForm(
    mixed: mixed,
    weight: weight,
    count: count,
    measure: measure,
    rest: rest,
    every: every,
    repMs: repMs,
    amrap: amrap,
    sets: sets,
  );

  /// What is changed since [from], AMRAP aside: that is a set's or the
  /// whole lift's.
  SetAsk _ask(SetForm from) {
    final ask = SetAsk();
    if ((weight - from.weight).abs() > 0.01) ask.weight = weight;
    if (measure != from.measure) {
      ask
        ..measure = measure
        ..reps = count;
    } else if (count != from.count) {
      ask.reps = count;
      if (mixed) ask.measure = measure;
    }
    if (every != from.every) ask.everySeconds = every;
    if (every == 0 && (rest != from.rest || from.every > 0)) {
      ask.restSeconds = rest;
    }
    if (repMs != from.repMs) ask.repMs = repMs;
    return ask;
  }

  /// The change to one set; null with none.
  LiveEdit? editSet(String setId, SetForm from) {
    final ask = _ask(from);
    if (amrap != from.amrap) ask.amrap = amrap != AmrapSets.none;
    if (ask == SetAsk()) return null;
    return LiveEdit(
      set: SetAskOne(proposedSetId: setId, ask: ask),
    );
  }

  /// The change to a whole lift; null with none.
  LiveEdit? editLift(String exercise, SetForm from) {
    final ask = _ask(from);
    final lift = LiftAsk(exercise: exercise);
    if (sets != from.sets) lift.sets = sets;
    final moved =
        amrap != from.amrap || (amrap == AmrapSets.last && sets != from.sets);
    if (moved) {
      switch (amrap) {
        case AmrapSets.none:
          ask.amrap = false;
        case AmrapSets.every:
          ask.amrap = true;
        // One by one: every set but the last is a plain one.
        case AmrapSets.last:
          lift.each.addAll([
            for (var i = 0; i < sets; i++) SetAsk(amrap: i == sets - 1),
          ]);
      }
    }
    if (ask != SetAsk()) lift.all = ask;
    if (!lift.hasSets() && !lift.hasAll() && lift.each.isEmpty) return null;
    return LiveEdit(adjust: lift);
  }

  /// The lift as it is added: its own way of doing it, but for what is
  /// changed since [from].
  LiftAsk addAs(String exercise, SetForm from) =>
      editLift(exercise, from)?.adjust ?? LiftAsk(exercise: exercise);

  // ── Steps ──

  static const maxSets = 20;

  void stepSets(int by, {int least = 1}) =>
      sets = (sets + by).clamp(least < 1 ? 1 : least, maxSets);

  /// The most a set counts, as the core has it.
  int get _most => switch (measure) {
    Measure.MEASURE_SECONDS => 600,
    Measure.MEASURE_METRES => 1000,
    _ => 100,
  };

  /// Reps go by one, seconds and metres by five; [oneByOne] is for what was
  /// done, which is any number.
  void stepCount(int by, {int least = 1, bool oneByOne = false}) {
    final step = oneByOne || measure == Measure.MEASURE_UNSPECIFIED ? 1 : 5;
    // From 32 s, up is 35 and down is 30.
    final next = by > 0
        ? (count ~/ step + 1) * step
        : (count + step - 1) ~/ step * step - step;
    // One planned past the most stays where it is until it's brought down.
    final most = count > _most ? count : _most;
    count = next.clamp(least == 0 ? 0 : step, most);
  }

  static const restStep = 15;

  void stepRest(int by) => every > 0
      ? every = (every + by * restStep).clamp(15, 600)
      : rest = (rest + by * restStep).clamp(0, 1800);

  /// A pace starts at 4 s a rep, and goes by whole seconds (3.5, which an
  /// assistant can set, to 4 or 3); under a second there is none.
  void stepPace(int by) {
    if (repMs == 0) {
      if (by > 0) repMs = 4000;
      return;
    }
    final next = by > 0
        ? (repMs ~/ 1000 + 1) * 1000
        : ((repMs + 999) ~/ 1000 - 1) * 1000;
    repMs = next < 1000 ? 0 : next.clamp(1000, 30000);
  }

  // ── Typed in: any whole number the core takes ──

  void typeSets(int n, {int least = 1}) =>
      sets = n.clamp(least < 1 ? 1 : least, maxSets);

  void typeCount(int n, {int least = 1}) => count = n.clamp(least, _most);

  /// The rest, or how often a set starts, in seconds.
  void typeRest(int seconds) => every > 0
      ? every = seconds.clamp(10, 600)
      : rest = seconds.clamp(0, 1800);

  /// 0 is no pace.
  void typePace(int seconds) => repMs = seconds.clamp(0, 30) * 1000;

  /// Reps counted as seconds, or back.
  void turnMeasure(SetForm from) {
    if (measure == Measure.MEASURE_UNSPECIFIED) {
      final timed = from.measure != Measure.MEASURE_UNSPECIFIED;
      measure = timed ? from.measure : Measure.MEASURE_SECONDS;
      count = timed ? from.count : 30;
      repMs = 0;
    } else {
      measure = Measure.MEASURE_UNSPECIFIED;
      count = from.measure == measure ? from.count : 10;
      repMs = from.repMs;
    }
  }

  /// A rest after each set, or a set every so often.
  void turnRest(SetForm from) {
    if (every > 0) {
      every = 0;
      if (rest == 0) rest = from.rest > 0 ? from.rest : 120;
    } else {
      every = from.every > 0 ? from.every : 120;
    }
  }
}

/// A lift's working sets not taken out, in order.
List<ProposedSet> workingSetsOf(Iterable<ProposedSet> sets, String exercise) =>
    [
      for (final s in sets)
        if (s.exercise == exercise && !s.cancelled && isWorkingSet(s)) s,
    ]..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
