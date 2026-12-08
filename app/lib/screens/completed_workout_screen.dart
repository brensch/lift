import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:fixnum/fixnum.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';
import '../logic/plan_text.dart';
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
import '../widgets/set_log.dart';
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
  List<ExerciseLog> _logs = [];

  bool _isLoading = true;
  String? _loadError;
  List<User> _sessionFriends = [];
  bool _sessionFriendsLoaded = false;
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
    _logs = List.from(response.exerciseLogs);
    _heartRateSamples = data.heartRate;
    _isLoading = false;
    _loadError = null;
    _sessionFriends = [];
    _sessionFriendsLoaded = response.workout.sessionId.isEmpty;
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
      setState(() {
        _sessionFriends = friends;
        _sessionFriendsLoaded = true;
      });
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
    final ownProposedSets = _proposedSets
        .where((p) => p.workoutId == workout.id)
        .toList();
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
          actions: [
            IconButton(
              tooltip: copy.share.button,
              icon: const Icon(AppIcons.export),
              onPressed: () => _share(unit),
            ),
          ],
        ),
        // Just finished: Done (or back) is the way on to home, which is
        // put together under this page before it goes.
        body: ListView(
          // A pixel on top: room for the Session band's top line.
          padding: const EdgeInsets.only(top: 1, bottom: 24),
          children: [
            FlatSection(
              label: copy.summary.session,
              flush: true,
              // The session's totals two by two, then where its time went.
              child: Column(
                children: [
                  FlatMetricGrid(
                    columns: 2,
                    metrics: [
                      (copy.summary.duration, summary.durationLabel, null),
                      (copy.summary.calories, summary.caloriesLabel, null),
                      (copy.summary.volume, summary.volumeLabel, null),
                      (copy.summary.sets, '${summary.workingSets}', null),
                    ],
                  ),
                  FlatMetricGrid(
                    topLine: true,
                    metrics: [
                      (
                        copy.workout.lifting,
                        summary.liftingTimeLabel,
                        context.tokens.lifting,
                      ),
                      (
                        copy.workout.resting,
                        summary.restingTimeLabel,
                        context.tokens.resting,
                      ),
                      (
                        copy.workout.yapping,
                        summary.yappingTimeLabel,
                        context.tokens.yapping,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: FilledButton.icon(
                icon: const Icon(AppIcons.export),
                label: Text(copy.share.button),
                onPressed: () => _share(unit),
              ),
            ),
            if (_templateOffer case final offer?)
              TemplateOfferSection(
                offer: offer,
                provider: context.read<WorkoutProvider>(),
                onDone: () => setState(() => _templateOffer = null),
              ),
            if (hasHeartRateChart)
              FlatSection(
                label: copy.summary.heart,
                flush: true,
                // The plot nearly edge to edge; its figures' grid all of it,
                // ending the section.
                child: HeartRateChart(
                  heartRateSamples: _heartRateSamples,
                  completedSets: ownCompletedSets,
                  workoutStartedAtMs: workout.startedAtMs,
                  now: chartNow,
                  followLiveClock: false,
                  plotHeight: 150,
                  inset: 8,
                  closeGrid: false,
                ),
              ),
            // The quote it was done under; none on one from before quotes.
            if (workout.motivation.isNotEmpty)
              FlatSection(
                label: copy.motivation.title,
                child: Text(
                  workout.motivation,
                  style: TextStyle(
                    fontSize: context.tokens.size.bodyLg,
                    color: context.tokens.text,
                  ),
                ),
              ),
            FlatSection(
              label: copy.summary.trainedWith,
              child: _buildFriends(context),
            ),
            FlatHeading(copy.summary.exercises),
            for (final exercise in summary.exerciseSummaries)
              _ExerciseSummaryRow(
                exercise: exercise,
                log: _logFor(exercise.exercise),
                unit: unit,
              ),
            SetLog(
              proposedSets: ownProposedSets,
              completedSets: ownCompletedSets,
              // Shown, not written: notes are made during the workout
              // and as it ends.
              notes: workout.notes,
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
  Future<void> _share(WeightUnit unit) {
    final response = GetWorkoutResponse()
      ..workout = _workout!
      ..summary = _summary ?? WorkoutSummary()
      ..proposedSets.addAll(_proposedSets)
      ..completedSets.addAll(_completedSets);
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

  ExerciseLog? _logFor(String exercise) {
    for (final log in _logs) {
      if (log.decision.exercise == exercise) return log;
    }
    return null;
  }

  /// Who you trained with: a chip each, their emoji on their colour.
  Widget _buildFriends(BuildContext context) {
    final t = context.tokens;
    if (!_sessionFriendsLoaded || _sessionFriends.isEmpty) {
      return Text(
        _sessionFriendsLoaded ? copy.summary.solo : copy.summary.loading,
        style: TextStyle(fontSize: t.size.bodyLg, color: t.muted),
      );
    }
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

/// One exercise's totals: a full-width row, name then the numbers, then what
/// was planned and why, the weight changes along the way, and the max after.
class _ExerciseSummaryRow extends StatelessWidget {
  final ExerciseSummaryView exercise;
  final ExerciseLog? log;
  final WeightUnit unit;

  const _ExerciseSummaryRow({
    required this.exercise,
    required this.log,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final log = this.log;
    final max = exercise.maxAfter;
    final s = copy.plan.summary;
    final notes = [
      if (log != null) ...[
        s.planned.replaceAll('{plan}', planLine(log.decision, unit)),
        ...reasonLines(log.decision, unit),
        for (final change in log.changes) changeText(change, unit),
      ],
    ].where((line) => line.isNotEmpty);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            exercise.name,
            style: TextStyle(
              fontSize: t.size.subtitle,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ExerciseStatColumn(
                label: copy.summary.sets,
                value: '${exercise.totalSets}',
              ),
              _ExerciseStatColumn(
                label: copy.summary.reps,
                value: '${exercise.totalReps}',
              ),
              _ExerciseStatColumn(
                label: copy.summary.volume,
                value: exercise.volumeLabel,
              ),
              _ExerciseStatColumn(
                label: copy.summary.max,
                value: max == null
                    ? '-'
                    : maxText(
                        max,
                        unit,
                        bodyweight:
                            log != null && isBodyweightDecision(log.decision),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            copy.summary.heaviestSet.replaceAll(
              '{weight}',
              exercise.heaviestSetWeightLabel,
            ),
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
          for (final note in notes)
            Text(
              note,
              style: TextStyle(fontSize: t.size.body, color: t.muted),
            ),
        ],
      ),
    );
  }
}

class _ExerciseStatColumn extends StatelessWidget {
  final String label;
  final String value;

  const _ExerciseStatColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      children: [
        Text(
          value,
          style: t.mono(
            TextStyle(
              fontSize: t.size.subtitle,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.medium,
            color: t.muted,
          ),
        ),
      ],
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
  String get liftingTimeLabel =>
      formatDurationSummary(_s.liftingMs.toInt() ~/ 1000);
  String get restingTimeLabel =>
      formatDurationSummary(_s.restingMs.toInt() ~/ 1000);
  String get yappingTimeLabel =>
      formatDurationSummary(_s.yappingMs.toInt() ~/ 1000);

  /// The calories it burned, estimated by the core (Calorie maths).
  String get caloriesLabel =>
      copy.summary.kcal.replaceAll('{kcal}', _s.kcal.round().toString());
  int get workingSets => _s.workingSets;
  List<ExerciseSummaryView> get exerciseSummaries =>
      _s.exercises.map((e) => ExerciseSummaryView(e, unit)).toList();
}

/// Thin formatting view over the core's per-exercise [ExerciseSummary].
class ExerciseSummaryView {
  final ExerciseSummary _e;
  final WeightUnit unit;
  ExerciseSummaryView(this._e, this.unit);

  String get exercise => _e.exercise;
  int get totalSets => _e.totalSets;
  int get totalReps => _e.totalReps;
  String get name => exerciseName(_e.exercise);

  /// The lift's estimated max after this session (lb), when it has one.
  double? get maxAfter =>
      _e.estimatedMaxAfter > 0 ? _e.estimatedMaxAfter : null;
  String get volumeLabel =>
      '${compactVolume(_e.totalVolume, unit)} ${weightUnitSuffix(unit)}';
  String get heaviestSetWeightLabel => _e.heaviestSetWeight > 0
      ? formatWeight(_e.heaviestSetWeight, unit, includeUnit: true)
      : '-';
}
