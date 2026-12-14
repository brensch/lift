/// The program's document, read and changed by hand: the same JSON an
/// assistant edits (core/programs/GUIDE.md), so a person can set anything
/// it can. The levels a lift's settings are set at and where each comes
/// from, the plain sentence for each, and the changes the hand editors
/// make. The core checks the whole document when it's set, as it does an
/// assistant's.
library;

import 'dart:convert';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import 'exercises.dart';
import 'weight_units.dart';

typedef Json = Map<String, dynamic>;

/// A deep copy of a JSON value.
T jsonCopy<T>(T value) => jsonDecode(jsonEncode(value)) as T;

/// The kinds of progression, as the document names them.
const progressionKinds = [
  'estimated_max',
  'linear',
  'double',
  'cycle',
  'percent_of_max',
  'fixed',
  'formula',
];

/// A lift's settings, as the document names them.
const settingFields = [
  'sets',
  'reps',
  'rest_seconds',
  'warmups',
  'progression',
  'scheme',
];

/// One level a lift's settings are set at (the guide's Settings): the
/// programme's defaults, a phase (for every lift, or for [lift]), a lift's
/// usual settings, or [lift] in one workout.
class SettingsLevel {
  final String? lift;
  final String? workout;
  final String? phase;

  const SettingsLevel.defaults() : lift = null, workout = null, phase = null;
  const SettingsLevel.lift(String this.lift) : workout = null, phase = null;
  const SettingsLevel.inWorkout(String this.workout, String this.lift)
    : phase = null;
  const SettingsLevel.phase(String this.phase, {this.lift}) : workout = null;

  bool get isDefaults => lift == null && workout == null && phase == null;

  @override
  bool operator ==(Object other) =>
      other is SettingsLevel &&
      other.lift == lift &&
      other.workout == workout &&
      other.phase == phase;

  @override
  int get hashCode => Object.hash(lift, workout, phase);
}

/// Where a muscle's lifts sit in the picker, as the document names them.
const regionKeys = [
  'chest',
  'back',
  'shoulders',
  'arms',
  'legs',
  'glutes',
  'core',
];

/// The kinds of equipment, as the document names them.
const equipmentKeys = ['barbell', 'dumbbell', 'machine', 'cable', 'bodyweight'];

/// What a lift's number counts, as the document names it.
const measureKeys = ['reps', 'seconds', 'metres'];

/// A key from a name: `Landmine Press` → `landmine_press`, made unique
/// against [taken].
String keyFor(String name, bool Function(String key) taken) {
  var key = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '_')
      .replaceAll(RegExp('^_+|_+\$'), '');
  if (key.isEmpty || !RegExp('^[a-z]').hasMatch(key)) key = 'my_$key';
  if (key.length > 44) key = key.substring(0, 44);
  var unique = key;
  for (var n = 2; taken(unique); n++) {
    unique = '${key}_$n';
  }
  return unique;
}

/// The days of the week, as `schedule` names them, Monday first.
const weekdayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// The scheme step roles, as the document names them.
const stepRoles = ['working', 'top', 'backoff', 'drop', 'mini'];

class ProgramDoc {
  final Json doc;
  ProgramDoc(this.doc);

  List<Json> get exercises => (doc['exercises'] as List).cast<Json>();
  List<Json> get workouts => (doc['workouts'] as List).cast<Json>();
  Json get schemes => (doc['schemes'] ??= <String, dynamic>{}) as Json;

  /// Every setting, for every lift that sets none of its own.
  Json get defaults => doc['defaults'] as Json;

  /// The phases, in their order; none for a programme the same every week.
  List<Json> get phases =>
      ((doc['phases'] ??= <dynamic>[]) as List).cast<Json>();

  Json? phase(String id) => phases.where((p) => p['id'] == id).firstOrNull;

  Json? workout(String id) => workouts.where((w) => w['id'] == id).firstOrNull;

  /// What "deload now" runs without a phase that deloads.
  Json get deload => doc['deload'] as Json;

  /// A new phase at the end, its id from its name.
  Json addPhase(String name) {
    final p = <String, dynamic>{
      'id': keyFor(name, (k) => phase(k) != null),
      'name': name,
      'weeks': 4,
    };
    phases.add(p);
    return p;
  }

