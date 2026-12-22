import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart' show User;
import 'package:schlift/logic/leaderboard.dart';

Contender _c(String name, GymStats stats, {bool me = false}) => Contender(
  User(id: name, name: name),
  stats,
  me: me,
);

void main() {
  final everyone = [
    _c('amy', GymStats(gymStreakWeeks: 3, yapPercent: 40, hugerPercent: 5)),
    _c('ben', GymStats(gymStreakWeeks: 5, yapPercent: 10)),
    _c('cat', GymStats(gymStreakWeeks: 3, hugerPercent: 9), me: true),
    _c('dan', GymStats(gymStreakWeeks: 9, warmingUp: true)),
  ];

  List<String> names(Standings s) => [
    for (final (c, _) in s.ranked) c.user.name,
  ];

  test('most first, ties by name, and the warming up aside', () {
    final s = standings(Board.gymStreak, everyone);
    expect(names(s), ['ben', 'amy', 'cat']);
    expect(s.warmingUp.map((c) => c.user.name), ['dan']);
    expect(s.unranked, isEmpty);
  });

  test('yap: the least wins, and no yap yet is unranked', () {
    final s = standings(Board.yap, everyone);
    expect(names(s), ['ben', 'amy']);
    expect(s.unranked.map((c) => c.user.name), ['cat']);
  });

  test('huger: the most', () {
    expect(names(standings(Board.huger, everyone)), ['cat', 'amy']);
  });
}
