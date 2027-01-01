import '../gen/workout/v1/workout.pb.dart' as pb;
import '../gen/workout/v1/workout.pbenum.dart';
import 'muscles.dart';

/// Body-part groupings used for tags + the exercise-picker filters.
/// `ass` is its own first-class group (glutes are a focus, not an afterthought).
enum BodyPart { chest, back, shoulders, arms, legs, ass, core }

const Map<BodyPart, String> bodyPartLabels = {
  BodyPart.chest: 'Chest',
  BodyPart.back: 'Back',
  BodyPart.shoulders: 'Shoulders',
  BodyPart.arms: 'Arms',
  BodyPart.legs: 'Legs',
  BodyPart.ass: 'Ass',
  BodyPart.core: 'Core',
};

/// The picker's group a muscle's region is in.
const Map<String, BodyPart> _bodyPartOfRegion = {
  'chest': BodyPart.chest,
  'back': BodyPart.back,
  'shoulders': BodyPart.shoulders,
  'arms': BodyPart.arms,
  'legs': BodyPart.legs,
  'glutes': BodyPart.ass,
  'core': BodyPart.core,
};

/// A picker's group as the core names it: a muscle's region.
String regionOf(BodyPart part) =>
    _bodyPartOfRegion.entries.firstWhere((region) => region.value == part).key;

/// What one working set of a lift counts for one muscle.
class MuscleShare {
  final String muscle;

  /// Of a set: 1 a whole one.
  final double sets;
  const MuscleShare(this.muscle, this.sets);
}

/// What [exercise] is shown and found as being done with: what its weight
/// goes up like ([pb.ExerciseInfo.equipment]), but for a kettlebell and other
/// things.
EquipmentKind kitOf(pb.ExerciseInfo exercise) =>
    _kit(exercise.equipment, exercise.shownAs);

/// Only an account that counts by small muscles has names and chips for more
/// than what weights go up like: in any other, [equipment] is all there is.
EquipmentKind _kit(EquipmentKind equipment, EquipmentKind shownAs) =>
    !MuscleCatalog.small || shownAs == EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED
    ? equipment
    : shownAs;

/// An exercise as the person's program defines it: the core's answer
/// (`ListExercises`, and each workout's own lifts), never a list in the app.
class CatalogExercise {
  final String key;
  final String name;
  final String shortName;

  /// What one working set counts for each muscle it trains, most first.
  final List<MuscleShare> weights;
  final EquipmentKind equipment;

  /// What it is shown and found as being done with ([kitOf]).
  EquipmentKind get shownAs => _kit(equipment, _shownAs);
  final EquipmentKind _shownAs;

  /// Plain words on how to do it: shown for a lift with no picture.
  final String description;

  /// Good form in a few short cues: its info page ([showLiftInfo]).
  final String form;
  final Measure measure;

  /// Made by an import and not yet sorted out: one of the other lifts
  /// after all, or a lift of its own (the Sort lifts page).
  final bool unsorted;

  /// The keys of those an [unsorted] one may be, likeliest first.
  final List<String> mayBe;

  /// The same movement made easier, and harder: offered first in its place.
  /// '' for none.
  final String easier;
  final String harder;

  /// What one working set counts for each small muscle, most first. Empty
  /// for an account that counts by its programme's muscles.
  final List<MuscleShare> trains;

  /// The exercise it is a variation of; '' for none.
  final String variationOf;

  /// Of one of their own, the app's exercise called the same, which isn't
  /// offered beside it. '' for none.
  final String twin;

  /// The app's own, not one the person made.
  final bool builtin;

  /// What the person changed of one of the app's, by field.
  final Set<String> changed;
  final bool perSide;
  final bool oneDumbbell;

  /// When it was last done (unix ms); 0: never.
  final int lastDoneMs;

  const CatalogExercise({
    required this.key,
    required this.name,
    required this.shortName,
    this.weights = const [],
    this.equipment = EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED,
    EquipmentKind shownAs = EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED,
    this.description = '',
    this.form = '',
    this.measure = Measure.MEASURE_UNSPECIFIED,
    this.unsorted = false,
    this.mayBe = const [],
    this.easier = '',
    this.harder = '',
    this.trains = const [],
    this.variationOf = '',
    this.twin = '',
    this.builtin = true,
    this.changed = const {},
    this.perSide = false,
    this.oneDumbbell = false,
    this.lastDoneMs = 0,
  }) : _shownAs = shownAs;