  /// The settings set at [level]; null when it sets none.
  Json? settingsAt(SettingsLevel level) {
    if (level.isDefaults) return defaults;
    final lift = level.lift;
    if (level.workout != null) {
      return (workout(level.workout!)?['lifts'] as Json?)?[lift] as Json?;
    }
    if (level.phase != null) {
      final p = phase(level.phase!);
      if (lift == null) return p?['settings'] as Json?;
      return (p?['lifts'] as Json?)?[lift] as Json?;
    }
    return exercise(lift!)?['settings'] as Json?;
  }

  /// The settings at [level], made empty if it has none, to set into.
  Json settingsFor(SettingsLevel level) {
    final found = settingsAt(level);
    if (found != null) return found;
    final made = <String, dynamic>{};
    final lift = level.lift;
    if (level.workout != null) {
      ((workout(level.workout!)!['lifts'] ??= <String, dynamic>{})
              as Json)[lift!] =
          made;
    } else if (level.phase != null) {
      final p = phase(level.phase!)!;
      if (lift == null) {
        p['settings'] = made;
      } else {
        ((p['lifts'] ??= <String, dynamic>{}) as Json)[lift] = made;
      }
    } else {
      exercise(lift!)!['settings'] = made;
    }
    return made;
  }

  /// [field] taken back at [level], so the level under it shows through;
  /// what that leaves empty goes too. The defaults keep every field.
  void unset(SettingsLevel level, String field) {
    if (level.isDefaults) return;
    final settings = settingsAt(level);
    if (settings == null) return;
    settings.remove(field);
    if (settings.isNotEmpty) return;
    final lift = level.lift;
    if (level.workout != null) {
      final w = workout(level.workout!)!;
      final lifts = w['lifts'] as Json;
      lifts.remove(lift);
      if (lifts.isEmpty) w.remove('lifts');
    } else if (level.phase != null) {
      final p = phase(level.phase!)!;
      if (lift == null) {
        p.remove('settings');
      } else {
        final lifts = p['lifts'] as Json;
        lifts.remove(lift);
        if (lifts.isEmpty) p.remove('lifts');
      }
    } else {
      exercise(lift!)!.remove('settings');
    }
  }

  /// The levels under [level], nearest first, that a setting it doesn't
  /// set comes from: a lift in a workout from the lift's in [phase] (the
  /// phase running), then its usual; a phase's lift from the phase.
  List<SettingsLevel> below(SettingsLevel level, {String? phase}) {
    final lift = level.lift;
    if (level.isDefaults) return const [];
    if (level.phase != null) {
      return [
        if (lift != null) SettingsLevel.phase(level.phase!),
        if (lift != null) SettingsLevel.lift(lift),
        const SettingsLevel.defaults(),
      ];
    }
    return [
      if (level.workout != null && phase != null) ...[
        SettingsLevel.phase(phase, lift: lift),
        SettingsLevel.phase(phase),
      ],
      if (level.workout != null) SettingsLevel.lift(lift!),
      const SettingsLevel.defaults(),
    ];
  }

  /// [field] from the first of [levels] that sets it, and that level.
  (Object?, SettingsLevel) from(String field, List<SettingsLevel> levels) {
    for (final level in levels) {
      final value = settingsAt(level)?[field];
      if (value != null) return (value, level);
    }
    return (defaults[field], const SettingsLevel.defaults());
  }

  /// [lift]'s settings as they are in [workout] (none: anywhere) while
  /// [phase] runs, field by field.
  Json resolved(String lift, {String? workout, String? phase}) {
    final levels = [
      if (workout != null) SettingsLevel.inWorkout(workout, lift),
      if (phase != null) ...[
        SettingsLevel.phase(phase, lift: lift),
        SettingsLevel.phase(phase),
      ],
      SettingsLevel.lift(lift),
      const SettingsLevel.defaults(),
    ];
    return {for (final f in settingFields) f: from(f, levels).$1};
  }

  /// The muscles it counts, in its order. A program from before muscles
  /// were listed has them filled in by the core when read.
  List<Json> get muscles =>
      ((doc['muscles'] ??= <dynamic>[]) as List).cast<Json>();

  Json? muscle(String key) {
    for (final m in muscles) {
      if (m['key'] == key) return m;
    }
    return null;
  }

  /// A new muscle, tracked, at the end of the list; its key from its
  /// name.
  Json addMuscle(String name, String shortName, String region) {
    final m = <String, dynamic>{
      'key': keyFor(name, (k) => muscle(k) != null),
      'name': name,
      'short_name': shortName,
      'region': region,
      'tracked': true,
    };
    (doc['muscles'] as List).add(m);
    return m;
  }

  /// The lifts that count [key], by their keys.
  List<String> liftsOf(String key) => [
    for (final e in exercises)
      if (((e['weights'] as Json?)?[key] as num? ?? 0) > 0) e['key'] as String,
  ];

