import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fixnum/fixnum.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/heart_rate.dart';
import '../logic/session_state.dart';
import '../logic/user_profile.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/grpc_client.dart';
import '../services/multiplayer_service.dart';
import '../services/workout_service.dart';
import '../share/share_screen.dart';
import '../share/share_workout.dart';
import '../widgets/common/flat.dart';
import '../services/error_modal_service.dart';
import '../widgets/common/quiet_link.dart';
import '../widgets/dialogs/discard_workout_dialog.dart';
import '../widgets/heart_rate/heart_rate_chart.dart';
import '../widgets/dumbbell_icon.dart';
import '../widgets/split_bar.dart';
import '../widgets/template_offer_section.dart';
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import '../gen/copy.dart';
import 'open_loaded.dart';

/// What a workout's summary shows: the workout and its heart rate.
typedef CompletedWorkoutData = ({
  GetWorkoutResponse response,
  List<WorkoutHeartRatePoint> heartRate,
});

/// [workoutId]'s summary, from the account on this phone: no wait on the
/// network. Loaded before the page opens after a workout, so it slides in
/// whole, with nothing to swap in mid-way.
Future<CompletedWorkoutData> loadCompletedWorkout(
  WorkoutServiceWrapper service,
  String workoutId,
) async {
  final response = await service.getWorkout(workoutId);
  final heartRate = await service.getWorkoutHeartRate(workoutId);
  return (response: response, heartRate: _plausible(heartRate));
}

/// Open a finished workout loaded ([openLoaded]); whether it changed.
Future<bool?> openPastWorkout(BuildContext context, String workoutId) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded<bool>(
    context,
    '/workout/$workoutId/completed?isHistory=true',
    () => loadCompletedWorkout(service, workoutId),
  );
}

/// Only readings a heart gives: an older watch stored its sensor's 0.
List<WorkoutHeartRatePoint> _plausible(List<WorkoutHeartRatePoint> samples) => [
  for (final point in plausibleHeartRate(samples))
    WorkoutHeartRatePoint()
      ..sampledAtMs = point.sampledAtMs
      ..bpm = point.bpm,
];

/// What the server answered for a workout's heart rate, by workout, while
/// the app runs: asked once, not each time the workout is opened.
final _serverHeartRate = <String, List<WorkoutHeartRatePoint>>{};

/// [workoutId]'s heart rate from the server, for a phone that holds none
/// for it: the account a phone is given whole (a new install) leaves the
/// readings out, and the server keeps them by workout. Null offline.
Future<List<WorkoutHeartRatePoint>?> _heartRateFromServer(
  GrpcClient grpc,
  String workoutId,
) async {
  final known = _serverHeartRate[workoutId];
  if (known != null) return known;
  try {
    final samples = _plausible(
      (await grpc.workoutService.getWorkoutHeartRate(
        GetWorkoutHeartRateRequest()..workoutId = workoutId,
      )).samples,
    );
    return _serverHeartRate[workoutId] = samples;
  } catch (_) {
    return null;
  }
}

class CompletedWorkoutScreen extends StatefulWidget {
  final String workoutId;
  final bool isHistory;

  /// Just ended and not as its template had it (or started empty): the
  /// page offers to make the template match.
  final TemplateOffer? templateOffer;

  /// Already loaded ([loadCompletedWorkout]): shown from the first frame.
  final CompletedWorkoutData? loaded;

  const CompletedWorkoutScreen({
    super.key,
    required this.workoutId,
    this.isHistory = false,
    this.templateOffer,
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

  bool _isLoading = true;
  String? _loadError;
  List<User> _sessionFriends = [];
  List<WorkoutHeartRatePoint> _heartRateSamples = [];
  late TemplateOffer? _templateOffer = widget.templateOffer;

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
      _loadFriends();
      _loadHeartRate();
    }
  }

  /// [data] on the page (in initState, or with setState around it).
  void _show(CompletedWorkoutData data) {
    final response = data.response;
    _workout = response.workout;
    _summary = response.summary;
    _proposedSets = List.from(response.proposedSets);
    _completedSets = List.from(response.completedSets);
    _heartRateSamples = data.heartRate;
    _isLoading = false;
    _loadError = null;
    _sessionFriends = [];
  }

  Future<void> _loadFriends() async {
    final sessionId = _workout?.sessionId ?? '';
    if (sessionId.isEmpty) return;
    await _loadSessionFriends(
      sessionId,
      MultiplayerServiceWrapper(context.read<GrpcClient>()),
    );
  }

  /// The chart's readings from the server when this phone has none: the
  /// page is already up, and the chart joins it when they come.
  Future<void> _loadHeartRate() async {
    final workout = _workout;
    if (workout == null ||
        workout.endedAtMs == Int64.ZERO ||
        _heartRateSamples.isNotEmpty) {
      return;
    }
    final samples = await _heartRateFromServer(
      context.read<GrpcClient>(),
      widget.workoutId,
    );
    if (!mounted || samples == null || samples.isEmpty) return;
    setState(() => _heartRateSamples = samples);
  }

