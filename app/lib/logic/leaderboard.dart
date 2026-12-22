/// Gym bros, and you, in order for each of the leaderboard's tabs: each
/// against their own past, so a beginner can top it. Someone under four
/// weeks in is warming up, not ranked.
library;

import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User;

/// A tab, in the page's order: what it ranks by.
enum Board {
  /// Lowest wins.
  yap,
  gymStreak,
  muscleStreak,
  huger,
}

/// One person on the leaderboard: who, whether it's you, and their stats.
class Contender {
  final User user;
  final bool me;
  final GymStats stats;

  const Contender(this.user, this.stats, {this.me = false});

  /// Their number on [board]; null when they have none yet.
  double? on(Board board) => switch (board) {
    Board.gymStreak => stats.gymStreakWeeks.toDouble(),
    Board.muscleStreak => stats.muscleStreakWeeks.toDouble(),
    Board.yap => stats.hasYapPercent() ? stats.yapPercent : null,
    Board.huger => stats.hasHugerPercent() ? stats.hugerPercent : null,
  };
}

/// A tab's people: those ranked, best first, each with their number; those
/// with no number on it yet; and those warming up.
class Standings {
  final List<(Contender, double)> ranked;
  final List<Contender> unranked;
  final List<Contender> warmingUp;

  const Standings(this.ranked, this.unranked, this.warmingUp);
}

/// [everyone] in order on [board]. Ties go by name, so the order holds.
Standings standings(Board board, List<Contender> everyone) {
  final ranked = <(Contender, double)>[];
  final unranked = <Contender>[];
  final warmingUp = <Contender>[];
  for (final c in everyone) {
    final value = c.on(board);
    if (c.stats.warmingUp) {
      warmingUp.add(c);
    } else if (value == null) {
      unranked.add(c);
    } else {
      ranked.add((c, value));
    }
  }
  int byName(Contender a, Contender b) => a.user.name.compareTo(b.user.name);
  ranked.sort((a, b) {
    final order = board == Board.yap
        ? a.$2.compareTo(b.$2)
        : b.$2.compareTo(a.$2);
    return order != 0 ? order : byName(a.$1, b.$1);
  });
  unranked.sort(byName);
  warmingUp.sort(byName);
  return Standings(ranked, unranked, warmingUp);
}