  factory CatalogExercise.from(pb.ExerciseInfo proto) => CatalogExercise(
    key: proto.key,
    name: proto.name,
    shortName: proto.shortName,
    weights: [for (final w in proto.weights) MuscleShare(w.muscle, w.sets)],
    equipment: proto.equipment,
    shownAs: proto.shownAs,
    description: proto.description,
    form: proto.form,
    measure: proto.measure,
    unsorted: proto.unsorted,
    mayBe: proto.mayBe,
    easier: proto.easier,
    harder: proto.harder,
    trains: [for (final w in proto.trains) MuscleShare(w.muscle, w.sets)],
    variationOf: proto.variationOf,
    twin: proto.twin,
    builtin: proto.builtin,
    changed: {...proto.changed},
    perSide: proto.perSide,
    oneDumbbell: proto.oneDumbbell,
    lastDoneMs: proto.lastDoneMs.toInt(),
  );

  /// The muscles it trains, most first.
  List<String> get muscles => [for (final w in weights) w.muscle];

  /// The picker's groups it falls in, from its muscles, most first: those it
  /// works for half a set or more, where it counts by small muscles.
  List<BodyPart> get bodyParts {
    final out = <BodyPart>[];
    if (trains.isNotEmpty) {
      for (final w in trains.where((w) => w.sets >= 0.5)) {
        final part = _bodyPartOfRegion[Muscles.of(w.muscle)?.region];
        if (part != null && !out.contains(part)) out.add(part);
      }
      return out;
    }
    for (final w in weights) {
      final part = _bodyPartOfRegion[MuscleCatalog.of(w.muscle)?.region];
      if (part != null && !out.contains(part)) out.add(part);
    }
    return out;
  }
}

/// The muscles the account's program counts, in its order. Set with the
/// exercises.
class MuscleCatalog {
  MuscleCatalog._();

  static final Map<String, pb.MuscleInfo> _byKey = {};

  /// The account counts its sets for small muscles: its exercises and
  /// muscle groups aren't in its programme's document but are changed on
  /// their own, on screens of their own (screens/muscles/). While it is
  /// false every screen is as it was before small muscles.
  static bool small = false;

  static void set(Iterable<pb.MuscleInfo> muscles, {bool small = false}) {
    MuscleCatalog.small = small;
    _byKey
      ..clear()
      ..addEntries(muscles.map((m) => MapEntry(m.key, m)));
  }

  static pb.MuscleInfo? of(String key) => _byKey[key];
}

/// A muscle's short name, from its key: its own, or the key made readable.
String muscleShort(String key) {
  final own = MuscleCatalog.of(key)?.shortName ?? '';
  return own.isNotEmpty ? own : readableKey(key);
}

/// A muscle's name, from its key.
String muscleName(String key) {
  final own = MuscleCatalog.of(key)?.name ?? '';
  return own.isNotEmpty ? own : readableKey(key);
}

/// The exercises the app knows: the account's program's, in its order (the
/// picker's), and any a session partner's workout named. Set when the
/// account opens and again whenever its program may have changed.
class ExerciseCatalog {
  ExerciseCatalog._();

  static final List<CatalogExercise> _program = [];
  static final Map<String, CatalogExercise> _known = {};

  /// The program's exercises, in its order.
  static List<CatalogExercise> get all => List.unmodifiable(_program);

  /// The program's exercises, replacing whatever it had.
  static void setProgram(Iterable<CatalogExercise> exercises) {
    _program
      ..clear()
      ..addAll(exercises);
    for (final e in exercises) {
      _known[e.key] = e;
    }
  }

  /// Exercises a workout response named (a partner's own lifts included).
  static void learn(Iterable<CatalogExercise> exercises) {
    for (final e in exercises) {
      _known.putIfAbsent(e.key, () => e);
    }
  }

  static CatalogExercise? of(String key) => _known[key];
}

/// The program's exercises, in the picker's order.
List<CatalogExercise> get exerciseCatalog => ExerciseCatalog.all;

/// The lifts an import made that are waiting to be sorted out.
List<CatalogExercise> get unsortedLifts => [
  for (final e in ExerciseCatalog.all)
    if (e.unsorted) e,
];

/// A key made readable when nothing names it: `zercher_squat` → "Zercher Squat".
String readableKey(String key) => key
    .split('_')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// An exercise's name.
String exerciseName(String key) =>
    ExerciseCatalog.of(key)?.name ?? readableKey(key);

/// An exercise's short name.
String exerciseShortName(String key) =>
    ExerciseCatalog.of(key)?.shortName ?? readableKey(key);

/// A share of a set as said: "1", "0.5", "0.25".
String shareText(double sets) {
  final text = sets.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}
