import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fixnum/fixnum.dart';
import '../widgets/common/fitted_title.dart';
import '../services/app_logger.dart';
import '../logic/say_error.dart';
import 'workout/save_workout_page.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/group.pb.dart' show Achievement;
import '../logic/achievements.dart';
import '../logic/exercise_blocks.dart';
import '../services/achievements_won.dart';
import '../widgets/gym_bro/plate.dart';
import '../logic/heart_rate.dart';
import '../logic/motivation.dart';
import '../widgets/dialogs/motivation_dialog.dart';
import '../logic/session_state.dart';
import '../logic/user_profile.dart';
import '../logic/weight_units.dart';
import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/account_sync.dart';
import '../services/server_fill.dart';
import '../services/workout_service.dart';
import '../share/share_screen.dart';
import '../share/record_stickers.dart' show recordFigure, recordName;
import '../share/share_workout.dart';
import '../widgets/common/flat.dart';
import '../services/error_modal_service.dart';
import '../widgets/common/quiet_link.dart';
import '../widgets/dialogs/discard_workout_dialog.dart';
import '../widgets/heart_rate/heart_rate_chart.dart';
import '../widgets/dumbbell_icon.dart';
import '../widgets/lift_lines.dart';
import '../widgets/split_bar.dart';
import '../widgets/template_offer_section.dart';
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import '../gen/copy.dart';
import 'exercise_detail_screen.dart';
import 'open_loaded.dart';
import '../logic/clock.dart';

/// A workout just ended, as its summary opens: loaded when it could be.
typedef EndedWorkout = ({CompletedWorkoutData? loaded});

/// What a workout's summary shows: the workout and its heart rate.
typedef CompletedWorkoutData = ({
  GetWorkoutResponse response,
  List<WorkoutHeartRatePoint> heartRate,
  List<User> partners,
  List<Achievement> achievements,
});

/// Longest a past workout waits to open on the server, for what this phone
/// doesn't keep of it yet.
const _serverWait = Duration(seconds: 1);

/// [workoutId]'s summary, from the account on this phone: its heart rate
/// and who trained with you are kept here too. Loaded before the page
/// opens, so it slides in whole, with nothing to swap in mid-way. With
/// [server] (online), what isn't kept yet (an account just sent whole, a
/// session not yet asked about) is asked for first, a moment at most.
Future<CompletedWorkoutData> loadCompletedWorkout(
  WorkoutServiceWrapper service,
  String workoutId, {
  GrpcClient? server,
}) async {
  final response = await service.getWorkout(workoutId);
  final sessionId = response.workout.sessionId;
  Future<List<User>> partners() async => sessionId.isEmpty
      ? const []
      : [
          for (final r in await service.keptSessionRosters([sessionId]))
            ...r.partners,
        ];
  var heartRate = await service.getWorkoutHeartRate(workoutId);
  var people = await partners();
  if (server != null && response.workout.endedAtMs != Int64.ZERO) {
    final noHeartRate =
        heartRate.isEmpty &&
        (await service.workoutsWithoutHeartRate()).contains(workoutId);
    final noRoster =
        sessionId.isNotEmpty &&
        (await service.keptSessionRosters([sessionId])).isEmpty;
    await Future.wait([
      if (noHeartRate)
        ServerFill.workoutHeartRate(
          service,
          server,
          workoutId,
          wait: _serverWait,
        ),
      if (noRoster)
        ServerFill.rosters(service, server, [sessionId], wait: _serverWait),
    ]);
    if (noHeartRate) heartRate = await service.getWorkoutHeartRate(workoutId);
    if (noRoster) people = await partners();
  }
  return (
    response: response,
    heartRate: _plausible(heartRate),
    partners: people,
    achievements: response.workout.endedAtMs == Int64.ZERO
        ? const <Achievement>[]
        : await service.getAchievementsWon(workoutId),
  );
}

/// Open a finished workout loaded ([openLoaded]); whether it changed.
Future<bool?> openPastWorkout(BuildContext context, String workoutId) {
  final service = context.read<WorkoutServiceWrapper>();
  final server = context.read<AccountSync>().connected
      ? context.read<GrpcClient>()
      : null;
  return openLoaded<bool>(
    context,
    '/workout/$workoutId/completed?isHistory=true',
    () => loadCompletedWorkout(service, workoutId, server: server),
  );
}