  /// Take [key] out of the list: only when no lift counts it.
  bool removeMuscle(String key) {
    if (liftsOf(key).isNotEmpty) return false;
    muscles.removeWhere((m) => m['key'] == key);
    return true;
  }

  /// [lift] put in, in place of the lift with its key or at the end.
  void saveExercise(Json lift) {
    final list = doc['exercises'] as List;
    final at = list.indexWhere((e) => (e as Json)['key'] == lift['key']);
    if (at < 0) {
      list.add(lift);
    } else {
      list[at] = lift;
    }
  }

  Json? exercise(String key) {
    for (final e in exercises) {
      if (e['key'] == key) return e;
    }
    return null;
  }

  /// Every lift in a workout, each once, in the workouts' order.
  List<String> trainedLifts() {
    final out = <String>[];
    for (final w in workouts) {
      for (final ex in (w['exercises'] as List).cast<String>()) {
        if (!out.contains(ex)) out.add(ex);
      }
    }
    return out;
  }

  /// The name of a lift's own layout, made when its steps are edited.
  static String ownSchemeName(String key) => '${key}_sets';

  /// A progression of [kind] to start editing from: [from]'s numbers
  /// where they carry over, sensible ones otherwise.
  static Json starter(String kind, Json? from) {
    int n(String k, int d) => (from?[k] as num?)?.toInt() ?? d;
    return switch (kind) {
      'linear' => {
        'kind': 'linear',
        'increment_lb': from?['increment_lb'] ?? 0,
        'deload_after_fails': n('deload_after_fails', 3),
        'deload_factor': from?['deload_factor'] ?? 0.9,
      },
      'double' => {
        'kind': 'double',
        'increment_lb': from?['increment_lb'] ?? 0,
        'rep_step': n('rep_step', 1),
      },
      'fixed' => {'kind': 'fixed', 'weight_lb': from?['weight_lb'] ?? 45},
      'percent_of_max' => {
        'kind': 'percent_of_max',
        'fraction': from?['fraction'] ?? 0.5,
      },
      'cycle' => {
        'kind': 'cycle',
        'steps':
            from?['steps'] ??
            [
              {'sets': 3, 'reps': 5, 'fraction': 0.75},
              {'sets': 3, 'reps': 3, 'fraction': 0.85},
              {'sets': 1, 'reps': 1, 'fraction': 0.95},
            ],
      },
      _ => {'kind': 'estimated_max'},
    };
  }
}

/// Reps as the document holds them: a number, or `[low, high]`.
(int, int) repRange(Object? reps) => switch (reps) {
  final List<dynamic> r => ((r[0] as num).toInt(), (r[1] as num).toInt()),
  final num r => (r.toInt(), r.toInt()),
  _ => (1, 1),
};

/// Reps as the document writes them: a number when the range is one.
Object repsValue(int low, int high) => low == high ? low : [low, high];

/// Reps in a few characters: `5`, `8–12`.
String repsText(Object? reps) {
  final (low, high) = repRange(reps);
  return low == high ? '$low' : '$low–$high';
}

String _pct(num f) => '${(f * 100).round()}%';

String _step(num lb, WeightUnit unit) => lb == 0
    ? copy.suggestions.ruleStepDefault
    : formatWeight(lb.toDouble(), unit, includeUnit: true);

/// A level of settings by name, the same everywhere: "Programme
/// default", "Squat default", "Strength default", "Squat in Strength",
/// "Squat in StrongLifts B".
String levelName(ProgramDoc doc, SettingsLevel level) {
  final r = copy.rules;
  final lift = level.lift == null ? '' : exerciseName(level.lift!);
  if (level.workout case final id?) {
    return r.levelWorkout
        .replaceAll('{lift}', lift)
        .replaceAll('{workout}', doc.workout(id)?['name'] as String? ?? '');
  }
  if (level.phase case final id?) {
    final phase = doc.phase(id)?['name'] as String? ?? '';
    return level.lift == null
        ? r.levelPhase.replaceAll('{phase}', phase)
        : r.levelPhaseLift
              .replaceAll('{lift}', lift)
              .replaceAll('{phase}', phase);
  }
  if (level.lift != null) return r.levelLift.replaceAll('{lift}', lift);
  return r.levelDefaults;
}

