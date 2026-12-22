/// A gym bro's page: whether they're training now (and a way to motivate
/// them), who they are, their streaks, how much huger they got, what the
/// two of you have done together, and what you can do with them. Every
/// number is against their own past, never anyone's weights.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User, WorkoutTemplate;
import '../logic/gym_stats_text.dart';
import '../logic/history_filter.dart';
import '../logic/user_profile.dart';
import '../logic/utils.dart' show monthYear;
import '../providers/multiplayer_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/push_service.dart';
import '../services/toast.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/read_failed.dart';
import '../widgets/dialogs/confirm_dialog.dart';
import '../widgets/dialogs/motivate_dialog.dart';
import 'history_screen.dart';
import 'open_loaded.dart';

/// Open [userId]'s page loaded ([openLoaded]).
Future<void> openGymBro(BuildContext context, String userId) {
  final mp = context.read<MultiplayerProvider>();
  return openLoaded(
    context,
    '/gym-bro/$userId',
    () => mp.gymBroStats(only: userId),
  );
}

class GymBroScreen extends StatefulWidget {
  final String userId;

  /// Their stats, read before the page opened ([openGymBro]); null when
  /// that failed, and the page asks again.
  final GetGymBroStatsResponse? loaded;

  const GymBroScreen({super.key, required this.userId, this.loaded});

  @override
  State<GymBroScreen> createState() => _GymBroScreenState();
}

