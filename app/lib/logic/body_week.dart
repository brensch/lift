/// What the figure shows of the last 7 days.
library;

import 'dart:math' as math;

import '../gen/workout/v1/workout.pb.dart';
import 'exercises.dart';

/// How much of its orange each small muscle has, 0 to 1, and which are still
/// recovering.
typedef BodyWeek = ({Map<String, double> shares, Set<String> striped});

/// [home]'s, from each small muscle's own sets; for an account that doesn't
/// count by them, from the bigger muscles each is part of.
BodyWeek bodyWeek(GetHomeResponse home) => home.smallMuscles
    ? (
        shares: {for (final m in home.muscles) m.id: m.level},
        striped: {
          for (final m in home.muscles)
            if (m.hoursLeft > 0) m.id,
        },
      )
    : _before(home);

BodyWeek _before(GetHomeResponse home) {
  final shares = <String, double>{};
  for (final v in home.volume) {
    final level = _level(v);
    for (final m in shownOn(v.key)) {
      shares[m] = math.max(shares[m] ?? 0, level);
    }
  }
  return (
    shares: shares,
    striped: {
      for (final r in home.recovery)
        if (!r.recovered) ...shownOn(r.key),
    },
  );
}

/// The small muscles the figure shows muscle [key] of the programme on.
Set<String> shownOn(String key) => {...?MuscleCatalog.of(key)?.shownOn};

/// A muscle's sets this week against the top of its band.
double _level(MuscleVolume v) =>
    v.targetHigh <= 0 ? 0 : (v.completedSets7d / v.targetHigh).clamp(0.0, 1.0);