/// Only readings a heart gives: an older watch stored its sensor's 0.
List<WorkoutHeartRatePoint> _plausible(List<WorkoutHeartRatePoint> samples) => [
  for (final point in plausibleHeartRate(samples))
    WorkoutHeartRatePoint()
      ..sampledAtMs = point.sampledAtMs
      ..bpm = point.bpm,
];

class CompletedWorkoutScreen extends StatefulWidget {
  final String workoutId;
  final bool isHistory;

  /// Already loaded ([loadCompletedWorkout]): shown from the first frame.
  final CompletedWorkoutData? loaded;

  const CompletedWorkoutScreen({
    super.key,
    required this.workoutId,
    this.isHistory = false,
    this.loaded,
  });

  @override
  State<CompletedWorkoutScreen> createState() => _CompletedWorkoutScreenState();
}

class _CompletedWorkoutScreenState extends State<CompletedWorkoutScreen> {
  // Self-contained data — no dependency on WorkoutProvider
  Workout? _workout;
  WorkoutSummary? _summary;
  List<ProposedSet> _proposedSets = [];
  List<CompletedSet> _completedSets = [];
  List<PersonalRecord> _records = [];

  /// The achievements it won: as this phone can tell, then as the server
  /// can.
  List<Achievement> _achievements = const [];

  bool _isLoading = true;
  String? _loadError;
  List<User> _sessionFriends = [];
  List<WorkoutHeartRatePoint> _heartRateSamples = [];

  /// Its lifts to save as a template; gone once saved.
  TemplateOffer? _templateOffer;