  Future<void> _loadWorkout() async {
    final service = context.read<WorkoutServiceWrapper>();
    try {
      _loadError = null;
      final data = await loadCompletedWorkout(service, widget.workoutId);
      if (!mounted) return;
      setState(() => _show(data));
      unawaited(_loadHeartRate());
      await _loadFriends();
    } catch (e, st) {
      debugPrint(
        'CompletedWorkoutScreen: failed to load workout ${widget.workoutId}: $e\n$st',
      );
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = copy.summary.loadFailed;
        });
      }
    }
  }

  Future<void> _loadSessionFriends(
    String sessionId,
    MultiplayerServiceWrapper service,
  ) async {
    List<User> friends = [];
    try {
      final rosters = await service.getSessionRosters([sessionId]);
      friends = [for (final r in rosters) ...r.partners];
    } catch (_) {
      friends = [];
    }
    if (mounted) {
      setState(() => _sessionFriends = friends);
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
    final hasHeartRateChart =
        workout.startedAtMs != Int64.ZERO && _heartRateSamples.isNotEmpty;
    final chartNow = workout.endedAtMs != Int64.ZERO
        ? DateTime.fromMillisecondsSinceEpoch(workout.endedAtMs.toInt())
        : DateTime.now();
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
          title: PageTitle(
            workout.name.isNotEmpty ? workout.name : copy.summary.title,
          ),
        ),
        // Just finished: Done (or back) is the way on to home, which is
        // put together under this page before it goes.
        body: ListView(
          // A pixel on top: room for the Session band's top line.
          padding: const EdgeInsets.only(top: 1, bottom: 24),
          children: [
            // The time and where it went.
            FlatSection(
              flush: true,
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
            if (_templateOffer case final offer?)
              TemplateOfferSection(
                offer: offer,
                provider: context.read<WorkoutProvider>(),
                onDone: () => setState(() => _templateOffer = null),
              ),
            // The totals in a line, ruled off from the lifts under it;
            // then each lift in a line: its sets as they went, at its
            // weight.
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.tokens.hairline),
                ),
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
                  Text(
                    [
                      '${copy.summary.total} ${summary.volumeLabel}',
                      copy.summary.setsCount.replaceAll(
                        '{n}',
                        '${summary.workingSets}',
                      ),
                      summary.caloriesLabel,
                    ].join(' · '),
                    style: context.tokens.mono(
                      TextStyle(
                        fontSize: context.tokens.size.bodyLg,
                        fontWeight: context.tokens.weight.bold,
                        color: context.tokens.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final lift in _shared(unit).lifts)
              if (lift.done.isNotEmpty) _LiftLine(lift: lift, unit: unit),
            if (hasHeartRateChart)
              FlatSection(
                flush: true,
                // The plot nearly edge to edge; its figures' grid all of it,
                // ending the section.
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
                ),
              ),
            // Who came, when someone did.
            if (_sessionFriends.isNotEmpty)
              FlatSection(
                label: copy.summary.trainedWith,
                child: _buildFriends(context),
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
          ],
        ),
      ),
    );
  }

  /// The share page, with this workout's cards.
  GetWorkoutResponse get _response => GetWorkoutResponse()
    ..workout = _workout!
    ..summary = _summary ?? WorkoutSummary()
    ..proposedSets.addAll(_proposedSets)
    ..completedSets.addAll(_completedSets);

  /// The workout rolled up as the share cards have it: each lift's working
  /// sets in the order done.
  ShareWorkout _shared(WeightUnit unit) =>
      ShareWorkout.from(response: _response, unit: unit);

  Future<void> _share(WeightUnit unit) {
    final response = _response;
    final friends = [
      for (final user in _sessionFriends)
        if (user.name.isNotEmpty) user.name,
    ];
    return openShareWorkout(
      context,
      (progress) => ShareWorkout.from(
        response: response,
        unit: unit,
        heartRate: _heartRateSamples,
        friends: friends,
        progress: progress,
      ),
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
      if (mounted) ErrorModalService.showError(cleanErrorMessage(e));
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

/// One lift in a line: its name at the left; at the right its sets as
/// circles of reps (warmups smaller, first; a drop or mini-set tight to the
/// set it follows; filled when every rep was done) and the weight. A lift
/// in a superset or circuit is marked at its left edge.
class _LiftLine extends StatelessWidget {
  final ShareLift lift;
  final WeightUnit unit;

  const _LiftLine({required this.lift, required this.unit});

  /// "185 lb"; "95–125 lb" where it changed; null for bodyweight.
  String? get _weight {
    final weights = [for (final s in lift.done) s.weightLb];
    final lo = weights.reduce(math.min);
    final hi = weights.reduce(math.max);
    if (hi <= 0) return null;
    if (lo == hi) return formatWeight(hi, unit, includeUnit: true);
    return '${formatWeight(lo, unit)}–${formatWeight(hi, unit, includeUnit: true)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weight = _weight;
    Widget circle(ShareSet set, {required bool small}) {
      final size = small ? 20.0 : (set.follows ? 24.0 : 28.0);
      final filled = !small && set.hit;
      final ink = small ? t.muted : t.text;
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? t.text : null,
          border: Border.all(color: ink, width: small ? 1 : 1.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Text(
              set.figure,
              style: t.mono(
                TextStyle(
                  fontSize: small ? t.size.caption : t.size.small,
                  fontWeight: t.weight.bold,
                  color: filled ? t.background : ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final circles = <Widget>[
      for (final w in lift.warmups)
        Padding(
          padding: const EdgeInsets.only(left: 3),
          child: circle(w, small: true),
        ),
      for (var k = 0; k < lift.done.length; k++)
        Padding(
          // A drop or mini-set sits against the set it follows.
          padding: EdgeInsets.only(
            left: k > 0 && lift.done[k].follows
                ? 0
                : (k == 0 && lift.warmups.isNotEmpty ? 8 : 4),
          ),
          child: circle(lift.done[k], small: false),
        ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: t.hairline),
          left: lift.group.isEmpty
              ? BorderSide.none
              : BorderSide(color: t.primary, width: 3),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Text(
                lift.name,
                style: TextStyle(
                  fontSize: t.size.bodyLg,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // The sets and the weight together at the right, the sets
            // wrapping onto more lines rather than crowding the name.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.6),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 0,
                runSpacing: 4,
                children: circles,
              ),
            ),
            if (weight != null)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(
                  weight,
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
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
