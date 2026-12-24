/// A gym bro's page: who they are and how they're going, whether they're
/// training now (and a way to motivate them), their lifts, and what the two
/// of you do to each other. Your own is the same page about you, without
/// what is between two people.
library;

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/workout.pb.dart' show User, WorkoutTemplate;
import '../huged/huged_screen.dart';
import '../logic/clock.dart';
import '../logic/history_filter.dart';
import '../logic/utils.dart' show monthYear;
import '../providers/auth_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/push_service.dart';
import '../services/toast.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/common/person_bar.dart';
import '../widgets/read_failed.dart';
import '../widgets/dialogs/confirm_dialog.dart';
import '../widgets/dialogs/motivate_dialog.dart';
import '../widgets/gym_bro/hero.dart';
import '../widgets/gym_bro/lift_table.dart';
import '../widgets/gym_bro/together.dart';
import 'achievements_screen.dart';
import 'history_screen.dart';
import 'open_loaded.dart';

/// Open [userId]'s page (a gym bro's, or your own) loaded ([openLoaded]).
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

  bool get _own => context.read<AuthProvider>().userId == widget.userId;

  void _take(GetGymBroStatsResponse response) {
    _stats = _own
        ? GymBroStats(stats: response.mine)
        : response.bros.where((b) => b.user.id == widget.userId).firstOrNull;
    // Not a gym bro any more, say: there is nothing to wait for.
    _failed = _stats == null;
  }

  Future<void> _read() async {
    final mp = context.read<MultiplayerProvider>();
    if (_failed) setState(() => _failed = false);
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
    final partner = _own
        ? null
        : mp.trainingPartners
              .where((p) => p.user.id == widget.userId)
              .firstOrNull;
    final stats = _stats;
    final auth = context.watch<AuthProvider>();
    final me = User(
      id: auth.userId ?? '',
      name: auth.username ?? '',
      profileEmoji: auth.profileEmoji,
      profileColorHex: auth.profileColorHex,
    );
    final user = _own
        ? me
        : partner?.user ?? stats?.user ?? User(id: widget.userId);
    final mine =
        context.watch<WorkoutProvider?>()?.home?.templates ??
        const <WorkoutTemplate>[];
    // The page's own, so a tap on an iPhone's clock goes back to the top.
    final scroll = PrimaryScrollController.of(context);
    final since = stats?.stats.firstTrainedAtMs.toInt() ?? 0;
    return Scaffold(
      extendBodyBehindAppBar: stats != null,
      appBar: PersonBar(
        user: user,
        open: stats != null,
        behind: stats == null
            ? null
            : GymBroBarEmoji(user: user, scroll: scroll),
        detail: since > 0
            ? copy.gymBro.liftingSince.replaceAll(
                '{month}',
                monthYear(DateTime.fromMillisecondsSinceEpoch(since)),
              )
            : '',
        actions: [
          if (_own)
            IconButton(
              key: const Key('edit-profile'),
              tooltip: copy.gymBro.editProfile,
              onPressed: () => context.push('/settings/profile-marker'),
              icon: const Icon(AppIcons.edit),
            )
          else if (partner != null)
            _bell(partner),
        ],
      ),
      body: SafeArea(
        top: false,
        // Pulled down at its top the page would stretch away from the bar,
        // and their emoji is across the two.
        child: NotificationListener<OverscrollIndicatorNotification>(
          onNotification: (pull) {
            if (pull.leading) pull.disallowIndicator();
            return false;
          },
          child: SingleChildScrollView(
            controller: scroll,
            // Pulled past its top there would be page between the colours.
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stats != null)
                  GymBroHero(
                    user: user,
                    stats: stats.stats,
                    onAchievements: () => pushPage<void>(
                      context,
                      name: '/gym-bro/achievements',
                      page: (_) => AchievementsScreen(
                        user: user,
                        achievements: stats.stats.achievements,
                      ),
                    ),
                  ),
                if (_own && since > 0 && since < _hugedBy)
                  HugedBand(hugedYear(Clock.now())),
                if (stats != null && stats.training)
                  TrainingStrip(
                    workout: stats.workoutName,
                    onMotivate: () =>
                        showMotivateDialog(context, widget.userId),
                  ),
                if (mine.isNotEmpty && partner != null)
                  FlatRow(
                    icon: AppIcons.workout,
                    label: copy.multiplayer.suggestWorkout,
                    onTap: () => _shareWorkout(mine),
                  ),
                if (stats != null)
                  ..._numbers(me, user, stats)
                else if (_failed)
                  ReadFailed(
                    message: _own ? copy.gymBro.failedOwn : copy.gymBro.failed,
                    onRetry: _read,
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (partner != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Center(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: context.tokens.muted,
                        ),
                        onPressed: _remove,
                        icon: const Icon(AppIcons.delete),
                        label: Text(copy.multiplayer.removeFriend),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The end of the year there is to look back on.
  static int get _hugedBy =>
      DateTime(hugedYear(Clock.now()) + 1).millisecondsSinceEpoch;

  Widget _bell(TrainingPartner partner) {
    final told = MultiplayerProvider.toldOfStart(partner);
    return IconButton(
      key: const Key('gym-bro-bell'),
      tooltip: told ? copy.gymBro.notifyOn : copy.gymBro.notifyOff,
      onPressed: () => _toggleStartAlert(partner),
      icon: Icon(told ? AppIcons.bellOn : AppIcons.bellOff),
    );
  }

  /// Their lifts, then the two of you.
  List<Widget> _numbers(User me, User user, GymBroStats bro) {
    final c = copy.gymBro;
    return [
      LiftTable(
        lifts: bro.stats.lifts,
        none: _own ? c.liftsNoneOwn : c.liftsNone,
        sinceStart: bro.stats.hugerSinceStart,
        unit: context.watch<SettingsProvider>().weightUnit,
      ),
      if (!_own)
        TogetherSection(
          me: me,
          them: user,
          stats: bro.together,
          onWorkouts: () => openHistory(
            context,
            filter: HistoryFilter.trainedWith(widget.userId),
            people: [user],
          ),
        ),
    ];
  }
}

/// While they train, under the top: that they are, the workout, and
/// the button to motivate them.
class TrainingStrip extends StatelessWidget {
  final String workout;
  final VoidCallback onMotivate;

  const TrainingStrip({
    super.key,
    required this.workout,
    required this.onMotivate,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      color: t.primary,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  copy.gymBro.training,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.onPrimary,
                    fontWeight: t.weight.bold,
                    fontSize: t.size.body,
                  ),
                ),
                if (workout.isNotEmpty)
                  Text(
                    workout,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.onPrimary,
                      fontSize: t.size.small,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: t.onPrimary,
              foregroundColor: t.primary,
            ),
            onPressed: onMotivate,
            child: Text(copy.gymBro.motivate),
          ),
        ],
      ),
    );
  }
}
