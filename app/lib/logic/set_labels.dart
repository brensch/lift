/// The words that describe a set to a person: its line ("Set 2 of 3",
/// "Back-off 1 of 2 · each side"), the set itself in the user's unit
/// ("135 lb × 5", "45 lb × 30s"), and its number as a circle shows it
/// ("8", "8+", "30s"). The phone and the watch snapshot both read these so
/// the two devices say the same thing.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'session_state.dart' show formatRestClock;
import 'weight_units.dart';

/// A drop or a mini-set: work taken to failure after a main set.
bool isPartial(ProposedSet set) =>
    set.role == SetRole.SET_ROLE_DROP || set.role == SetRole.SET_ROLE_MINI;

/// As many reps as they can: its target is the least to get.
bool isAmrap(ProposedSet set) => set.role == SetRole.SET_ROLE_AMRAP;

/// A set's number as its circle shows it: reps, or seconds ("30s") or
/// metres ("20m"), with a "+" while an as-many-as-you-can set is still to
/// do. A done set shows what was done.
String repsLabel(ProposedSet set, int reps, {bool done = false}) {
  final unit = switch (set.measure) {
    Measure.MEASURE_SECONDS => 's',
    Measure.MEASURE_METRES => 'm',
    _ => '',
  };
  final plus = isAmrap(set) && !done ? '+' : '';
  return '$reps$unit$plus';
}

/// Whether a circle needs [repsLabel] rather than a bare number.
bool needsLabel(ProposedSet set) =>
    isAmrap(set) || set.measure != Measure.MEASURE_UNSPECIFIED;

/// A pace's seconds: "4", "3.5".
String paceText(int repMs) =>
    repMs % 1000 == 0 ? '${repMs ~/ 1000}' : (repMs / 1000).toStringAsFixed(1);

/// Reps done some other way than whole, in words; '' for whole ones.
String styleText(SetStyle style) => switch (style) {
  SetStyle.SET_STYLE_PULSE => copy.workout.stylePulse,
  SetStyle.SET_STYLE_ONE_AND_QUARTER => copy.workout.styleOneAndQuarter,
  _ => '',
};

/// Whether two sets are counted together in "2 of 3": a set for as many as
/// they can is one of the plain ones, as it is in their row of circles.
bool _alike(ProposedSet a, ProposedSet b) {
  SetRole kind(ProposedSet s) =>
      isAmrap(s) ? SetRole.SET_ROLE_UNSPECIFIED : s.role;
  return a.calibration == b.calibration &&
      a.warmup == b.warmup &&
      (a.warmup || a.calibration || kind(a) == kind(b));
}

/// The set's place among its exercise's sets of the same kind, from 1, and
/// how many there are.
(int, int) _place(ProposedSet set, Iterable<ProposedSet> proposedSets) {
  final peers =
      proposedSets
          .where(
            (s) => !s.cancelled && s.exercise == set.exercise && _alike(s, set),
          )
          .toList()
        ..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
  final index = peers.indexWhere((s) => s.id == set.id);
  return index < 0 ? (1, 1) : (index + 1, peers.length);
}

/// What else a set asks: each side, its pace, how often one starts, and its
/// style.
String _asks(ProposedSet set) => [
  if (set.perSide) copy.workout.eachSide,
  if (set.repMs > 0)
    copy.workout.paceLine.replaceAll('{seconds}', paceText(set.repMs)),
  if (set.everySeconds > 0)
    copy.workout.everyLine.replaceAll(
      '{time}',
      formatRestClock(set.everySeconds),
    ),
  if (styleText(set.style) case final style when style.isNotEmpty) style,
].join(' · ');

/// The set's line: its position among its exercise's sets of the same
/// kind (warmups, ramp sets, working sets, top sets, back-offs, drops,
/// minis), then what else it asks.
String setLineFor(ProposedSet set, Iterable<ProposedSet> proposedSets) {
  final (n, m) = _place(set, proposedSets);
  final w = copy.workout;
  final template = set.warmup
      ? w.warmupLine
      : set.calibration
      ? w.setLine
      : switch (set.role) {
          SetRole.SET_ROLE_TOP when m == 1 => w.topLine,
          SetRole.SET_ROLE_BACKOFF => w.backoffLine,
          SetRole.SET_ROLE_AMRAP when m == 1 => w.amrapLine,
          SetRole.SET_ROLE_AMRAP => w.amrapLineMany,
          SetRole.SET_ROLE_DROP => w.dropLine,
          SetRole.SET_ROLE_MINI => w.miniLine,
          _ => w.setLine,
        };
  final line = template.replaceAll('{n}', '$n').replaceAll('{m}', '$m');
  final asks = _asks(set);
  return asks.isEmpty ? line : '$line · $asks';
}

