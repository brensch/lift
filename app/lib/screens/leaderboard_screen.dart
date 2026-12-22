/// Gym bros, and you, ranked on each tab: gym streak, muscle streak, yap
/// (lowest wins) and huger. Every number is against the person's own past,
/// so the top three stand on a podium for beating themselves.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/gym_stats_text.dart';
import '../logic/leaderboard.dart';
import '../providers/auth_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/read_failed.dart';
import '../widgets/user_square.dart';
import 'open_loaded.dart';

/// Open the leaderboard loaded ([openLoaded]).
Future<void> openLeaderboard(BuildContext context) {
  final mp = context.read<MultiplayerProvider>();
  return openLoaded(context, '/leaderboard', mp.gymBroStats);
}

class LeaderboardScreen extends StatefulWidget {
  /// Everyone's stats, read before the page opened ([openLeaderboard]);
  /// null when that failed, and the page asks again.
  final GetGymBroStatsResponse? loaded;

  const LeaderboardScreen({super.key, this.loaded});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  /// Everyone's stats once read; null until then.
  late GetGymBroStatsResponse? _stats = widget.loaded;
  bool _failed = false;
  Board _board = Board.values.first;

  @override
  void initState() {
    super.initState();
    if (_stats == null) unawaited(_read());
  }

  Future<void> _read() async {
    final mp = context.read<MultiplayerProvider>();
    try {
      final stats = await mp.gymBroStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.leaderboard;
    final stats = _stats;
    final auth = context.watch<AuthProvider>();
    final me = User(
      id: auth.userId ?? '',
      name: auth.username ?? c.you,
      profileEmoji: auth.profileEmoji,
      profileColorHex: auth.profileColorHex,
    );
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const Padding(padding: EdgeInsets.all(16), child: _Motto()),
            FlatScrollTabs(
              labels: [c.yap, c.gymStreak, c.muscleStreak, c.huger],
              selected: _board.index,
              onSelect: (i) => setState(() => _board = Board.values[i!]),
            ),
            if (stats != null)
              ..._standings(
                standings(_board, [
                  Contender(me, stats.mine, me: true),
                  for (final bro in stats.bros) Contender(bro.user, bro.stats),
                ]),
              )
            else if (_failed)
              ReadFailed(message: copy.leaderboard.failed, onRetry: _read)
            else
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  String _about(Board board) {
    final c = copy.leaderboard;
    return switch (board) {
      Board.gymStreak => c.gymStreakAbout,
      Board.muscleStreak => c.muscleStreakAbout,
      Board.yap => c.yapAbout,
      Board.huger => c.hugerAbout,
    };
  }

  String _value(double value) => switch (_board) {
    Board.gymStreak || Board.muscleStreak => weeksText(value.round()),
    Board.yap || Board.huger => percentText(value),
  };

  List<Widget> _standings(Standings s) {
    final t = context.tokens;
    final muted = TextStyle(color: t.muted, fontSize: t.size.small);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Text(_about(_board), style: muted),
      ),
      if (s.ranked.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(copy.leaderboard.nobody, style: muted),
        )
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Podium(
            places: [
              for (final (c, value) in s.ranked.take(3))
                (c.user, _value(value), c.me),
            ],
          ),
        ),
      for (final (i, (c, value)) in s.ranked.indexed.skip(3))
        StandingRow(
          place: '${i + 1}',
          user: c.user,
          value: _value(value),
          me: c.me,
        ),
      for (final c in s.unranked)
        StandingRow(place: '', user: c.user, value: copy.gymBro.none, me: c.me),
      for (final c in s.warmingUp)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(
            copy.leaderboard.warmingUp.replaceAll('{name}', c.user.name),
            style: TextStyle(
              color: t.muted,
              fontSize: t.size.body,
              fontWeight: c.me ? t.weight.bold : null,
            ),
          ),
        ),
    ];
  }
}

/// The card at the top: who you're up against.
class _Motto extends StatelessWidget {
  const _Motto();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.leaderboard;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: t.primary, borderRadius: t.brLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c.motto,
            style: TextStyle(
              fontSize: t.size.title,
              fontWeight: t.weight.heavy,
              height: 1.2,
              color: t.onPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            c.mottoAlso,
            style: TextStyle(fontSize: t.size.small, color: t.onPrimary),
          ),
        ],
      ),
    );
  }
}

/// The top three: second, first, third, each their emoji square, name and
/// number over a step as high as their place. Yours is in the accent.
class Podium extends StatelessWidget {
  /// Best first: who, their number, and whether it's you.
  final List<(User, String, bool)> places;

  const Podium({super.key, required this.places});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const steps = [72.0, 52.0, 36.0];
    Widget place(int i) {
      final (user, value, me) = places[i];
      final step = me ? t.primary : t.panel;
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserSquare(
              user: user,
              size: i == 0 ? 64 : 52,
              emojiSize: i == 0 ? t.size.headline : t.size.title,
            ),
            const SizedBox(height: 6),
            Text(
              user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: t.size.body,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
            Text(
              value,
              style: t.mono(TextStyle(fontSize: t.size.small, color: t.muted)),
            ),
            const SizedBox(height: 6),
            Container(
              height: steps[i],
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: step,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(t.radiusSm),
                ),
              ),
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  fontSize: t.size.title,
                  fontWeight: t.weight.heavy,
                  color: t.inkOn(step),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in [1, 0, 2])
          if (i < places.length)
            place(i)
          else
            const Expanded(child: SizedBox()),
      ],
    );
  }
}

/// Fourth place on: place, emoji square, name and number, yours on a
/// panel.
class StandingRow extends StatelessWidget {
  final String place;
  final User user;
  final String value;
  final bool me;

  const StandingRow({
    super.key,
    required this.place,
    required this.user,
    required this.value,
    required this.me,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weight = me ? t.weight.heavy : t.weight.bold;
    return Container(
      color: me ? t.panel : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              place,
              style: t.mono(TextStyle(fontSize: t.size.body, color: t.muted)),
            ),
          ),
          UserSquare(user: user, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: t.size.body,
                fontWeight: weight,
                color: t.text,
              ),
            ),
          ),
          Text(
            value,
            style: t.mono(
              TextStyle(
                fontSize: t.size.body,
                fontWeight: weight,
                color: t.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
