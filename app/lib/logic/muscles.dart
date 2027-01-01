/// The small muscles, and the groups a person looks at them through, for an
/// account that counts its sets by small muscle: what the core said last
/// ([Muscles]), and what ticking a group does to what an exercise works
/// ([Amounts]).
library;

import 'dart:math' as math;

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'exercises.dart';

/// The muscles and the account's groups, as the core has them. Set with the
/// exercises; empty until the account counts by small muscles
/// ([MuscleCatalog.small]).
class Muscles {
  Muscles._();

  static ListMusclesResponse _all = ListMusclesResponse();
  static Map<String, Muscle> _muscles = const {};
  static Map<String, MuscleGroup> _groups = const {};
  static Map<String, MuscleGroup> _standard = const {};

  static void set(ListMusclesResponse all) {
    _all = all;
    _muscles = {for (final m in all.muscles) m.id: m};
    _groups = {for (final g in all.groups) g.id: g};
    _standard = {for (final g in all.standardGroups) g.id: g};
  }

  static List<Muscle> get all => _all.muscles;

  /// The person's groups, in their order.
  static List<MuscleGroup> get groups => _all.groups;

  /// The groups as the app has them: what an exercise works is always said
  /// in these. The person's own are for looking at their week through.
  static List<MuscleGroup> get standard => _all.standardGroups;

  static Muscle? of(String id) => _muscles[id];
  static MuscleGroup? group(String id) => _groups[id];
  static MuscleGroup? standardGroup(String id) => _standard[id];

  /// "Rotator cuff, back" is said "Rotator cuff (back)" everywhere: it reads
  /// right in a list too.
  static String name(String id) {
    final said = _muscles[id]?.name ?? readableKey(id);
    final at = said.indexOf(', ');
    if (at < 0) return said;
    final which = said
        .substring(at + 2)
        .replaceAll(' (', ', ')
        .replaceAll(')', '');
    return '${said.substring(0, at)} ($which)';
  }

  /// Muscles in none of [groups], in the core's order.
  static List<String> outside(List<MuscleGroup> groups) {
    final held = {for (final g in groups) ...g.muscles};
    return [
      for (final m in _all.muscles)
        if (!held.contains(m.id)) m.id,
    ];
  }
}

/// How much of a set a working set counts for a muscle.
enum Amount {
  main(1),
  helps(0.5),
  bit(0.25),
  none(0);

  final double sets;
  const Amount(this.sets);

  /// The one [sets] is; null for a share from before that is none of them.
  static Amount? of(double sets) =>
      values.where((a) => (a.sets - sets).abs() < 0.001).firstOrNull;

  String get label {
    final n = copy.muscleTicks.amounts;
    return switch (this) {
      main => n.main,
      helps => n.helps,
      bit => n.bit,
      none => n.none,
    };
  }

  /// What it is of a set; '' for nothing.
  String get sub {
    final n = copy.muscleTicks.amountsSub;
    return switch (this) {
      main => n.main,
      helps => n.helps,
      bit => n.bit,
      none => '',
    };
  }
}

/// How a group's row stands: read back from its muscles, never kept.
enum TickState { off, on, mixed }

/// A group as a row to tick: the muscles in it, and those of them a set for
/// it works, which a tick gives an exercise ([main]; for what is in a group,
/// all of them).
typedef TickGroup = ({
  String id,
  String name,
  List<String> muscles,
  List<String> main,
});

/// [sets] in the one set of words for it: "Helps".
String amountText(double sets) => Amount.of(sets)?.label ?? shareText(sets);

/// A group's sets a week: "10–20", or "25" where the fewest is the most.
String weekText(int low, int high) => low == high
    ? '$low'
    : copy.muscleGroups.range
          .replaceAll('{low}', '$low')
          .replaceAll('{high}', '$high');

/// What is worked how much, by amount, in the order it comes: "Main: Chest ·
/// Helps: Triceps, Front delts".
String amountsLine(Iterable<(String name, double sets)> worked) {
  final by = <String, List<String>>{};
  for (final (name, sets) in worked) {
    (by[amountText(sets)] ??= []).add(name);
  }
  return [
    for (final MapEntry(:key, :value) in by.entries)
      copy.muscleTicks.worked
          .replaceAll('{amount}', key)
          .replaceAll('{muscles}', value.join(', ')),
  ].join(' · ');
}

/// What an exercise works, or what is in a group: how much of each small
/// muscle, by id. Ticking a group writes to its muscles, and a group's row is
/// read back from them, so nothing about groups is kept.
class Amounts {
  final Map<String, double> of;

  Amounts([Map<String, double>? of]) : of = {...?of};

  /// What an exercise works, from the core's list.
  Amounts.from(Iterable<MuscleShare> shares)
    : of = {for (final s in shares) s.muscle: s.sets};

  double operator [](String muscle) => of[muscle] ?? 0;

  bool get isEmpty => of.isEmpty;

  /// Whether anything is worked enough to say what the exercise is for.
  bool get worksOne => of.values.any((sets) => sets >= 0.5);

  void set(String muscle, double sets) {
    if (sets > 0) {
      of[muscle] = sets;
    } else {
      of.remove(muscle);
    }
  }