/// A layout by its name in words: "Straight sets", "Top set, back-offs";
/// [lift]'s own layout as that.
String schemeLabel(String name, {String? lift}) {
  final n = copy.rules.schemeNames;
  return switch (name) {
    'straight' || '' => n.straight,
    'top_backoff' => n.topBackoff,
    'plus_set' => n.plusSet,
    'pyramid' => n.pyramid,
    'drop_finish' => n.dropFinish,
    'myo' => n.myo,
    'cluster' => n.cluster,
    'emom' => n.emom,
    _ when lift != null && name == ProgramDoc.ownSchemeName(lift) =>
      copy.rules.schemeOwn,
    _ => name,
  };
}

/// A progression in a few words, for a line: "Double +5 lb", "85% of max".
String ruleShort(Json rule, WeightUnit unit) {
  final r = copy.rules;
  num n(String k) => rule[k] as num? ?? 0;
  String stepped(String text, String auto) => n('increment_lb') == 0
      ? auto
      : text.replaceAll('{step}', _step(n('increment_lb'), unit));
  return switch (rule['kind']) {
    'linear' => stepped(r.shortLinear, r.kindLinear),
    'double' => stepped(r.shortDouble, r.kindDouble),
    'percent_of_max' => r.shortPercentOfMax.replaceAll(
      '{pct}',
      _pct(n('fraction')),
    ),
    'fixed' => r.shortFixed.replaceAll(
      '{weight}',
      formatWeight(n('weight_lb').toDouble(), unit, includeUnit: true),
    ),
    'cycle' => r.shortCycle.replaceAll(
      '{n}',
      '${(rule['steps'] as List).length}',
    ),
    'formula' => r.kindFormula,
    _ => r.shortEstimatedMax,
  };
}

/// A progression in a sentence, with the [sets] and [reps] it works in.
String ruleSentence(Json rule, int sets, Object? reps, WeightUnit unit) {
  final c = copy.suggestions;
  final (low, high) = repRange(reps);
  return switch (rule['kind']) {
    'linear' =>
      c.ruleLinear
          .replaceAll('{reps}', '$low')
          .replaceAll('{step}', _step(rule['increment_lb'] as num? ?? 0, unit)),
    'double' =>
      c.ruleDouble
          .replaceAll('{low}', '$low')
          .replaceAll('{high}', '$high')
          .replaceAll('{step}', _step(rule['increment_lb'] as num? ?? 0, unit)),
    'percent_of_max' =>
      c.rulePercentOfMax
          .replaceAll('{sets}', '$sets')
          .replaceAll('{reps}', '$low')
          .replaceAll('{percent}', _pct(rule['fraction'] as num? ?? 0)),
    'fixed' =>
      c.ruleFixed
          .replaceAll('{sets}', '$sets')
          .replaceAll('{reps}', '$low')
          .replaceAll(
            '{weight}',
            formatWeight(
              (rule['weight_lb'] as num).toDouble(),
              unit,
              includeUnit: true,
            ),
          ),
    'cycle' => c.ruleCycle.replaceAll(
      '{n}',
      '${(rule['steps'] as List).length}',
    ),
    'formula' => c.ruleFormula,
    _ => c.ruleEstimatedMax,
  };
}

/// A layout in a few words: "1 top · back-offs @85% ×8".
String schemeSentence(Json scheme) {
  final r = copy.rules;
  final steps = (scheme['steps'] as List).cast<Json>();
  if (steps.length == 1 &&
      steps.first['role'] == 'working' &&
      steps.first['count'] == 'rest' &&
      steps.first.keys.toSet().difference({'role', 'count'}).isEmpty) {
    return r.schemeStraight;
  }
  final parts = <String>[];
  for (final s in steps) {
    final rest = s['count'] == 'rest';
    final role = switch (s['role']) {
      'top' => rest ? r.roleTopMany : r.roleTop,
      'backoff' => rest ? r.roleBackoffMany : r.roleBackoff,
      'drop' => r.roleDrop,
      'mini' => r.roleMini,
      _ => rest ? r.roleWorkingMany : r.roleWorking,
    }.toLowerCase();
    var part = rest ? role : '${s['count']} $role';
    final f = s['fraction'] as num?;
    if (f != null && f != 1) part += ' @${_pct(f)}';
    if (s['reps'] != null) part += ' ×${s['reps']}';
    if (s['amrap'] == true) part += ' AMRAP';
    if (s['rir'] != null) part += ' RIR ${s['rir']}';
    if (s['every_seconds'] != null) part += ' EMOM ${s['every_seconds']}s';
    parts.add(part);
  }
  final text = parts.join(' · ');
  return text[0].toUpperCase() + text.substring(1);
}