  /// On the way out: home is being made ready under the page.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _loadWorkout();
    } else {
      _show(loaded);
      _fillLate();
    }
  }

  /// [data] on the page (in initState, or with setState around it).
  void _show(CompletedWorkoutData data) {
    final response = data.response;
    _workout = response.workout;
    _summary = response.summary;
    _proposedSets = List.from(response.proposedSets);
    _completedSets = List.from(response.completedSets);
    _records = List.from(response.records);
    _templateOffer = response.hasTemplateOffer()
        ? response.templateOffer
        : null;
    _heartRateSamples = data.heartRate;
    _sessionFriends = data.partners;
    _achievements = data.achievements;
    _isLoading = false;
    _loadError = null;
  }

  /// What the page opened without, as the server has it, joining the page
  /// when it comes: a group workout just ended (its roster not asked about
  /// yet), or a past one the server didn't answer for in time.
  Future<void> _fillLate() async {
    final workout = _workout;
    if (workout == null || workout.endedAtMs == Int64.ZERO) return;
    unawaited(_askAchievements(workout.id));
    final missingRoster =
        workout.sessionId.isNotEmpty && _sessionFriends.isEmpty;
    final missingHeartRate = _heartRateSamples.isEmpty;
    if (!missingRoster && !missingHeartRate) return;
    if (!context.read<AccountSync>().connected) return;
    final service = context.read<WorkoutServiceWrapper>();
    final grpc = context.read<GrpcClient>();
    try {
      if (missingRoster &&
          (await service.keptSessionRosters([workout.sessionId])).isEmpty) {
        await ServerFill.rosters(service, grpc, [workout.sessionId]);
      }
      if (missingHeartRate &&
          (await service.workoutsWithoutHeartRate()).contains(workout.id)) {
        await ServerFill.workoutHeartRate(
          service,
          grpc,
          workout.id,
          wait: const Duration(seconds: 20),
        );
      }
      final data = await loadCompletedWorkout(service, widget.workoutId);
      if (!mounted) return;
      setState(() {
        _heartRateSamples = data.heartRate;
        _sessionFriends = data.partners;
      });
    } catch (_) {
      // Best effort: the page is whole without them.
    }
  }

  /// The achievements only the server can tell of (who else was there, being
  /// the first on a release) join the page when it answers.
  Future<void> _askAchievements(String workoutId) async {
    try {
      final won = await context.read<AchievementsWon?>()?.by(workoutId);
      if (won != null && mounted) setState(() => _achievements = won);
    } catch (_) {
      // Best effort: they are on the person's own page either way.
    }
  }

  Future<void> _loadWorkout() async {
    final service = context.read<WorkoutServiceWrapper>();
    try {
      _loadError = null;
      final data = await loadCompletedWorkout(service, widget.workoutId);
      if (!mounted) return;
      setState(() => _show(data));
      await _fillLate();
    } catch (e) {
      AppLogger.instance.warn(
        'Workout',
        'finished workout not read',
        error: e,
        fields: {'workoutId': widget.workoutId},
      );
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = copy.summary.loadFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_workout == null) {
      return Scaffold(
        appBar: AppBar(title: PageTitle(copy.summary.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError ?? copy.summary.loadFailed),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _loadError = null;
                    });
                    _loadWorkout();
                  },
                  child: Text(copy.summary.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final workout = _workout!;
    final ownCompletedSets = _completedSets
        .where((c) => c.workoutId == workout.id)
        .toList();
    final unit = context.watch<SettingsProvider>().weightUnit;
    final summary = WorkoutSummaryData(_summary ?? WorkoutSummary(), unit);
    final shared = _shared(unit);
    final hasHeartRateChart =
        workout.startedAtMs != Int64.ZERO && _heartRateSamples.isNotEmpty;
    final chartNow = workout.endedAtMs != Int64.ZERO
        ? DateTime.fromMillisecondsSinceEpoch(workout.endedAtMs.toInt())
        : Clock.now();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(AppIcons.back),
            onPressed: _handleBackNavigation,
          ),
          title: FittedTitle(
            workout.name.isNotEmpty ? workout.name : copy.summary.title,
            style: const TextStyle(),
            sizes: [
              (context.tokens.size.title, 1),
              (context.tokens.size.subtitle, 1),
              (context.tokens.size.body, 2),
            ],
          ),
          actions: [
            // How it went, as said when it was saved.
            if (workout.hasRating() &&
                workout.rating >= 0 &&
                workout.rating < ratingFaces.length)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Tooltip(
                  message: ratingFaces[workout.rating].$2,
                  child: Text(
                    ratingFaces[workout.rating].$1,
                    style: TextStyle(fontSize: context.tokens.size.title),
                  ),
                ),
              ),
          ],
        ),
        // Just finished: Done (or back) is the way on to home, which is
        // put together under this page before it goes.
        body: ListView(
          // A pixel on top: room for the Session band's top line.
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            // The time and where it went: opens the log of every set.
            FlatSection(
              flush: true,
              child: InkWell(
                onTap: _openLog,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SplitBar(
                      parts: [
                        (
                          copy.workout.lifting,
                          summary.liftingSeconds,
                          context.tokens.lifting,
                        ),
                        (
                          copy.workout.resting,
                          summary.restingSeconds,
                          context.tokens.resting,
                        ),
                        (
                          copy.workout.yapping,
                          summary.yappingSeconds,
                          context.tokens.yapping,
                        ),
                      ],
                      format: formatDurationSummary,
                      total: (copy.summary.duration, summary.durationLabel),
                    ),
                  ],
                ),
              ),
            ),
            // The achievements it won, then the records it set: each shared
            // by a tap.
            if (_won.isNotEmpty)
              _Achievements(
                won: _won,
                onShare: (key) => _share(unit, achievement: key),
              ),
            // The records it set, each with its own way to share it.
            if (shared.records.isNotEmpty)
              _Records(
                records: shared.records,
                unit: unit,
                onShare: (r) => _share(unit, record: r.key),
              ),
            // The totals in a line, ruled off from the lifts under it;
            // then each lift in a line: its sets as they went, at its
            // weight.
            InkWell(
              onTap: _openLog,
              child: Container(
                decoration: BoxDecoration(
                  border: RowLines(context.tokens.hairline),
                ),
                padding: const EdgeInsets.fromLTRB(
                  FlatSection.margin,
                  14,
                  FlatSection.margin,
                  14,
                ),
                // A dumbbell, then the totals: matching the heart over its
                // figures.
                child: Row(
                  children: [
                    DumbbellIcon(
                      size: context.tokens.size.bodyLg,
                      color: context.tokens.text,
                    ),
                    const SizedBox(width: 6),
                    // One line always: shrinks to fit rather than wrap.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          [
                            '${copy.summary.total} ${summary.volumeLabel}',
                            copy.summary.setsCount.replaceAll(
                              '{n}',
                              '${summary.workingSets}',
                            ),
                            summary.caloriesLabel,
                          ].join(' · '),
                          maxLines: 1,
                          softWrap: false,
                          style: context.tokens.mono(
                            TextStyle(
                              fontSize: context.tokens.size.bodyLg,
                              fontWeight: context.tokens.weight.bold,
                              color: context.tokens.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const _GoTo(),
                  ],
                ),
              ),
            ),
            LiftLines(
              lifts: [
                for (final lift in shared.lifts)
                  if (lift.done.isNotEmpty) lift,
              ],
              unit: unit,
              // Each lift opens its progress.
              onTap: (lift) => openExercise(context, lift.exercise),
            ),
            if (hasHeartRateChart)
              FlatSection(
                flush: true,
                // The plot nearly edge to edge; its figures' grid all of it,
                // ending the section. A tap anywhere opens the full chart.
                child: InkWell(
                  onTap: _openHeart,
                  child: HeartRateChart(
                    heartRateSamples: _heartRateSamples,
                    completedSets: ownCompletedSets,
                    workoutStartedAtMs: workout.startedAtMs,
                    now: chartNow,
                    followLiveClock: false,
                    plotHeight: 100,
                    inset: 8,
                    closeGrid: false,
                    quiet: true,
                    headerAction: const _GoTo(),
                  ),
                ),
              ),
            // Who came, when someone did: their chips alone, under the
            // heart rate, no band of their own.
            if (_sessionFriends.isNotEmpty)
              FlatSection(child: _buildFriends(context)),
            // The workout's quote, last.
            FlatSection(
              child: QuoteWords(
                motivationFor(_workout!),
                size: context.tokens.size.title,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
              child: FilledButton.icon(
                icon: const Icon(AppIcons.export),
                label: Text(copy.share.button),
                onPressed: () => _share(unit),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: QuietLink(
                label: copy.workout.discardWorkout,
                onPressed: _discard,
              ),
            ),
            if (_templateOffer case final offer?)
              TemplateOfferSection(
                offer: offer,
                provider: context.read<WorkoutProvider>(),
                onDone: () => setState(() => _templateOffer = null),
              ),
          ],
        ),
      ),
    );
  }

  /// What this page holds, for the pages it opens: read already.
  CompletedWorkoutData get _data => (
    response: _response,
    heartRate: _heartRateSamples,
    partners: _sessionFriends,
    achievements: _achievements,
  );

  /// The achievements it won that this version of the app knows.
  List<String> get _won => [
    for (final a in _achievements)
      if (achievementCopy(a.key) != null && a.key.isNotEmpty) a.key,
  ];

  /// Every set this workout did and its notes, as the live log has them.
  void _openLog() => context.push('/workout/${_workout!.id}/log', extra: _data);

  /// The whole heart-rate chart, to pan and zoom.
  void _openHeart() =>
      context.push('/workout/${_workout!.id}/heart', extra: _data);

  /// The share page, with this workout's cards.
  GetWorkoutResponse get _response => GetWorkoutResponse()
    ..workout = _workout!
    ..summary = _summary ?? WorkoutSummary()
    ..proposedSets.addAll(_proposedSets)
    ..completedSets.addAll(_completedSets)
    ..records.addAll(_records);

  /// The workout rolled up as the share cards have it: each lift's working
  /// sets in the order done.
  ShareWorkout _shared(WeightUnit unit) =>
      ShareWorkout.from(response: _response, unit: unit);

  /// The share page; with [record] or [achievement], open on that alone.
  Future<void> _share(WeightUnit unit, {String? record, String? achievement}) {
    final response = _response;
    final friends = [
      for (final user in _sessionFriends)
        if (user.name.isNotEmpty) user.name,
    ];
    return openShareWorkout(
      context,
      ShareWorkout.from(
        response: response,
        unit: unit,
        heartRate: _heartRateSamples,
        friends: friends,
        achievements: _won,
      ),
      name: context.read<AuthProvider?>()?.username ?? '',
      record: record,
      achievement: achievement,
    );
  }

  /// Throw the workout away, once the person confirms, and go back: it is
  /// gone from history.
  Future<void> _discard() async {
    if (!await confirmDiscardWorkout(context) || !mounted) return;
    final service = context.read<WorkoutServiceWrapper>();
    final wp = context.read<WorkoutProvider>();
    try {
      await service.discardWorkout(widget.workoutId);
    } catch (e) {
      if (mounted) ErrorModalService.showError(sayError(e));
      return;
    }
    if (wp.workout?.id == widget.workoutId) await wp.dismissEndedWorkout();
    // Home's volume, recovery and plans counted it: plan them without it.
    await wp.refreshHome();
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(true);
    } else {
      context.go('/');
    }
  }

  /// Who you trained with: a chip each, their emoji on their colour.
  Widget _buildFriends(BuildContext context) {
    final t = context.tokens;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final user in _sessionFriends)
          Container(
            // Their colour block runs to the chip's edge: it takes its corners.
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: t.panel,
              borderRadius: context.tokens.brMd,
              border: Border.all(color: t.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  color: profileColorFromHex(user.profileColorHex),
                  child: Text(
                    normalizedProfileEmoji(user.profileEmoji),
                    style: TextStyle(fontSize: t.size.titleLg, height: 1),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    user.name.isNotEmpty ? user.name : user.id,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Done, or back: home is made ready under this page (the workout put
  /// away, the next plans in), and only then does the page go, so home is
  /// never built while it slides away.
  Future<void> _handleBackNavigation() async {
    if (_leaving) return;
    if (!widget.isHistory) {
      final wp = context.read<WorkoutProvider>();
      if (wp.workout?.id == widget.workoutId && !wp.hasActiveWorkout) {
        _leaving = true;
        await wp.dismissEndedWorkout();
        if (!mounted) return;
      } else if (wp.workout?.id == widget.workoutId) {
        wp.leaveWhenEnded();
      }
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/');
    }
  }
}

/// The achievements a workout won, a line each as the achievements page has
/// them: its picture, its name, what is said of it and what it took. A tap
/// shares that one alone.
class _Achievements extends StatelessWidget {
  final List<String> won;
  final ValueChanged<String> onShare;

  const _Achievements({required this.won, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final quiet = TextStyle(fontSize: t.size.small, color: t.muted);
    return DecoratedBox(
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Column(
        children: [
          for (final key in won)
            if (achievementCopy(key, earned: true) case (
              final name,
              final said,
            ))
              InkWell(
                onTap: () => onShare(key),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    FlatSection.margin,
                    10,
                    4,
                    10,
                  ),
                  child: Row(
                    children: [
                      AchievementPlate(key, earned: true, size: 64),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: t.size.bodyLg,
                                fontWeight: t.weight.bold,
                                color: t.text,
                              ),
                            ),
                            Text(said, style: quiet),
                            Text(
                              achievementCopy(key)!.$2,
                              style: quiet.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: copy.summary.shareAchievement,
                        icon: Icon(AppIcons.export, color: t.text),
                        onPressed: () => onShare(key),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// The records a workout set, a line each: the trophy, the lift and what
/// kind of record, the figure set and the one it beat, and a button that
/// shares that record alone.
class _Records extends StatelessWidget {
  final List<WorkoutRecord> records;
  final WeightUnit unit;
  final ValueChanged<WorkoutRecord> onShare;

  const _Records({
    required this.records,
    required this.unit,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      padding: const EdgeInsets.fromLTRB(FlatSection.margin, 10, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in records)
            Row(
              children: [
                Icon(AppIcons.trophy, size: t.size.bodyLg, color: t.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [?r.lift?.name, recordName(r.kind)].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: t.size.body,
                          fontWeight: t.weight.bold,
                          color: t.text,
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: recordFigure(r, r.value, unit),
                              style: t.mono(
                                TextStyle(
                                  fontWeight: t.weight.bold,
                                  color: t.text,
                                ),
                              ),
                            ),
                            TextSpan(
                              text:
                                  '  ${copy.share.recordWas.replaceAll('{was}', recordFigure(r, r.previous, unit))}',
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: t.size.body, color: t.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: copy.summary.shareRecord,
                  icon: Icon(AppIcons.export, color: t.text),
                  onPressed: () => onShare(r),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// At the end of a line that opens a page of its own.
class _GoTo extends StatelessWidget {
  const _GoTo();

  @override
  Widget build(BuildContext context) => Icon(
    AppIcons.goTo,
    size: context.tokens.size.bodyLg,
    color: context.tokens.muted,
  );
}

/// Thin formatting view over the core's [WorkoutSummary]. The numbers are
/// already rolled up; this only turns them into display strings.
class WorkoutSummaryData {
  final WorkoutSummary _s;
  final WeightUnit unit;
  WorkoutSummaryData(this._s, this.unit);

  String get durationLabel =>
      formatDurationSummary(_s.durationMs.toInt() ~/ 1000);
  String get volumeLabel =>
      '${compactVolume(_s.totalVolume, unit)} ${weightUnitSuffix(unit)}';
  int get liftingSeconds => _s.liftingMs.toInt() ~/ 1000;
  int get restingSeconds => _s.restingMs.toInt() ~/ 1000;
  int get yappingSeconds => _s.yappingMs.toInt() ~/ 1000;

  /// The calories it burned, estimated by the core (Calorie maths).
  String get caloriesLabel =>
      copy.summary.kcal.replaceAll('{kcal}', _s.kcal.round().toString());
  int get workingSets => _s.workingSets;
}