  void setAll(Iterable<String> muscles, double sets) {
    for (final m in muscles) {
      set(m, sets);
    }
  }

  /// A tap on [group]'s row: off when any of it is worked, else what a set
  /// for it works ([TickGroup.main]), the first thing ticked as what the exercise
  /// is for and later ones as help.
  void toggle(TickGroup group) => group.muscles.any((m) => this[m] > 0)
      ? setAll(group.muscles, 0)
      : setAll(group.main, isEmpty ? Amount.main.sets : Amount.helps.sets);

  /// One amount for all of [group] that a set for it works, and for any
  /// other muscle of it that is worked already.
  void setGroup(TickGroup group, double sets) {
    setAll([
      ...group.main,
      for (final m in group.muscles)
        if (this[m] > 0) m,
    ], sets);
  }

  TickState state(TickGroup group) {
    if (group.muscles.every((m) => this[m] == 0)) return TickState.off;
    return same(group) == null ? TickState.mixed : TickState.on;
  }

  /// The amount [group] is worked at: what every muscle a set for it works
  /// has, and any other of it that is worked; null when they differ.
  double? same(TickGroup group) {
    final amounts = {
      for (final m in group.main) this[m],
      for (final m in group.muscles)
        if (this[m] > 0) this[m],
    };
    return amounts.length == 1 ? amounts.single : null;
  }

  /// The most any of [muscles] has.
  double most(Iterable<String> muscles) =>
      muscles.fold(0, (most, m) => math.max(most, this[m]));

  /// By standard group, most first, then the muscles in none of them: what a line
  /// says the exercise works.
  List<(String name, double sets)> named() {
    final groups = Muscles.standard;
    final out = <(String, double)>[
      for (final g in groups)
        if (most(g.muscles) case final sets when sets > 0) (g.name, sets),
      for (final m in Muscles.outside(groups))
        if (this[m] > 0) (Muscles.name(m), this[m]),
    ];
    return _mostFirst(out);
  }

  /// [named] on one line, in words.
  String get line => amountsLine(named());

  bool sameAs(Amounts other) =>
      of.length == other.of.length &&
      of.entries.every((e) => other[e.key] == e.value);
}

/// [muscles] said by group: [groups] with all of theirs in it by name, then
/// the muscles left over. "Push" is Chest, Front delts, Triceps.
List<String> namesOf(
  Iterable<String> muscles,
  Iterable<MuscleGroup> groups, {
  bool main = false,
}) {
  final held = muscles.toSet();
  final names = <String>[];
  final said = <String>{};
  for (final g in groups) {
    final its = main && g.main.isNotEmpty ? g.main : g.muscles;
    if (its.isEmpty || !held.containsAll(its) || said.containsAll(its)) {
      continue;
    }
    names.add(g.name);
    said.addAll(g.muscles);
  }
  return [
    ...names,
    for (final m in muscles)
      if (!said.contains(m)) Muscles.name(m),
  ];
}

/// Most first, equal ones in the order they came (a plain sort may swap
/// them).
List<(String, double)> _mostFirst(List<(String, double)> list) {
  final indexed = list.indexed.toList()
    ..sort((a, b) {
      final most = b.$2.$2.compareTo(a.$2.$2);
      return most != 0 ? most : a.$1.compareTo(b.$1);
    });
  return [for (final (_, one) in indexed) one];
}

/// The muscles seen from behind.
const _behind = {
  'latissimus_dorsi',
  'trapezius_upper',
  'trapezius_middle',
  'trapezius_lower',
  'teres_major',
  'teres_minor',
  'infraspinatus',
  'erector_spinae',
  'splenius',
  'deltoid_posterior',
  'triceps_long',
  'triceps_lateral',
  'triceps_medial',
  'anconeus',
  'extensor_digitorum',
  'extensor_carpi_ulnaris',
  'extensor_carpi_radialis_longus',
  'extensor_carpi_radialis_brevis',
  'gluteus_maximus',
  'gluteus_medius',
  'biceps_femoris_long',
  'biceps_femoris_short',
  'semitendinosus',
  'semimembranosus',
  'gastrocnemius_medial',
  'gastrocnemius_lateral',
  'soleus',
};

/// Whether more of what [shares] works is seen from behind, by size.
bool seenFromBehind(Map<String, double> shares) {
  var behind = 0.0;
  for (final MapEntry(:key, :value) in shares.entries) {
    final m = Muscles.of(key);
    if (m == null || m.deep) continue;
    behind += (_behind.contains(key) ? 1 : -1) * value * m.size;
  }
  return behind > 0;
}

/// A number of sets as said: whole, or to one decimal.
String setsText(double sets) {
  final rounded = (sets * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? '${rounded.toInt()}'
      : rounded.toStringAsFixed(1);
}

/// How complete a week is, 0 to 1, as said. Never "100%" before it is, nor
/// "0%" once there is something.
String percentText(double completion) {
  final whole = (completion * 100).round();
  final said = completion >= 0.9999
      ? 100
      : completion <= 0
      ? 0
      : whole.clamp(1, 99);
  return '$said%';
}