class _GymBroScreenState extends State<GymBroScreen> {
  GymBroStats? _stats;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      unawaited(_read());
    } else {
      _take(loaded);
    }
  }

  void _take(GetGymBroStatsResponse response) {
    _stats = response.bros.where((b) => b.user.id == widget.userId).firstOrNull;
    _failed = false;
  }

  Future<void> _read() async {
    final mp = context.read<MultiplayerProvider>();
    try {
      final response = await mp.gymBroStats(only: widget.userId);
      if (mounted) setState(() => _take(response));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Be told, or not, when they start training: the bell flips at once,
  /// and only a failure is told.
  Future<void> _toggleStartAlert(TrainingPartner partner) async {
    final on = !MultiplayerProvider.toldOfStart(partner);
    final mp = context.read<MultiplayerProvider>();
    if (on) unawaited(PushService.register(context.read<GrpcClient>()));
    final error = await mp.setStartAlert(partner.user.id, on);
    if (error != null) showToast(msg: error);
  }

  /// One of [mine] shared with them, each once: shared, a row's arrow
  /// turns to a tick and the row no longer sends. Only a failure is told.
  Future<void> _shareWorkout(List<WorkoutTemplate> mine) {
    final mp = context.read<MultiplayerProvider>();
    return editRows(
      context,
      copy.multiplayer.suggestWorkout,
      change: (made) => made(),
      rows: (sheet, set) => [
        for (final template in mine)
          if (mp.sharedWith(widget.userId, template.id))
            FlatRow(
              label: template.name,
              trailing: Icon(AppIcons.check, color: sheet.tokens.muted),
            )
          else
            FlatRow(
              label: template.name,
              trailing: Icon(AppIcons.share, color: sheet.tokens.muted),
              onTap: () async {
                final error = await mp.suggestWorkout(
                  widget.userId,
                  template.id,
                );
                if (error != null) {
                  showToast(msg: error);
                } else if (sheet.mounted) {
                  set(() {});
                }
              },
            ),
      ],
    );
  }

  /// Asked first: removing them can't be taken back except by training
  /// together again. Removed, the page closes.
  Future<void> _remove() async {
    final c = copy.multiplayer;
    final mp = context.read<MultiplayerProvider>();
    final yes = await confirmDialog(
      context,
      title: c.removeTitle,
      body: c.removeBody,
      confirm: c.removeConfirm,
      cancel: c.removeCancel,
      destructive: true,
    );
    if (!yes || !mounted) return;
    Navigator.of(context).pop();
    final error = await mp.removeFriend(widget.userId);
    // They leave the list: only a failure is told.
    if (error != null) showToast(msg: error);
  }

  @override
  Widget build(BuildContext context) {
    final mp = context.watch<MultiplayerProvider>();
    final partner = mp.trainingPartners
        .where((p) => p.user.id == widget.userId)
        .firstOrNull;
    final stats = _stats;
    final user = partner?.user ?? stats?.user ?? User(id: widget.userId);
    final mine =
        context.watch<WorkoutProvider?>()?.home?.templates ??
        const <WorkoutTemplate>[];
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stats != null && stats.training)
                TrainingStrip(
                  name: user.name,
                  workout: stats.workoutName,
                  onMotivate: () => showMotivateDialog(context, widget.userId),
                ),
              GymBroHeader(
                user: user,
                firstTrainedAtMs: stats?.stats.firstTrainedAtMs.toInt() ?? 0,
                told: partner == null
                    ? null
                    : MultiplayerProvider.toldOfStart(partner),
                onBell: partner == null
                    ? null
                    : () => _toggleStartAlert(partner),
              ),
              if (stats != null)
                ..._numbers(user, stats)
              else if (_failed)
                ReadFailed(message: copy.gymBro.failed, onRetry: _read)
              else
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              const SizedBox(height: 12),
              if (mine.isNotEmpty && partner != null)
                FlatRow(
                  icon: AppIcons.workout,
                  label: copy.multiplayer.suggestWorkout,
                  onTap: () => _shareWorkout(mine),
                ),
              if (partner != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.error,
                      side: BorderSide(color: cs.error),
                    ),
                    onPressed: _remove,
                    icon: const Icon(AppIcons.delete),
                    label: Text(copy.multiplayer.removeFriend),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Their streaks, tiles and gains, then the two of you.
  List<Widget> _numbers(User user, GymBroStats bro) {
    final c = copy.gymBro;
    final s = bro.stats;
    final t = bro.together;
    final none = c.none;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: GymStreakCard(weeks: s.gymStreakWeeks, recent: s.recentWeeks),
      ),
      StatTiles(
        tiles: [
          StatTile(c.muscleStreak, weeksText(s.muscleStreakWeeks)),
          StatTile(c.gymDays, '${s.gymDaysThisMonth}'),
          StatTile(
            c.lastTrained,
            s.lastTrainedAtMs > 0
                ? relativeDay(s.lastTrainedAtMs.toInt())
                : none,
          ),
          StatTile(
            s.hugerSinceStart ? c.hugerSinceStart : c.huger,
            s.hasHugerPercent() ? percentText(s.hugerPercent) : none,
          ),
        ],
      ),
      FlatHeading(s.hugerSinceStart ? c.liftsSinceStart : c.lifts),
      if (s.lifts.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            c.liftsNone,
            style: TextStyle(
              color: context.tokens.muted,
              fontSize: context.tokens.size.body,
            ),
          ),
        )
      else
        LiftGains(lifts: s.lifts),
      FlatHeading(c.youAnd.replaceAll('{name}', user.name)),
      StatTiles(
        tiles: [
          StatTile(
            c.together,
            '${t.workouts}',
            onTap: () => openHistory(
              context,
              filter: HistoryFilter.trainedWith(widget.userId),
              people: [user],
            ),
          ),
          StatTile(c.togetherStreak, weeksText(t.streakWeeks)),
          if (t.hasYapPercent()) StatTile(c.yap, percentText(t.yapPercent)),
          StatTile(
            c.hugerTogether,
            t.hasHugerPercent() ? percentText(t.hugerPercent) : none,
          ),
        ],
      ),
    ];
  }
}

/// Along the very top while they train: that they are, the workout, and
/// the button to motivate them.
class TrainingStrip extends StatelessWidget {
  final String name;
  final String workout;
  final VoidCallback onMotivate;

  const TrainingStrip({
    super.key,
    required this.name,
    required this.workout,
    required this.onMotivate,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(
        color: t.panel,
        border: Border(bottom: BorderSide(color: t.lifting, width: 2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy.gymBro.training.replaceAll('{name}', name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.text,
                    fontWeight: t.weight.bold,
                    fontSize: t.size.body,
                  ),
                ),
                if (workout.isNotEmpty)
                  Text(
                    workout,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.muted, fontSize: t.size.small),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: onMotivate,
            child: Text(copy.gymBro.motivate),
          ),
        ],
      ),
    );
  }
}

/// Who they are, on their colour: their emoji, name and since when they
/// lift, and the bell that says whether you're told when they start
/// ([told]; no bell when null).
class GymBroHeader extends StatelessWidget {
  final User user;
  final int firstTrainedAtMs;
  final bool? told;
  final VoidCallback? onBell;