/// [setLineFor] for the banner, under the lift's name, where there is little
/// room: a working set says only "2 of 3", with "max reps" after it for as
/// many as they can, and a warmup "Warm 2 of 3"; any other kind keeps its
/// name. What else it asks is apart, '' for nothing.
({String place, String asks}) shortSetLine(
  ProposedSet set,
  Iterable<ProposedSet> proposedSets,
) {
  final (n, m) = _place(set, proposedSets);
  final w = copy.workout;
  final count = w.countShort.replaceAll('{n}', '$n').replaceAll('{m}', '$m');
  final named = switch (set.role) {
    SetRole.SET_ROLE_TOP when m == 1 => w.topLine,
    SetRole.SET_ROLE_BACKOFF => w.backoffLine,
    SetRole.SET_ROLE_DROP => w.dropLine,
    SetRole.SET_ROLE_MINI => w.miniLine,
    _ => null,
  };
  final place = set.warmup
      ? w.warmShort.replaceAll('{count}', count)
      : set.calibration
      ? count
      : isAmrap(set)
      ? '$count · ${set.measure == Measure.MEASURE_UNSPECIFIED ? w.maxReps : w.maxShort}'
      : named?.replaceAll('{n}', '$n').replaceAll('{m}', '$m') ?? count;
  return (place: place, asks: _asks(set));
}

/// Which of its lift's circles [set] is, from 1: warmups are counted apart,
/// and the rest together, whatever their kind.
int setNumber(ProposedSet set, Iterable<ProposedSet> proposedSets) =>
    1 +
    proposedSets
        .where(
          (s) =>
              !s.cancelled &&
              s.id != set.id &&
              s.exercise == set.exercise &&
              s.warmup == set.warmup &&
              s.workoutOrder < set.workoutOrder,
        )
        .length;

/// "60 kg × 5" / "135 lb × 5+" / "135 lb × 30s": the set in the user's
/// unit; with no weight (a plank, a pull-up), just its number: "30s".
/// The watch never formats a weight itself.
String setTextFor(ProposedSet set, WeightUnit unit) {
  final reps = repsLabel(set, set.targetReps);
  if (set.targetWeight <= 0) return reps;
  final weight = formatWeight(set.targetWeight.toDouble(), unit);
  return '$weight ${weightUnitSuffix(unit)} × $reps';
}

/// What was done of a lift, its sets in order: "3 × 180 lb × 5", and where
/// they weren't the same "140–180 lb × 5, 5, 3".
String doneText(List<(ProposedSet, CompletedSet)> sets, WeightUnit unit) {
  if (sets.isEmpty) return '';
  final reps = [
    for (final (set, done) in sets) repsLabel(set, done.actualReps, done: true),
  ];
  final same = reps.toSet().length == 1;
  final weights = [for (final (_, done) in sets) done.actualWeight.toDouble()]
    ..sort();
  final (least, most) = (
    formatWeight(weights.first, unit),
    formatWeight(weights.last, unit),
  );
  final weight = weights.last <= 0
      ? ''
      : '${least == most ? most : '$least–$most'} ${weightUnitSuffix(unit)} × ';
  return '${same ? '${sets.length} × ' : ''}$weight'
      '${same ? reps.first : reps.join(', ')}';
}

/// Small, under a set's circle: its weight where it isn't the card's
/// ([card]: a back-off, a drop, a pyramid step). Null when it needs none.
String? circleCaption(ProposedSet set, ProposedSet? card, WeightUnit unit) {
  if (set.warmup || card == null) return null;
  if ((set.targetWeight - card.targetWeight).abs() <= 0.01) return null;
  return formatWeight(set.targetWeight.toDouble(), unit);
}