  const GymBroHeader({
    super.key,
    required this.user,
    required this.firstTrainedAtMs,
    required this.told,
    required this.onBell,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final colour = profileColorFromHex(user.profileColorHex);
    final ink = t.inkOn(colour);
    final told = this.told;
    return Container(
      color: colour,
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 20),
      child: Row(
        children: [
          Text(
            normalizedProfileEmoji(user.profileEmoji),
            style: TextStyle(fontSize: t.size.display, height: 1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: t.size.titleLg,
                    fontWeight: t.weight.heavy,
                    height: 1.15,
                    color: ink,
                  ),
                ),
                if (firstTrainedAtMs > 0)
                  Text(
                    copy.gymBro.liftingSince.replaceAll(
                      '{month}',
                      monthYear(
                        DateTime.fromMillisecondsSinceEpoch(firstTrainedAtMs),
                      ),
                    ),
                    style: TextStyle(fontSize: t.size.small, color: ink),
                  ),
              ],
            ),
          ),
          if (told != null)
            IconButton(
              key: const Key('gym-bro-bell'),
              tooltip: told ? copy.gymBro.notifyOn : copy.gymBro.notifyOff,
              onPressed: onBell,
              icon: Icon(told ? AppIcons.bellOn : AppIcons.bellOff, color: ink),
            ),
        ],
      ),
    );
  }
}

/// "N week gym streak", big, over the last ten weeks as flames: lit for a
/// week with every planned workout done, grey otherwise.
class GymStreakCard extends StatelessWidget {
  final int weeks;

  /// Oldest first, this week last.
  final List<bool> recent;

  const GymStreakCard({super.key, required this.weeks, required this.recent});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: t.panel, borderRadius: t.brLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            copy.gymBro.gymStreak.replaceAll('{n}', '$weeks'),
            style: TextStyle(
              fontSize: t.size.headline,
              fontWeight: t.weight.heavy,
              height: 1.1,
              color: t.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            copy.gymBro.gymStreakBody,
            style: TextStyle(fontSize: t.size.small, color: t.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, lit) in recent.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: lit ? t.primary : t.hairline,
                        borderRadius: t.brSm,
                      ),
                      child: Icon(
                        AppIcons.streak,
                        size: t.size.body,
                        color: lit ? t.onPrimary : t.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// One figure: what it is over its value, tappable when [onTap] is set.
class StatTile {
  final String label;
  final String value;
  final VoidCallback? onTap;

  const StatTile(this.label, this.value, {this.onTap});
}

/// Figures two to a row, split by hairlines, as plain tiles.
class StatTiles extends StatelessWidget {
  final List<StatTile> tiles;

  const StatTiles({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget tile(StatTile? s, {required bool left}) => Expanded(
      child: s == null
          ? const SizedBox()
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: s.onTap,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
                  decoration: BoxDecoration(
                    border: Border(
                      right: left
                          ? BorderSide(color: t.hairline)
                          : BorderSide.none,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(s.label, style: t.label())),
                          if (s.onTap != null)
                            Icon(
                              AppIcons.forward,
                              size: t.size.small,
                              color: t.muted,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          s.value,
                          maxLines: 1,
                          style: t.mono(
                            TextStyle(
                              fontSize: t.size.titleLg,
                              fontWeight: t.weight.bold,
                              color: t.text,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          DecoratedBox(
            decoration: BoxDecoration(
              border: RowLines(t.hairline, under: i + 2 >= tiles.length),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile(tiles[i], left: true),
                  tile(i + 1 < tiles.length ? tiles[i + 1] : null, left: false),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Each lift's gain as a bar, the biggest gain the longest, and its
/// percent: never a weight.
class LiftGains extends StatelessWidget {
  final List<LiftGain> lifts;

  const LiftGains({super.key, required this.lifts});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final most = lifts.fold<double>(0, (m, l) => l.percent > m ? l.percent : m);
    return Column(
      children: [
        for (final lift in lifts)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    lift.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: ClipRRect(
                    borderRadius: t.brSm,
                    child: LinearProgressIndicator(
                      value: most > 0 && lift.percent > 0
                          ? lift.percent / most
                          : 0,
                      minHeight: 8,
                      color: t.primary,
                      backgroundColor: t.hairline,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 56,
                  child: Text(
                    percentText(lift.percent),
                    textAlign: TextAlign.end,
                    style: t.mono(
                      TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: lift.percent > 0 ? t.text : t.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
