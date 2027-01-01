import 'dart:convert';
import 'dart:async';
import 'dart:collection';
import 'dart:io' show Platform;
import 'dart:math' show max, min;
import 'package:flutter/foundation.dart'
    show ValueListenable, visibleForTesting;
import 'package:material_ui/material_ui.dart';
import 'package:fixnum/fixnum.dart';
import '../huged/reminder.dart';
import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../logic/motivation.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/account.pb.dart'
    show ExerciseDraft, ImportFileResponse, PreviewImportResponse;
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/wearable.pb.dart';
import '../services/due_reminder.dart';
import '../services/permissions_service.dart';
import '../services/first_workout.dart';
import '../services/audio.dart';
import '../logic/exercise_blocks.dart';
import '../logic/heart_rate.dart';
import '../logic/session_state.dart';
import '../logic/set_labels.dart';
import '../logic/weight_units.dart' show Dumbbells;
import '../providers/settings_provider.dart';
import '../services/live_status.dart';
import '../services/local_core.dart' show CoreException;
import '../services/pace_cues.dart';
import '../services/workout_service.dart';
import '../providers/sound_provider.dart';
import '../services/end_alerts.dart';
import '../services/notification_service.dart';
import '../services/health_saves.dart';
import '../services/health_service.dart' show HealthService;
import '../services/error_modal_service.dart';
import '../logic/exercises.dart';
import '../services/app_logger.dart';
import '../theme/schlift_spec.dart';
import '../logic/clock.dart';
import '../logic/workout_timers.dart';

/// The workout under way and the home around it, as the core on this phone
/// says they are. Every action is one call into the core (see
/// [WorkoutServiceWrapper]) and the answer is the new state — there is no
/// copy of the rules here, and nothing waits on the network.
class WorkoutProvider extends ChangeNotifier with WidgetsBindingObserver {
  static const int _maxWearHeartRateSamplesInMemory = 50000;

  final WorkoutServiceWrapper _service;
  final SettingsProvider _settingsProvider;
  SoundProvider? _soundProvider;
  double _bodyWeightKg = 0;

  /// Called once endWorkout() has recorded the end, with the finished
  /// workout's id. The app shell opens the summary (with any template
  /// offer), for an end on the phone or the watch alike, and completes once
  /// it is in place: only then are the pages under it (and the watch) told,
  /// so their rebuild never lands in its transition. Home moves on when the
  /// summary is left ([dismissEndedWorkout]).
  Future<void> Function(String workoutId)? onWorkoutEnded;

  /// Whether every app reads the newer ways of doing a set, as the server
  /// last said: only then are they offered.
  bool get setOptions => _setOptions;
  bool _setOptions = false;

  /// Whether every app reads a change taken back: only then is Undo offered.
  bool _revertChanges = false;

  /// What the server says now, kept on this phone.
  Future<void> keepOptions({
    required bool setOptions,
    required bool revertChanges,
  }) async {
    if (setOptions == _setOptions && revertChanges == _revertChanges) return;
    try {
      _readOptions(
        await _service.phoneOptions(
          setOptions: setOptions,
          revertChanges: revertChanges,
        ),
      );
      notifyListeners();
    } catch (e) {
      // Asked again the next time the app opens.
      AppLogger.instance.warn('Workout', 'set options not kept', error: e);
    }
  }

  /// Called when a workout has started: the app shell reads the body
  /// weight from Health then, so the workout's calories count the latest.
  void Function()? onWorkoutStarted;

  void setBodyWeightKg(double kg) => _bodyWeightKg = kg;

  String? _lastLoadError;

  // The workout on screen: the active one, or the one just ended.
  Workout? _workout;
  List<ProposedSet> _proposed = [];
  List<CompletedSet> _completed = [];
  Set<String> _passedWarmups = {};
  Set<String> _firstTimeSets = {};
  List<ExerciseLog> _logs = [];
  WorkoutSummary? _summary;
  WorkoutLeft? _left;
  List<PastNote> _pastNotes = const [];

  String _rungQuestion = '';
  // The lift just finished that asks how it went, and what each finished
  // lift is given next time, as the core has them.
  String _liftQuestion = '';
  List<NextTime> _nextTimes = const [];
  // The lift whose next time the banner is showing, until [_toldUntil].
  String _told = '';
  DateTime? _toldUntil;
  Timer? _toldTimer;
  int _restIfDoneMs = 0;
  // The set just done: the banner keeps its circle until [_askedUntil], so
  // a tap there takes a rep off it instead of starting the next set; each
  // tap moves the time on. Then the banner goes on to the next set.
  String _asked = '';
  DateTime? _askedUntil;
  Timer? _askedTimer;

  /// How long the banner keeps a set just done, from the last tap on it.
  static const oneLessWindow = Duration(milliseconds: 1250);

  /// The workout tutorial's: a set just done is held for as long as it takes,
  /// not [heldFor]'s moment. Its ring runs down over `window` and stops with
  /// `stopsAt` of it left, until [releaseDone].
  ({Duration window, double stopsAt})? doneHold;

  /// How long the banner says what an answer made next time.
  static const toldWindow = Duration(seconds: 5);

  /// The least time a finished lift's question stays up: a rest that ends
  /// sooner doesn't take it away.
  static const liftQuestionWindow = Duration(seconds: 30);

  ProposedSet? _nextUp;
  WorkoutStateSnapshot? _snapshot;
  GetHomeResponse? _home;

  final List<WorkoutHeartRatePoint> _wearHeartRateSamples = [];
  final Set<String> _wearHeartRateBatchIds = <String>{};
  final Set<int> _wearHeartRateSampleTimestamps = <int>{};
  final List<WorkoutHeartRatePoint> _unsavedHeartRate = [];

  /// The heart rate being written, until nothing heard is left unwritten.
  Future<void>? _heartRateSaving;

  // On screen: resumed, or inactive (behind Control Center, a call banner or
  // the app switcher), when it still ticks. Who gives a rest's cue then is
  // said in [didChangeAppLifecycleState].
  bool _onScreen = _isOnScreen(WidgetsBinding.instance.lifecycleState);

  /// What rings when a rest, a timed set or a Time page timer ends; none in
  /// a sandbox.
  late final EndAlerts? _ends = _sandbox
      ? null
      : EndAlerts(
          sound: () => knownSoundPreset(_soundProvider?.currentPreset),
          cue: _cue,
          onScreen: _onScreen,
          booking: _wantsNotification(WidgetsBinding.instance.lifecycleState),
        );

  /// The next moment the workout turns over by itself ([_scheduleMoment]).
  Timer? _moment;
  final ValueNotifier<WorkoutHeartRatePoint?> _latestBeat = ValueNotifier(null);
  final List<ExerciseBlock> _blocksCache = [];
  late final UnmodifiableListView<WorkoutHeartRatePoint>
  _wearHeartRateSamplesView = UnmodifiableListView(_wearHeartRateSamples);

  /// [sandbox] is the tutorial's provider: an in-memory account behind it
  /// and nothing real in front. It never schedules or cancels OS
  /// notifications, plays no sound, writes nothing to the health platform
  /// and leaves the notification tap handler to the real provider.
  ///
  /// [healthSaves] keeps the finished workouts owed to Health; by default
  /// the real one, and none in a sandbox or where there is no Health (the
  /// desktop build).
  WorkoutProvider(
    this._service,
    this._settingsProvider, {
    bool sandbox = false,
    HealthSaves? healthSaves,
  }) : _sandbox = sandbox {
    _healthSaves =
        healthSaves ??
        (sandbox || !HealthService.available ? null : HealthSaves(_service));
    WidgetsBinding.instance.addObserver(this);
    if (!sandbox) PermissionsService.instance.addListener(_onPermissions);
    final ends = _ends;
    if (ends == null) return;
    timers
      ..onRunning = ((w, at) =>
          ends.running(NotificationService.timerId(w.id), (
            kind: NotificationKind.timer,
            atMs: at.millisecondsSinceEpoch,
            title: copy.timerNotification.title,
            body: copy.timerNotification.body,
          )))
      ..onStopped = ((w) => ends.stopped(NotificationService.timerId(w.id)))
      ..onRanOut = ((w) => ends.ranOut(NotificationService.timerId(w.id)));
  }

  /// The workout is over: its status goes, and nothing rings for it.
  Future<void> _quiet() async {
    final ends = _ends;
    if (ends == null) return;
    ends.clear();
    await NotificationService.cancelWorkout();
  }

  /// The app's own cue that something ended: the sound picked, and a buzz.
  /// A watch may be buzzing for the end of the set being lifted.
  void _cue(NotificationKind kind) {
    _soundProvider?.playCurrentSound();
    if (kind == NotificationKind.timer || !watchCues) {
      unawaited(NotificationService.playRestCompletionHaptic());
    }
  }

  /// Notifications turned on mid-workout (in Settings, or from the notice
  /// above the workout): the lock screen gets the workout now, not at the
  /// next set.
  bool _notificationsOn = false;
  void _onPermissions() {
    final on =
        PermissionsService.instance.stateOf(AppPermission.notifications) ==
        PermissionState.on;
    final turnedOn = on && !_notificationsOn;
    _notificationsOn = on;
    if (turnedOn && hasActiveWorkout) _showLiveStatus();
  }

  final bool _sandbox;

  /// The timers and stopwatches of this provider's workout: the app's, or a
  /// sandbox's own, so its workout never touches the real one's.
  late final WorkoutTimers timers = _sandbox
      ? WorkoutTimers.sandbox()
      : WorkoutTimers.instance;
  late final HealthSaves? _healthSaves;

  int get _nowMs => Clock.nowMs();

  void setSoundProvider(SoundProvider provider) {
    _soundProvider = provider;
  }

  static bool _isOnScreen(AppLifecycleState? state) =>
      state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;

  /// Whether the phone is to have what is running booked, as the app starts.
  /// Null is an app started off screen (iOS does for what the watch sends):
  /// the engine says nothing until its view is about to show.
  static bool _wantsNotification(AppLifecycleState? state) =>
      iPhone ? state != AppLifecycleState.resumed : !_isOnScreen(state);

  /// Whether this is an iPhone; a test says so.
  @visibleForTesting
  static bool iPhone = Platform.isIOS;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final onScreen = _isOnScreen(state);
    // An app swiped away in the app switcher goes from inactive straight to
    // gone, so the phone has everything booked from inactive on. An iPhone
    // shows no notification of an inactive app's, which gives the cue itself;
    // Android does, so there the app has left, unless it may show none. Not
    // on its way back (inactive again, from off screen): what ended meanwhile
    // is old news.
    final leaving = state == AppLifecycleState.inactive && _onScreen;
    final phoneRings =
        !iPhone &&
        PermissionsService.instance.stateOf(AppPermission.notifications) !=
            PermissionState.off;
    // First: what ended meanwhile is caught up on below, and the phone rang
    // for it.
    _ends?.moved(
      onScreen: onScreen && !(leaving && phoneRings),
      booking: _wantsNotification(state) || leaving,
    );
    if (onScreen != _onScreen) {
      _onScreen = onScreen;
      if (onScreen) {
        // Timers don't run while the app is away: catch up on what
        // happened meanwhile.
        _onMoment();
        timers.catchUp();
        unawaited(refreshHomeIfOld());
        // An iPhone starts a Live Activity only with the app in front: a
        // workout begun from the watch gets its status now.
        if (hasActiveWorkout) _showLiveStatus();
        _flushHealthSaves();
      }
      _paceOn();
    }
  }

  // ── State from the core ──

  void _applyWorkoutResponse(GetWorkoutResponse response) {
    ExerciseCatalog.learn(response.exercises.map(CatalogExercise.from));
    _resetWearHeartRateBufferIfWorkoutChanged(response.workout.id);
    _workout = response.workout;
    // The Time page's timers are the workout under way's, and go with it.
    timers.keepOnly(
      response.workout.endedAtMs == Int64.ZERO ? response.workout.id : null,
    );
    _proposed = List.of(response.proposedSets)
      ..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
    _completed = List.of(response.completedSets);
    _passedWarmups = response.passedWarmupIds.toSet();
    _firstTimeSets = response.firstTimeSetIds.toSet();
    _logs = List.of(response.exerciseLogs);
    _summary = response.hasSummary() ? response.summary : null;
    _left = response.hasLeft() ? response.left : null;
    _pastNotes = List.of(response.pastNotes);
    _rungQuestion = response.rungQuestionSetId;
    _liftQuestion = response.liftQuestion;
    _nextTimes = List.of(response.nextTimes);
    _restIfDoneMs = response.restIfDoneMs.toInt();
    _lastChange = response.hasLastChange() ? response.lastChange : null;
    _nextUp = response.hasNextUpSet() ? response.nextUpSet : null;
    _applyStateSnapshot(
      response.hasStateSnapshot() ? response.stateSnapshot : null,
    );
    _blocksCache
      ..clear()
      ..addAll(blocksFromSets(_proposed));
    _showLiveStatus();
    if (hasActiveWorkout) {
      unawaited(planLifts(_proposed.map((s) => s.exercise)));
    }
  }

  /// Plans of lifts Home has none for, by lift ([planLifts]).
  final _otherPlans = <String, ExercisePlan>{};

  /// The lifts asked for since Home last changed, those there is no plan for
  /// too: they aren't asked for again until it does.
  final _planned = <String, Future<void>>{};

  /// Have a plan for each of [lifts], for its step and what loads it: Home
  /// has those in use, not one about to be done for the first time.
  Future<void> planLifts(Iterable<String> lifts) async {
    if (_home == null) return;
    final home = {for (final plan in plans) plan.decision.exercise};
    final others = {
      for (final l in lifts)
        if (!home.contains(l)) l,
    };
    final missing = [
      for (final l in others)
        if (!_planned.containsKey(l)) l,
    ];
    if (missing.isNotEmpty) {
      final asked = _planOthers(missing);
      for (final l in missing) {
        _planned[l] = asked;
      }
    }
    await Future.wait([for (final l in others) ?_planned[l]]);
  }

  Future<void> _planOthers(List<String> lifts) async {
    final user = _userId;
    try {
      final planned = (await planTemplate(lifts)).plans;
      if (_home == null || _userId != user) return;
      var changed = false;
      for (final plan in planned) {
        final lift = plan.decision.exercise;
        changed |= _otherPlans[lift] != plan;
        _otherPlans[lift] = plan;
      }
      if (changed) notifyListeners();
    } catch (e) {
      AppLogger.instance.warn('Workout', 'lifts not planned', error: e);
    }
  }

  /// Keep the live status (LiveStatus) saying what the workout is at: the
  /// stage and the set in hand. Gone once the workout is over.
  void _showLiveStatus() {
    if (_sandbox) return;
    final set = doneTargetSet;
    final snapshot = _snapshot;
    if (!hasActiveWorkout || set == null) {
      unawaited(LiveStatus.cancel());
      return;
    }
    final now = Clock.nowMs();
    final stage = stageOf(snapshot, now);
    final restEnd = snapshot?.restUntilMs.toInt() ?? 0;
    final resting =
        stage.state == WorkoutState.WORKOUT_STATE_RESTING && restEnd > now;
    // A timed or paced set counts down to its end, then only says so.
    final setEnd = stage.state == WorkoutState.WORKOUT_STATE_LIFTING
        ? timedSetEndMs(snapshot!)
        : null;
    final timing = setEnd != null && setEnd > now;
    final short = copy.workoutStatus.short;
    LiveStatusPhase phase(
      WorkoutState state,
      String label, {
      int? clockMs,
      bool countDown = false,
    }) {
      final color = stageColor(state, schliftSpec);
      return LiveStatusPhase(
        stage: label,
        short: switch (state) {
          WorkoutState.WORKOUT_STATE_LIFTING => short.lifting,
          WorkoutState.WORKOUT_STATE_RESTING => short.resting,
          WorkoutState.WORKOUT_STATE_YAPPING => short.yapping,
          _ => short.ready,
        },
        glyph: switch (state) {
          WorkoutState.WORKOUT_STATE_LIFTING =>
            copy.workoutStatus.glyph.lifting,
          WorkoutState.WORKOUT_STATE_RESTING =>
            copy.workoutStatus.glyph.resting,
          WorkoutState.WORKOUT_STATE_YAPPING =>
            copy.workoutStatus.glyph.yapping,
          _ => copy.workoutStatus.glyph.ready,
        },
        exercise: exerciseName(set.exercise),
        detail: copy.workoutStatus.body
            .replaceAll('{set}', setTextFor(set, _settingsProvider.weightUnit))
            .replaceAll('{position}', setLineFor(set, _proposed)),
        color: color,
        ink: schliftSpec.inkOn(color),
        clockMs: clockMs,
        countDown: countDown,
      );
    }

    unawaited(
      LiveStatus.show(
        now: phase(
          stage.state,
          stage.state == WorkoutState.WORKOUT_STATE_LIFTING
              ? copy.workout.lifting
              : stage.label,
          clockMs: switch (stage.state) {
            WorkoutState.WORKOUT_STATE_LIFTING =>
              timing
                  ? setEnd
                  : setEnd != null
                  ? null
                  : snapshot!.liftingStartedAtMs.toInt(),
            WorkoutState.WORKOUT_STATE_RESTING => restEnd,
            WorkoutState.WORKOUT_STATE_YAPPING => restEnd,
            _ => null,
          },
          countDown: resting || timing,
        ),
        // The rest over and nothing started: yapping, from that moment.
        then: resting
            ? phase(
                WorkoutState.WORKOUT_STATE_YAPPING,
                copy.workout.yapping,
                clockMs: restEnd,
              )
            : timing
            ? phase(WorkoutState.WORKOUT_STATE_LIFTING, copy.workout.lifting)
            : null,
        thenAtMs: resting
            ? restEnd
            : timing
            ? setEnd
            : null,
      ),
    );
  }

  /// Read the workout on screen again from the core: after a change, or
  /// when time alone moves its state on (a rest running out).
  Future<void> _reload() async {
    final workout = _workout;
    if (workout == null) return;
    final read = await _service.getWorkout(workout.id);
    // Over, or another's turn, while it was read.
    if (_workout?.id != workout.id) return;
    _applyWorkoutResponse(read);
    notifyListeners();
  }

  /// Apply one change to the workout on screen.
  Future<void> _mutate(WorkoutMutation mutation) async {
    final id = _workout?.id;
    if (id == null) return;
    try {
      final response = await _service.appendWorkoutMutations([mutation]);
      if (response.hasWorkoutState() && _workout?.id == id) {
        _applyWorkoutResponse(response.workoutState);
      }
      notifyListeners();
      // A change on offer goes once the set it changes is done.
      if (workoutChange != null) unawaited(refreshChanges());
    } catch (e) {
      _handleError(e);
    }
  }

  String get _workoutId => _workout!.id;

  void _handleError(Object e) {
    // The account switched while the call was in flight: the result was
    // dropped on purpose, so there is nothing to show the person.
    if (e is StaleAccountError) return;
    AppLogger.instance.error('Workout', 'core call failed', error: e);
    ErrorModalService.showError(sayError(e));
  }

  // ── Rest end: sound and state ──

  /// A snapshot is a photo of one instant: once the rest it shows has run
  /// out the workout is yapping, so ask the core again.
  void _reloadWhenRestEnds() {
    final snapshot = _snapshot;
    if (snapshot == null || !hasActiveWorkout) return;
    if (snapshot.state != WorkoutState.WORKOUT_STATE_RESTING ||
        stateAt(snapshot, _nowMs) == WorkoutState.WORKOUT_STATE_RESTING) {
      return;
    }
    if (!_reloading) unawaited(_reloadRestEnded(snapshot.restUntilMs));
  }

  /// One read at a time, and one for each rest that runs out ([restEnd]):
  /// another may have while this one was read. The same one is never asked
  /// about again from here, whatever the answer says or if there is none:
  /// asked at once it would only say the same, over and over. The stage
  /// shown is right without it ([stateAt]).
  Future<void> _reloadRestEnded(Int64 restEnd) async {
    _reloading = true;
    try {
      await _reload();
    } on StaleAccountError {
      // Another account now: this one's workout went with it.
    } catch (e) {
      AppLogger.instance.error(
        'Workout',
        'reading at a rest end failed',
        error: e,
      );
    }
    _reloading = false;
    if (_snapshot?.restUntilMs != restEnd) _reloadWhenRestEnds();
  }

  bool _reloading = false;

  void _applyStateSnapshot(WorkoutStateSnapshot? snapshot) {
    _snapshot = snapshot;
    _scheduleMoment();
    _paceOn();
    final ending = snapshot == null ? null : _endingOf(snapshot);
    if (ending == null) {
      _ends?.stopped(NotificationService.restId);
    } else {
      _ends?.running(NotificationService.restId, ending);
    }
  }

  /// What [snapshot] shows running, and what to say when it ends: a rest,
  /// or the seconds of a timed or paced set. Null for anything else.
  Ending? _endingOf(WorkoutStateSnapshot snapshot) {
    if (snapshot.state == WorkoutState.WORKOUT_STATE_RESTING) {
      final restUntil = snapshot.restUntilMs.toInt();
      if (restUntil == 0) return null;
      return (
        kind: NotificationKind.rest,
        atMs: restUntil,
        title: copy.restNotification.title,
        body: _nextSetBody(),
      );
    }
    final end = timedSetEndMs(snapshot);
    if (snapshot.state != WorkoutState.WORKOUT_STATE_LIFTING || end == null) {
      return null;
    }
    final set = snapshot.displaySet;
    final text = copy.restNotification;
    return (
      kind: NotificationKind.rest,
      atMs: end,
      title: text.setTitle,
      body: text.setBody
          .replaceAll('{exercise}', exerciseName(set.exercise))
          .replaceAll('{reps}', repsLabel(set, set.targetReps, done: true)),
    );
  }

  // ── A paced set ──

  late final _paceCues = PaceCues(
    tick: () => unawaited(_soundProvider?.playTick()),
    buzzes: () => !watchCues,
  );

  /// The set a watch buzzes for: its id, when it was started, and when the
  /// watch last said so.
  ({String setId, int startedAtMs, int heardAtMs})? _watchCueing;

  /// A watch says it again at the first rep past ten seconds, a rep being up
  /// to thirty. One not heard for this long is out of reach or off, and this
  /// phone buzzes again.
  static const _cueingLapsesMs = 45 * 1000;

  /// A watch says it buzzes for [setId], started at [startedAtMs]: this
  /// phone then only ticks for it.
  void watchCueing(String setId, int startedAtMs) => _watchCueing = (
    setId: setId,
    startedAtMs: startedAtMs,
    heardAtMs: Clock.nowMs(),
  );

  /// Whether a watch buzzes for the set being lifted.
  @visibleForTesting
  bool get watchCues {
    final w = _workout;
    final cueing = _watchCueing;
    return w != null &&
        cueing != null &&
        w.liftingSetId == cueing.setId &&
        w.liftingStartedAtMs.toInt() == cueing.startedAtMs &&
        Clock.nowMs() - cueing.heardAtMs < _cueingLapsesMs;
  }

  /// Tick the paced set being lifted, while the app is on screen.
  void _paceOn() {
    if (_sandbox) return;
    final snapshot = _snapshot;
    final pace = snapshot == null || !_onScreen || !hasActiveWorkout
        ? null
        : paceOf(snapshot);
    if (pace != null) unawaited(_soundProvider?.prepareTick());
    _paceCues.follow(pace);
  }

  /// The start of [setId] taken back: a paced set tapped again before it has
  /// a rep. Nothing if it has moved on from that start.
  Future<void> takeStartBack(String setId, {required int startedAtMs}) async {
    final w = _workout;
    if (w == null ||
        w.liftingSetId != setId ||
        w.liftingStartedAtMs.toInt() != startedAtMs) {
      return;
    }
    // Out and in again, as one: every app reads that as not started.
    await planSets([
      SetPlan(proposedSetId: setId, cancelled: true),
      SetPlan(proposedSetId: setId, cancelled: false),
    ]);
  }

  /// One timer, at the next moment the workout turns over by itself: the
  /// rest running out, or a timed set's seconds. Nothing ticks between: the
  /// clocks on screen redraw themselves on their own seconds
  /// (`SecondsBuilder`).
  void _scheduleMoment() {
    _moment?.cancel();
    _moment = null;
    final snapshot = _snapshot;
    if (snapshot == null || !hasActiveWorkout) return;
    final nowMs = _nowMs;
    final ahead = [
      snapshot.restUntilMs.toInt(),
      ?timedSetEndMs(snapshot),
      ?_liftQuestionUntilMs,
    ].where((at) => at > nowMs);
    if (ahead.isEmpty) return;
    final at = ahead.reduce(min);
    // A millisecond past it, so the moment has come when it is read.
    _moment = Timer(Duration(milliseconds: at - nowMs + 1), _onMoment);
  }

  void _onMoment() {
    // The rest's or the timed set's end, if this is it.
    _ends?.ranOut(NotificationService.restId);
    _reloadWhenRestEnds();
    notifyListeners();
    _scheduleMoment();
  }

  void _stopMoments() {
    _moment?.cancel();
    _moment = null;
    _paceCues.stop();
  }

  // ── Reads ──

  String? get lastLoadError => _lastLoadError;

  /// What the startup error screen's Retry runs: opening the account again
  /// (set by the app shell), not just a load, since a load waits on an
  /// account that may never have opened.
  Future<void> Function()? onRetryStartup;

  /// The account couldn't be opened at all: shown as a failed load.
  void reportLoadError(Object error) {
    _lastLoadError = sayError(error);
    notifyListeners();
  }

  Workout? get workout => _workout;
  List<ProposedSet> get proposedSets => _proposed;
  List<CompletedSet> get completedSets => _completed;

  /// The home: templates, plans, volume, recovery, the suggestion.
  /// Null until the first load.
  GetHomeResponse? get home => _home;

  /// Whether the account is onboarded, null until the first home. The
  /// router listens to this alone, not to every change of the workout.
  ValueListenable<bool?> get onboarded => _onboarded;
  final ValueNotifier<bool?> _onboarded = ValueNotifier(null);

  /// Whether Home has something to show: its home, what went wrong
  /// loading it, or the workout under way. The app opens on its launch
  /// page until then, so Home opens drawn.
  ValueListenable<bool> get started => _started;
  final ValueNotifier<bool> _started = ValueNotifier(false);

  @override
  void notifyListeners() {
    _started.value =
        _home != null || _lastLoadError != null || hasActiveWorkout;
    super.notifyListeners();
  }

  /// Changes others sent: waiting first (oldest first), then the answered.
  List<Change> _changes = const [];
  List<Change> get changes => _changes;
  List<Change> get pendingChanges => [
    for (final c in _changes)
      if (c.state == ChangeState.CHANGE_STATE_UNSPECIFIED) c,
  ];

  /// Whether an assistant of the person's own sent [change].
  bool isMine(Change change) =>
      _userId != null && change.from == 'person:$_userId';

  /// The changes as if just read: for a widget test.
  @visibleForTesting
  set debugChanges(List<Change> changes) {
    _changes = changes;
    notifyListeners();
  }

  Future<void> refreshChanges() async {
    try {
      _changes = (await _service.getChanges()).changes;
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn('Workout', 'getChanges failed', error: e);
    }
  }

  /// The change to offer in the bar during a workout: waiting, still
  /// applying, to this workout, and to the programme with it where it is from
  /// now on; the newest when there are several. One of the person's own
  /// assistant's is too, whatever it is to ("make that from now on", with
  /// today so already): they have just asked for it. Null when there's none.
  Change? get workoutChange {
    final id = _workout?.id;
    if (id == null || isWorkoutEnded) return null;
    for (final c in pendingChanges.reversed) {
      if (c.problem.isEmpty &&
          c.steps.isNotEmpty &&
          (isMine(c) || c.steps.any((s) => s.kind == 'workout')) &&
          c.steps.every((s) => s.kind != 'workout' || s.workoutId == id)) {
        return c;
      }
    }
    return null;
  }

  /// Accept or decline [changes], each on its own, in order; why the first
  /// that didn't apply wasn't made. Null when they were all answered.
  Future<String?> answerChanges(List<Change> changes, bool accept) async {
    String? problem;
    try {
      final response = await _service.answerChanges([
        for (final c in changes) c.id,
      ], accept);
      if (response.problem.isNotEmpty) {
        problem = response.problem;
      } else {
        // Answered: gone from what waits, even if looking again fails.
        final ids = {for (final c in changes) c.id};
        _changes = [
          for (final c in _changes)
            if (!ids.contains(c.id)) c,
        ];
        notifyListeners();
      }
    } catch (e) {
      AppLogger.instance.warn(
        'Workout',
        'answerChange failed',
        error: e,
        fields: {'accept': accept},
      );
      problem = copy.changes.answerFailed.replaceAll('{error}', sayError(e));
    }
    // What was answered shows, whichever way it went: the workout and
    // Home moved with an accepted change. A failure to look again leaves
    // the answer as it was; the next look shows it.
    try {
      if (accept && _workout != null) await _reload();
      _setHome(await _service.getHome());
    } catch (e) {
      AppLogger.instance.warn(
        'Workout',
        'reading after an answer failed',
        error: e,
      );
    }
    await refreshChanges();
    return problem;
  }

  /// The day, and the time zone, Home was planned for: it suggests by the
  /// day, and counts recovery to the moment.
  (int, int, int, Duration)? _homeOf;

  static (int, int, int, Duration) _today() {
    final now = Clock.now();
    return (now.year, now.month, now.day, now.timeZoneOffset);
  }

  /// Plan Home again if the day (or the time zone) has moved on since: at
  /// midnight, and on coming back to an app left open overnight.
  Future<void> refreshHomeIfOld() async {
    if (_home == null || _homeOf == _today()) return;
    await refreshHome();
  }

  void _setHome(GetHomeResponse? home) {
    // Changes arrive with everything else: look again when Home does.
    if (!_sandbox) unawaited(refreshChanges());
    _home = home;
    _planned.clear();
    _homeOf = _today();
    _onboarded.value = home?.onboarded;
    // The reminder follows what's due: a workout done, the program changed.
    if (!_sandbox) unawaited(DueReminder.sync(home));
    if (!_sandbox && home != null) unawaited(HugedReminder.sync(_service));
  }

  List<WorkoutTemplate> get templates => _home?.templates ?? const [];

  /// One lap of the rotation: sets per muscle and what is wrong with it.
  RotationCheck? get rotationCheck => _home?.rotationCheck;

  /// The exercises in use, each planned at the home's now on its own.
  List<ExercisePlan> get plans => _home?.plans ?? const [];

  /// One exercise's plan; null before the first load, and for one not in use
  /// until [planLifts] has been asked for it.
  ExercisePlan? planFor(String exercise) {
    for (final plan in plans) {
      if (plan.decision.exercise == exercise) return plan;
    }
    return _otherPlans[exercise];
  }

  /// How [exercise] is loaded (barbell, dumbbell, bodyweight, …).
  EquipmentKind equipmentOf(String exercise) =>
      planFor(exercise)?.equipment ?? EquipmentKind.EQUIPMENT_KIND_UNSPECIFIED;

  /// One step of [exercise]'s weight (lb); 0 for bodyweight.
  double weightStepOf(String exercise) => planFor(exercise)?.step ?? 0;

  /// Whether [exercise] is a dumbbell lift, done with one or a pair. Its
  /// weight is one dumbbell's either way.
  Dumbbells dumbbellsOf(String exercise) {
    final plan = planFor(exercise);
    if (plan == null ||
        plan.equipment != EquipmentKind.EQUIPMENT_KIND_DUMBBELL) {
      return Dumbbells.none;
    }
    return plan.oneDumbbell ? Dumbbells.one : Dumbbells.pair;
  }

  /// A template's lifts planned now: what starting it records.
  TemplatePlan? templatePlanFor(String templateId) {
    for (final plan in _home?.templatePlans ?? const <TemplatePlan>[]) {
      if (plan.templateId == templateId) return plan;
    }
    return null;
  }

  /// The core's totals for the workout on screen: working-set volume and
  /// sets per exercise, and its time.
  WorkoutSummary? get summary => _summary;

  /// The core's estimate of what is left of the workout under way (the
  /// planner's model, from the sets not done); null once it has ended.
  WorkoutLeft? get left => _left;

  /// Notes from earlier workouts about [exercise]'s sets, newest first.
  List<PastNote> pastNotesFor(String exercise) =>
      _pastNotes.where((n) => n.exercise == exercise).toList();

  /// The set just done that asks how it went, or empty: the banner and the
  /// watch ask it. A ramp set's is about that set and waits for its answer;
  /// a lift's last set asks about the lift, and may go unanswered.
  String get questionSetId =>
      _rungQuestion.isNotEmpty ? _rungQuestion : _liftQuestionSetId;

  /// Whether the question open is about a whole lift, which holds nothing
  /// up.
  bool get asksLift => _rungQuestion.isEmpty && questionSetId.isNotEmpty;

  /// The last set of the lift that asks how it went, while it does.
  String get _liftQuestionSetId {
    if (_liftQuestion.isEmpty) return '';
    final until = _liftQuestionUntilMs;
    if (until != null && Clock.nowMs() >= until) return '';
    // How many there were comes before how it went.
    if (_askingHowMany) return '';
    return _lastDoneOf(_liftQuestion)?.proposedSetId ?? '';
  }

  /// When a finished lift's question gives way to the next lift: once the
  /// rest is over. Null while there is nothing next, when it stays.
  int? get _liftQuestionUntilMs {
    if (_liftQuestion.isEmpty || _nextUp == null) return null;
    final ended = _lastDoneOf(_liftQuestion)?.endedAtMs.toInt() ?? 0;
    return max(
      ended + liftQuestionWindow.inMilliseconds,
      _snapshot?.restUntilMs.toInt() ?? 0,
    );
  }

  CompletedSet? _lastDoneOf(String exercise) {
    CompletedSet? last;
    for (final c in _completed) {
      if (c.endedAtMs == Int64.ZERO) continue;
      if (proposedSetById(c.proposedSetId)?.exercise != exercise) continue;
      if (last == null || c.endedAtMs >= last.endedAtMs) last = c;
    }
    return last;
  }

  /// What [exercise], its sets all done, is given next time; null before.
  NextTime? nextTimeFor(String exercise) =>
      _nextTimes.where((n) => n.exercise == exercise).firstOrNull;

  /// What the last answer made next time, while the banner says it.
  NextTime? get told {
    final until = _toldUntil;
    if (_told.isEmpty || until == null) return null;
    if (!Clock.now().isBefore(until)) return null;
    if (_workout?.liftingSetId.isNotEmpty ?? true) return null;
    return nextTimeFor(_told);
  }

  /// When [told] is over.
  DateTime? get toldUntil => told == null ? null : _toldUntil;

  void _tell(String exercise) {
    _told = exercise;
    _toldUntil = Clock.now().add(toldWindow);
    _toldTimer?.cancel();
    _toldTimer = Timer(toldWindow, endTelling);
  }

  void _endTelling() {
    _toldTimer?.cancel();
    _toldTimer = null;
    _told = '';
    _toldUntil = null;
  }

  /// The banner has said it (or was tapped): on to what is next.
  void endTelling() {
    _endTelling();
    notifyListeners();
  }

  /// The set the banner shows done: the open question's, or the set just
  /// done until [askingUntil] (its reps tapped down there, a miss closing
  /// any question), unless a set is started first.
  String get askingSetId {
    final open = questionSetId;
    if (open.isNotEmpty) return open;
    final w = _workout;
    final until = _askedUntil;
    if (_asked.isEmpty || w == null || until == null) return '';
    if (w.liftingSetId.isNotEmpty) return '';
    if (doneHold == null && !Clock.now().isBefore(until)) return '';
    return _asked;
  }

  /// When the banner's circle stops waiting for another tap; null while
  /// none is counting down.
  DateTime? get askingUntil => askingSetId == _asked ? _askedUntil : null;

  /// How long the banner asks how many a paced set of as many as they can
  /// came to, from the last tap.
  static const howManyWindow = Duration(seconds: 6);

  /// Whether [set]'s reps were counted by its pace, past the last one done:
  /// it asks how many there were.
  static bool asksHowMany(ProposedSet set) => set.repMs > 0 && isAmrap(set);

  /// How long the banner keeps [set] once it is done.
  Duration heldFor(ProposedSet set) =>
      doneHold?.window ?? (asksHowMany(set) ? howManyWindow : oneLessWindow);

  /// The set just done let go: on to the next one ([doneHold]).
  void releaseDone() {
    _endAsking();
    notifyListeners();
  }

  /// The banner is asking how many the set just done came to.
  bool get _askingHowMany {
    final until = _askedUntil;
    final set = _asked.isEmpty ? null : proposedSetById(_asked);
    return set != null &&
        until != null &&
        asksHowMany(set) &&
        Clock.now().isBefore(until) &&
        (_workout?.liftingSetId.isEmpty ?? false);
  }

  /// [by] reps more or fewer on [setId], the set the banner holds.
  Future<void> countAsked(String setId, int by) async {
    if (setId != askingSetId) return;
    final reps = askingReps + by;
    if (reps < 0 || reps > 999) return;
    for (final c in _completed.reversed) {
      if (c.proposedSetId != setId || c.endedAtMs == Int64.ZERO) continue;
      _keepInBanner(setId);
      await editDoneSet(c.id, reps, c.actualWeight);
      return;
    }
  }

  void _keepInBanner(String setId) {
    _asked = setId;
    final set = proposedSetById(setId);
    final window = set == null ? oneLessWindow : heldFor(set);
    _askedUntil = Clock.now().add(window);
    _askedTimer?.cancel();
    if (doneHold != null) return;
    _askedTimer = Timer(window, () {
      // A miss closed the lift's question: what the programme does then.
      final set = proposedSetById(_asked);
      if (_askedAfterQuestion && set != null && !set.calibration) {
        _tell(set.exercise);
      }
      _endAsking();
      notifyListeners();
    });
  }

  void _endAsking() {
    _askedTimer?.cancel();
    _askedTimer = null;
    _asked = '';
    _askedUntil = null;
    _askedAfterQuestion = false;
  }

  /// The set in the banner came there from a question, which a rep off
  /// closed (a miss has none).
  bool _askedAfterQuestion = false;

  /// The set a watch holds, its reps to tap down: the open question's, or
  /// one whose question a rep off closed, while the banner holds it. A set
  /// with no question the watch holds for its moment by itself.
  String get watchAskingSetId {
    final open = questionSetId;
    if (open.isNotEmpty) return open;
    return _askedAfterQuestion ? askingSetId : '';
  }

  /// The reps logged on the set the banner asks about.
  int get askingReps {
    final id = askingSetId;
    for (final c in _completed.reversed) {
      if (c.proposedSetId == id && c.endedAtMs != Int64.ZERO) {
        return c.actualReps;
      }
    }
    return 0;
  }

  /// What [exercise] is planned at in this workout: what it was last set to,
  /// a set logged wrong and put right aside.
  double plannedWeightOf(String exercise) {
    final log = logFor(exercise);
    if (log != null && log.hasLiftWeight()) return log.liftWeight;
    final set = log?.changes
        .where(
          (c) => c.cause != WeightChangeCause.WEIGHT_CHANGE_CAUSE_CORRECTION,
        )
        .lastOrNull;
    return set?.after ?? log?.decision.weight ?? 0;
  }

  /// The plan [exercise] has now: one taken out and put back in, as a change
  /// of its sets may do, has the plans from before too.
  ExerciseLog? logFor(String exercise) =>
      _logs.where((log) => log.decision.exercise == exercise).lastOrNull;

  /// The account this provider works on; the Add sheet reads the template
  /// library through it so the tutorial's provider stays in its sandbox.
  WorkoutServiceWrapper get service => _service;

  WorkoutStateSnapshot? get stateSnapshot => _snapshot;
  bool get hasActiveWorkout =>
      _workout != null && _workout!.endedAtMs == Int64.ZERO;
  bool get isWorkoutEnded =>
      _workout != null && _workout!.endedAtMs != Int64.ZERO;
  DateTime get now => Clock.now();

  /// The newest heart rate from the watch: told as each arrives, without
  /// rebuilding what listens to the whole workout.
  ValueListenable<WorkoutHeartRatePoint?> get latestBeat => _latestBeat;
  List<WorkoutHeartRatePoint> get wearHeartRateSamples =>
      _wearHeartRateSamplesView;
  List<ExerciseBlock> get exerciseBlocks => _blocksCache;

  /// An undone warmup that's behind you: skipped, or one of its exercise's
  /// working sets is done. The core decides; this reads its answer.
  bool isPassedWarmup(ProposedSet set) => _passedWarmups.contains(set.id);

  /// The set ids the core says are first-time calibration sets
  /// (`GetWorkoutResponse.first_time_set_ids`).
  Set<String> get firstTimeSetIds => _firstTimeSets;

  bool isSetDone(String setId) => _completed.any(
    (c) => c.proposedSetId == setId && c.endedAtMs != Int64.ZERO,
  );

  ProposedSet? get nextPendingSet => _nextUp;

  /// The set up next: the state's display set — the next pending set, or
  /// while a rung is still asking, the set its "right" would append — so
  /// the circle and the banner show it before anything is done.
  ProposedSet? get doneTargetSet => shownSet(_snapshot, _nextUp);

  /// How long the rest is if the set being lifted is done with its target
  /// reps (ms); 0 when the core can't say before it is.
  int get restIfDoneMs => _restIfDoneMs;

  ProposedSet? proposedSetById(String id) {
    for (final set in _proposed) {
      if (set.id == id) return set;
    }
    return null;
  }

  CompletedSet? _doneById(String completedSetId) {
    for (final c in _completed) {
      if (c.id == completedSetId && c.endedAtMs != Int64.ZERO) return c;
    }
    return null;
  }

  /// The user's display unit; the watch snapshot formats weights with it.
  WeightUnit get weightUnit => _settingsProvider.weightUnit;

  /// What their empty barbell weighs, in [weightUnit].
  double get barWeight => _settingsProvider.barWeight;

  /// The user's colour for a plate of [weight] (in their unit).
  Color plateColor(double weight) => _settingsProvider.plateColor(weight);

  int get restSecondsRemaining {
    final snapshot = _snapshot;
    if (snapshot == null) return 0;
    if (snapshot.state != WorkoutState.WORKOUT_STATE_RESTING) return 0;
    return secondsDown(snapshot.restUntilMs.toInt() - _nowMs);
  }

  String _nextSetBody() {
    final next = nextPendingSet;
    final text = copy.restNotification;
    if (next == null) return text.allDone;
    return (next.warmup ? text.nextUpWarmup : text.nextUp)
        .replaceAll('{exercise}', exerciseName(next.exercise))
        .replaceAll('{set}', setTextFor(next, _settingsProvider.weightUnit));
  }

  /// True until this account has finished a workout: the banner explains
  /// each step during the first one only. Someone who has lifted before
  /// (any exercise performed) is never new, whatever this device recorded.
  bool get isFirstWorkout =>
      !_firstWorkoutDone && !plans.any((p) => p.lastPerformedAtMs > Int64.ZERO);
  // Until the device flag is read, assume done: no hint flashes up.
  bool _firstWorkoutDone = true;
  String? _userId;

  Future<void> _loadFirstWorkout(String userId) async {
    final done = await FirstWorkout.isDone(userId);
    if (done == _firstWorkoutDone) return;
    _firstWorkoutDone = done;
    notifyListeners();
  }

  void _readOptions(PhoneOptionsResponse options) {
    _setOptions = options.setOptions;
    _revertChanges = options.revertChanges;
  }

  // ── Loading ──

  /// The workout under way (if any) and the home, for [userId].
  Future<void> loadActiveWorkout(String userId) async {
    _userId = userId;
    if (!_sandbox) unawaited(_loadFirstWorkout(userId));
    _lastLoadError = null;
    notifyListeners();
    try {
      _readOptions(await _service.phoneOptions());
      final was = _workout?.id;
      final active = await _service.getActiveWorkout();
      if (active != null) {
        _applyWorkoutResponse(await _service.getWorkout(active.id));
        await _oweHealth(active.id);

        final stored = await _service.getWorkoutHeartRate(active.id);
        if (_workout?.id == active.id) _mergeHeartRate(stored);
        _scheduleMoment();
      } else {
        _clearWorkout();
        // No workout: no status left over from one the app didn't see end.
        if (!_sandbox) unawaited(LiveStatus.cancel());
        // Ended or thrown away elsewhere (their assistant, another
        // device): its rest's notifications go. Health was owed it from
        // its start, and writes it once it's ended (or drops it, gone).
        if (was != null) {
          await _quiet();
        }
      }
      _setHome(await _service.getHome());
      // A workout ended before the app was last closed may still owe Health.
      _flushHealthSaves();
    } catch (e) {
      if (e is! StaleAccountError) _lastLoadError = sayError(e);
      _handleError(e);
    } finally {
      notifyListeners();
    }
  }

  /// Health owed [workoutId] from its start: written once it has ended,
  /// whoever ends it and even if the app is closed meanwhile; dropped if
  /// it's thrown away. Its end owes it again, with the weight then.
  Future<void> _oweHealth(String workoutId) async {
    final userId = _userId;
    if (userId == null) return;
    await _healthSaves?.owe(userId, workoutId, bodyWeightKg: _bodyWeightKg);
  }

  /// Write the finished workouts this account still owes Health.
  /// [announce] is one just ended: its failure is said on screen.
  void _flushHealthSaves({String? announce}) {
    final saves = _healthSaves;
    final userId = _userId;
    if (saves == null || userId == null) return;
    unawaited(
      saves.flush(userId, announce: announce, isOpen: () => _userId == userId),
    );
  }

  void _clearWorkout() {
    _resetWearHeartRateBufferIfWorkoutChanged(null);
    _workout = null;
    timers.keepOnly(null);
    _proposed = [];
    _completed = [];
    _passedWarmups = {};
    _firstTimeSets = {};
    _logs = [];
    _summary = null;
    _left = null;
    _pastNotes = const [];
    _rungQuestion = '';
    _liftQuestion = '';
    _nextTimes = const [];
    _restIfDoneMs = 0;
    _endAsking();
    _endTelling();
    _nextUp = null;
    _blocksCache.clear();
    _planned.clear();
    _otherPlans.clear();
    _applyStateSnapshot(null);
    _stopMoments();
  }

  /// Refresh templates, plans and volume without touching the session.
  Future<void> refreshHome() async {
    try {
      _setHome(await _service.getHome());
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn('Workout', 'refreshHome failed', error: e);
    }
  }

  /// The account's own exercises, back in the catalogs a tutorial's account
  /// had filled with its own.
  Future<void> reloadExercises() async {
    try {
      await _service.loadExercises();
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn('Workout', 'exercises not reloaded', error: e);
    }
  }

  // ── Templates and plans ──

  /// The program: who set it and why, and the ones before it.
  Future<GetProgramResponse> getProgram() => _service.getProgram();

  /// The program's document as it is now, to change by hand.
  Future<Map<String, dynamic>> programDocument() async =>
      jsonDecode((await _service.getProgram()).programJson)
          as Map<String, dynamic>;

  /// Set [document] as the program (by hand, as an assistant would), then
  /// plan Home again. The errors that stopped it, if any; none when set.
  Future<List<ProgramProblem>> setProgramDocument(
    Map<String, dynamic> document,
  ) async {
    final res = await _service.setProgram(jsonEncode(document));
    final errors = res.problems.where((p) => p.error).toList();
    if (errors.isEmpty) await refreshHome();
    return errors;
  }

  /// [edits] to exercises and muscle groups, made at once
  /// ([WorkoutServiceWrapper.editProgram]), then Home again. The errors that
  /// stopped them, if any; none when made.
  Future<List<EditProblem>> editProgram(
    List<Map<String, Object?>> edits,
  ) async {
    final made = await _service.editProgram(edits);
    if (made.saved) await refreshHome();
    return [
      for (final p in made.problems)
        if (p.error) p,
    ];
  }

  /// What setting [document] would meet: its errors and warnings.
  Future<List<ProgramProblem>> checkProgramDocument(
    Map<String, dynamic> document,
  ) async => (await _service.validateProgram(jsonEncode(document))).problems;

  /// One earlier program, its document included.
  Future<GetProgramVersionResponse> getProgramVersion(String id) =>
      _service.getProgramVersion(id);

  /// What another app's export holds (see the service's).
  Future<PreviewImportResponse> previewImport(
    String csv,
    WeightUnit unit, {
    bool unitChosen = false,
  }) => _service.previewImport(csv, unit, unitChosen: unitChosen);

  /// Bring in another app's export, then plan Home again.
  Future<ImportFileResponse> importFile(
    String csv,
    WeightUnit unit,
    Map<String, String> exercises,
    List<ExerciseDraft> newExercises, {
    bool unitChosen = false,
  }) async {
    final done = await _service.importFile(
      csv,
      unit,
      exercises,
      newExercises,
      unitChosen: unitChosen,
    );
    await refreshHome();
    return done;
  }

  /// Back to the built-in rules, or to the earlier program [to]'s, the
  /// workouts as they are now kept.
  Future<void> resetProgram({String to = ''}) async {
    await _service.resetProgram(to: to);
    await refreshHome();
  }

  /// An imported lift sorted out (see [WorkoutService.sortExercise]),
  /// then Home planned again.
  Future<int> sortExercise(String exercise, String into) async {
    final moved = await _service.sortExercise(exercise, into);
    await refreshHome();
    return moved;
  }

  /// Create or update [template], one of the program's workouts.
  /// The template as saved (a new one has its id).
  Future<WorkoutTemplate> saveTemplate(WorkoutTemplate template) async {
    final saved = await _service.saveTemplate(template);
    await refreshHome();
    return saved;
  }

  /// [exercises] planned as one workout, exactly as Home plans
  /// a template of them: the template editor's rows, saved or not, as
  /// workout [templateId] does them.
  Future<TemplatePlan> planTemplate(
    List<String> exercises, {
    String templateId = '',
  }) => _service.getTemplatePlan(exercises, templateId: templateId);

  /// Where the programme's phases are: Home's, as last planned.
  PhaseStatus? get phase => _home?.hasPhase() == true ? _home!.phase : null;

  /// Run the phases from [phaseId] now, or a deload now ([deload]), then
  /// plan Home again.
  Future<void> startPhase({String phaseId = '', bool deload = false}) async {
    await _service.startPhase(phaseId: phaseId, deload: deload);
    await refreshHome();
  }

  Future<void> deleteTemplate(String templateId) async {
    await _service.deleteTemplate(templateId);
    await refreshHome();
  }

  /// Put the templates in [templateIds]' order; with [rotationCount], the
  /// first that many are the rotation and the rest reserves (the Manage
  /// sheet's drag across its two sections).
  Future<void> reorderTemplates(
    List<String> templateIds, {
    int? rotationCount,
  }) async {
    await _service.reorderTemplates(templateIds, rotationCount: rotationCount);
    await refreshHome();
  }

  /// Adds library entries to the user's templates, following the library
  /// (templates/library.yaml, built into the core).
  Future<void> addLibraryTemplates(
    List<String> libraryIds, {
    bool inRotation = false,
  }) async {
    await _service.addLibraryTemplates(libraryIds, inRotation: inRotation);
    await refreshHome();
  }

  /// Makes the ready-made plan [planId] the rotation (the core adds what
  /// the user lacks and moves the rest to the reserves).
  Future<void> applyLibraryPlan(String planId) async {
    await _service.applyLibraryPlan(planId);
    await refreshHome();
  }

  /// The user's own weight and reps (and optionally sets) for [exercise]:
  /// the plan carries on from it.
  Future<void> setOverride({
    required String exercise,
    required double weightLb,
    required int reps,
    int? sets,
  }) async {
    await _service.setOverride(
      exercise: exercise,
      weight: weightLb,
      reps: reps,
      sets: sets,
    );
    await refreshHome();
  }

  /// Drop the user's own weight for [exercise]; the plan goes back to
  /// what the history says.
  Future<void> removeOverride(String exercise) async {
    await _service.setOverride(exercise: exercise, weight: 0, reps: 0);
    await refreshHome();
  }

  // ── The workout ──

  Future<String?> startWorkout(
    String name, {
    String templateId = '',
    List<String> exercises = const [],
  }) async {
    try {
      // The last workout's notifications go while this one starts, and are
      // gone before it shows: its status notification shows with it.
      final cleared = _quiet();
      final quote = randomMotivation();
      final started = await _service.startWorkout(
        name,
        templateId: templateId,
        exercises: exercises,
        // The workout's quote: picked now, kept with it.
        motivation: quote.text,
        motivationBy: quote.by,
      );
      _applyWorkoutResponse(await _service.getWorkout(started.id));
      await cleared;
      _scheduleMoment();
      notifyListeners();
      // Once it shows: nothing on screen waits for Health's note of it.
      await _oweHealth(started.id);
      if (!_sandbox) onWorkoutStarted?.call();
      return started.id;
    } catch (e) {
      _handleError(e);
      return null;
    }
  }

  /// Begin a set: the workout is LIFTING it until its Done, the timer
  /// counting up from [startedAtMs], the tap (now when not given).
  Future<void> startSet(String proposedSetId, {int? startedAtMs}) async {
    final at = startedAtMs ?? Clock.nowMs();
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..startSet = (StartSetRequest()
          ..workoutId = _workoutId
          ..proposedSetId = proposedSetId
          ..startedAtMs = Int64(at)),
    );
  }

  /// Log a set as done at [completedAtMs], the tap (now when not given).
  Future<void> completeSet(
    String proposedSetId,
    int actualReps,
    double actualWeight, {
    int? completedAtMs,
  }) async {
    final at = completedAtMs ?? Clock.nowMs();
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..completeSet = (CompleteSetRequest()
          ..workoutId = _workoutId
          ..proposedSetId = proposedSetId
          ..actualReps = actualReps
          ..actualWeight = actualWeight
          ..completedAtMs = Int64(at)),
    );
    _keepInBanner(proposedSetId);
    notifyListeners();
  }

  /// A note on the workout under way: a new one ([noteId] empty) about
  /// [setId] ('' the whole workout), or one changed; empty [text] removes
  /// it. [draft]: kept, not submitted (one submitted stays submitted).
  Future<void> writeNote(
    String text, {
    String noteId = '',
    String setId = '',
    bool draft = false,
  }) async {
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..writeNote = (WriteWorkoutNoteRequest()
          ..workoutId = _workoutId
          ..noteId = noteId
          ..setId = setId
          ..text = text
          ..draft = draft),
    );
  }

  Future<void> deleteCompletedSet(String completedSetId) async {
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..deleteCompletedSet = (DeleteCompletedSetRequest()
          ..workoutId = _workoutId
          ..completedSetId = completedSetId),
    );
  }

  /// A tap on a done set's circle, StrongLifts style: each tap takes one
  /// rep off (one per rep missed), and the tap after zero undoes the set.
  Future<void> tapDoneSet(String completedSetId) async {
    final done = _doneById(completedSetId);
    if (done == null) return;
    if (done.actualReps > 0) {
      await _mutate(
        WorkoutMutation()
          ..editCompletedSet = (EditCompletedSetRequest()
            ..workoutId = _workoutId
            ..completedSetId = completedSetId
            ..actualReps = done.actualReps - 1
            ..actualWeight = done.actualWeight),
      );
      return;
    }
    await deleteCompletedSet(completedSetId);
  }

  /// As many as you can: each tap on a done set adds a rep (up to 99).
  Future<void> addRepToDoneSet(String completedSetId) async {
    final done = _doneById(completedSetId);
    if (done == null || done.actualReps >= 99) return;
    await _mutate(
      WorkoutMutation()
        ..editCompletedSet = (EditCompletedSetRequest()
          ..workoutId = _workoutId
          ..completedSetId = completedSetId
          ..actualReps = done.actualReps + 1
          ..actualWeight = done.actualWeight),
    );
  }

  /// The answer to the question the banner and the watch ask after a set.
  /// A lift's last set asks about the lift ([answerLift]); a ramp set's is
  /// Easy (plenty left: a ramp jumps further), Perfect (the right weight: a
  /// ramp is done at it), Hard (nearly all out: a ramp is done, a little
  /// lighter) or one less (the set's circle: a rep off per tap, a miss, and
  /// the core goes on from that). Anything but the set asked about is
  /// ignored.
  Future<void> answerQuick(String setId, QuickAnswer answer) async {
    if (_workout == null || setId.isEmpty || setId != askingSetId) return;
    // One less: a rep off the set, as a tap on its circle; the circle stays
    // for the next tap.
    if (answer == QuickAnswer.QUICK_ANSWER_ONE_LESS) {
      final fromQuestion =
          setId == questionSetId || (_askedAfterQuestion && setId == _asked);
      CompletedSet? done;
      for (final c in _completed) {
        if (c.proposedSetId == setId && c.endedAtMs != Int64.ZERO) done = c;
      }
      final set = proposedSetById(setId);
      if (done == null || set == null) return;
      // As many as you can counts up; anything else down, to zero. The
      // time moves on before the edit lands, so the circle never drops out
      // between the miss closing a question and the edit.
      if (isAmrap(set)) {
        _keepInBanner(setId);
        _askedAfterQuestion = fromQuestion;
        await addRepToDoneSet(done.id);
      } else if (done.actualReps > 0) {
        _keepInBanner(setId);
        _askedAfterQuestion = fromQuestion;
        await tapDoneSet(done.id);
      }
      return;
    }
    if (setId != questionSetId) return;
    _endAsking();
    if (asksLift) {
      await answerLift(_liftQuestion, switch (answer) {
        QuickAnswer.QUICK_ANSWER_EASY => LiftAnswer.LIFT_ANSWER_EASY,
        QuickAnswer.QUICK_ANSWER_PERFECT => LiftAnswer.LIFT_ANSWER_PERFECT,
        _ => LiftAnswer.LIFT_ANSWER_HARD,
      });
      return;
    }
    final repsLeft = switch (answer) {
      QuickAnswer.QUICK_ANSWER_EASY => RepsLeft.REPS_LEFT_FIVE_PLUS,
      QuickAnswer.QUICK_ANSWER_PERFECT => RepsLeft.REPS_LEFT_JUST_RIGHT,
      _ => RepsLeft.REPS_LEFT_ZERO_TO_ONE,
    };
    await _mutate(
      WorkoutMutation()
        ..answerRung = (AnswerRungRequest()
          ..workoutId = _workoutId
          ..proposedSetId = setId
          ..repsLeft = repsLeft),
    );
  }

  /// How a lift went, said or said again until the workout ends: the
  /// programme decides what it does, and the banner says what it did.
  Future<void> answerLift(String exercise, LiftAnswer answer) async {
    if (_workout == null) return;
    _tell(exercise);
    await _mutate(
      WorkoutMutation()
        ..answerLift = (AnswerLiftRequest()
          ..workoutId = _workoutId
          ..exercise = exercise
          ..answer = answer),
    );
  }

  /// Skip one warmup (the warmup row's "Skip"): the next one is up.
  Future<void> skipWarmup(ProposedSet set) async {
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..skipWarmups = (SkipWarmupsRequest()
          ..workoutId = _workoutId
          ..exercise = set.exercise
          ..proposedSetId = set.id),
    );
  }

  /// Asked before the person changes the workout's shape (which lifts it
  /// has, their order, their supersets): false leaves it as it was. Set
  /// while the workout follows a partner's ([FollowProvider]).
  Future<bool> Function()? beforeShapeEdit;

  /// Whether the person may change the workout's shape now: asked of
  /// [beforeShapeEdit], so a page can ask before it opens a picker.
  Future<bool> mayEditShape() async =>
      await (beforeShapeEdit?.call() ?? Future.value(true));

  /// Whether an edit may go ahead: [mirrored] (a partner's, followed) or
  /// with nothing to ask goes now, without waiting, so it shows at once.
  bool _shapeFree(bool mirrored) => mirrored || beforeShapeEdit == null;

  // ── Changes as they are asked for, today or from now on ──

  /// Whether [edits] can be made as they stand.
  Future<EditLiveResponse?> checkLive(List<LiveEdit> edits) async {
    if (_workout == null) return null;
    try {
      return await _service.editLive(_workoutId, edits, check: true);
    } on CoreException {
      return null;
    }
  }

  /// Whether [edit] changes the workout's shape, which following a partner
  /// is asked about first.
  static bool _changesShape(LiveEdit edit) => switch (edit.whichKind()) {
    LiveEdit_Kind.adjust => edit.adjust.hasSets(),
    LiveEdit_Kind.set || LiveEdit_Kind.warmupsOff => false,
    _ => true,
  };

  /// Make [edits], to this workout only. Whether they were made.
  Future<bool> saveLive(List<LiveEdit> edits) async {
    if (_workout == null || edits.isEmpty) return false;
    if (edits.any(_changesShape) && !await mayEditShape()) return false;
    if (_workout == null) return false;
    try {
      final made = await _service.editLive(_workoutId, edits);
      if (made.hasWorkoutState()) _applyWorkoutResponse(made.workoutState);
      notifyListeners();
      if (workoutChange != null) unawaited(refreshChanges());
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  /// What the programme's workout would change to match this one, to ask
  /// about before it is saved; null when that is nothing.
  Future<MatchProgramResponse?> programMatch() async {
    if (_workout == null || !_setOptions) return null;
    try {
      final match = await _service.matchProgram(_workoutId);
      return match.hasStep() ? match : null;
    } on CoreException catch (e) {
      // Saving the workout never waits on this.
      AppLogger.instance.error('Workout', 'no programme match', error: e);
      return null;
    }
  }

  /// Make the programme's workout match this one: [programMatch], done.
  Future<void> matchProgram() async {
    if (_workout == null) return;
    try {
      await _service.matchProgram(_workoutId, apply: true);
    } catch (e) {
      _handleError(e);
    }
  }

  /// The last change made to the workout, while it can be taken back whole
  /// and every app reads that; the core says which, after everything done.
  LastChange? get lastChange => _revertChanges ? _lastChange : null;
  LastChange? _lastChange;

  /// Take [lastChange] back: the workout as if it was never made. The one
  /// before it is then the last.
  Future<void> undoLastChange() async {
    final last = lastChange;
    if (_workout == null || last == null) return;
    // Gone at the tap: a second one isn't for the same change.
    _lastChange = null;
    notifyListeners();
    final id = _workoutId;
    try {
      final now = await _service.revertChange(id, last);
      if (_workout?.id == id) _applyWorkoutResponse(now.workoutState);
      notifyListeners();
      if (workoutChange != null) unawaited(refreshChanges());
    } catch (e) {
      _handleError(e);
    }
  }

  /// Add exercises to the workout, each planned by the core exactly as a
  /// start would plan it.
  Future<void> addPrescribedExercises(
    List<String> exercises, {
    bool mirrored = false,
  }) async {
    if (_workout == null || exercises.isEmpty) return;
    if (!_shapeFree(mirrored) && (!await mayEditShape() || _workout == null)) {
      return;
    }
    await _mutate(
      WorkoutMutation()
        ..addExercises = (AddExercisesRequest()
          ..workoutId = _workoutId
          ..exercises.addAll(exercises)),
    );
  }

  /// Move an exercise's remaining working sets to a new weight (lb); its
  /// pending warmups are worked out again for it. [sets] is how many working
  /// sets it has in all from here on (0 leaves them): a change to the
  /// workout's shape, asked about as the others are unless [mirrored].
  Future<void> adjustExerciseWeight(
    String exercise,
    double weightLb, {
    int targetReps = 0,
    int sets = 0,
    bool mirrored = false,
  }) async {
    if (_workout == null) return;
    if (sets > 0 &&
        !_shapeFree(mirrored) &&
        (!await mayEditShape() || _workout == null)) {
      return;
    }
    await _mutate(
      WorkoutMutation()
        ..adjustExerciseWeight = (AdjustExerciseWeightRequest()
          ..workoutId = _workoutId
          ..exercise = exercise
          ..workingWeight = weightLb
          ..targetReps = targetReps
          ..sets = sets),
    );
  }

  /// The weight (lb) the set in hand would have with [exercise]'s working
  /// sets at [weightLb], asked of the core without changing anything: the
  /// warmup a working weight leads to. Null when it can't be said (no
  /// workout, or the set in hand isn't this exercise's).
  Future<double?> previewSetInHand(String exercise, double weightLb) async {
    final workout = _workout;
    if (workout == null) return null;
    try {
      final after = await _service.previewAdjustExercise(
        workout.id,
        exercise,
        weightLb,
      );
      final set = shownSet(
        after.hasStateSnapshot() ? after.stateSnapshot : null,
        after.hasNextUpSet() ? after.nextUpSet : null,
      );
      return set == null || set.exercise != exercise
          ? null
          : set.targetWeight.toDouble();
    } catch (e) {
      return null;
    }
  }

  /// Sets changed one by one: each [SetPlan] names a set and gives only
  /// what changes. A rest for a done set is the rest after it.
  Future<void> planSets(List<SetPlan> plans) async {
    if (_workout == null || plans.isEmpty) return;
    await _mutate(
      WorkoutMutation()
        ..planSets = (PlanSetsRequest()
          ..workoutId = _workoutId
          ..sets.addAll(plans)),
    );
  }

  /// The rest after every set still to do of [exercise].
  Future<void> setRest(int seconds, {required String exercise}) => planSets([
    for (final s in _proposed)
      if (!s.cancelled && !isSetDone(s.id) && s.exercise == exercise)
        SetPlan()
          ..proposedSetId = s.id
          ..restSeconds = seconds,
  ]);

  /// The last set done, the one the rest running now is after.
  CompletedSet? get lastDoneSet {
    CompletedSet? last;
    for (final c in _completed) {
      if (c.endedAtMs == Int64.ZERO) continue;
      if (last == null || c.endedAtMs > last.endedAtMs) last = c;
    }
    return last;
  }

  /// How long the rest running now is in all, in seconds: from the last
  /// set's end to when it is over. 0 with no set done.
  int get restNowSeconds {
    final last = lastDoneSet;
    if (last == null || last.restUntilMs == Int64.ZERO) return 0;
    return ((last.restUntilMs - last.endedAtMs).toInt() / 1000).round();
  }

  /// The rest running now made [seconds] long in all, counted from when
  /// the last set was done: shorter ends it sooner, 0 ends it now.
  Future<void> setRestNow(int seconds) async {
    final last = lastDoneSet;
    if (last == null) return;
    await planSets([
      SetPlan()
        ..proposedSetId = last.proposedSetId
        ..restSeconds = seconds.clamp(0, 3600),
    ]);
  }

  /// [exercises] made a superset (two) or a circuit (more), in this order:
  /// their sets still to do alternate. [restSeconds] ends each round (0:
  /// the last lift's own rest).
  Future<void> groupExercises(
    List<String> exercises, {
    int restSeconds = 0,
    bool mirrored = false,
  }) async {
    if (_workout == null || exercises.length < 2) return;
    if (!_shapeFree(mirrored) && (!await mayEditShape() || _workout == null)) {
      return;
    }
    await _mutate(
      WorkoutMutation()
        ..groupExercises = (GroupExercisesRequest()
          ..workoutId = _workoutId
          ..exercises.addAll(exercises)
          ..restSeconds = restSeconds),
    );
  }

  /// [exercises] out of their superset or circuit: one lift after another.
  Future<void> ungroupExercises(
    List<String> exercises, {
    bool mirrored = false,
  }) async {
    if (_workout == null || exercises.isEmpty) return;
    if (!_shapeFree(mirrored) && (!await mayEditShape() || _workout == null)) {
      return;
    }
    await _mutate(
      WorkoutMutation()
        ..ungroupExercises = (UngroupExercisesRequest()
          ..workoutId = _workoutId
          ..exercises.addAll(exercises)),
    );
  }

  /// A done set's record corrected to [reps] at [weightLb].
  Future<void> editDoneSet(
    String completedSetId,
    int reps,
    double weightLb,
  ) async {
    if (_workout == null) return;
    await _mutate(
      WorkoutMutation()
        ..editCompletedSet = (EditCompletedSetRequest()
          ..workoutId = _workoutId
          ..completedSetId = completedSetId
          ..actualReps = reps
          ..actualWeight = weightLb),
    );
  }

  /// Cancel an exercise's remaining sets. Sets already done stay.
  Future<void> removeExercise(String exercise, {bool mirrored = false}) async {
    if (_workout == null) return;
    if (!_shapeFree(mirrored) && (!await mayEditShape() || _workout == null)) {
      return;
    }
    await _mutate(
      WorkoutMutation()
        ..removeExercise = (RemoveExerciseRequest()
          ..workoutId = _workoutId
          ..exercise = exercise),
    );
  }

  /// The multiplayer session this workout is in, once the server says so.
  Future<void> recordSession(String sessionId) async {
    final workout = _workout;
    if (workout == null || !hasActiveWorkout) return;
    // Called on every sync notice: once per session, even while the first
    // is still being recorded.
    if (workout.sessionId == sessionId || _sessionRecording == sessionId) {
      return;
    }
    _sessionRecording = sessionId;
    try {
      await _mutate(
        WorkoutMutation()
          ..setSession = (SetWorkoutSessionRequest()
            ..workoutId = _workoutId
            ..sessionId = sessionId),
      );
    } finally {
      _sessionRecording = null;
    }
  }

  String? _sessionRecording;

  Future<void> reorderExercises(
    List<String> exercises, {
    bool mirrored = false,
  }) async {
    if (_workout == null) return;
    if (!_shapeFree(mirrored) && (!await mayEditShape() || _workout == null)) {
      return;
    }
    // Show the new order now. The core answers a beat later, and until then
    // the list would draw the old order again, so names would flash back.
    final moved = [
      for (final exercise in exercises)
        ..._blocksCache.where((b) => b.exercise == exercise),
      ..._blocksCache.where((b) => !exercises.contains(b.exercise)),
    ];
    _blocksCache
      ..clear()
      ..addAll(moved);
    notifyListeners();
    await _mutate(
      WorkoutMutation()
        ..reorderExercises = (ReorderExercisesRequest()
          ..workoutId = _workoutId
          ..exercises.addAll(exercises)),
    );
  }

  /// End the workout. The health write happens in the background, owed
  /// until it is done ([HealthSaves]).
  ///
  /// [fireEndedCallback] controls whether [onWorkoutEnded] is called after
  /// completion. Pass false when nothing should open (tests, scenarios).
  Future<void> endWorkout({
    bool fireEndedCallback = true,
    int? endedAtMs,
    int? rating,
  }) async {
    // Ended once: End tapped again, or here and on the watch, ends nothing
    // and shows no second summary.
    if (!hasActiveWorkout || _ending) return;
    _ending = true;
    try {
      await _endWorkout(fireEndedCallback, endedAtMs, rating);
    } finally {
      _ending = false;
      _leaveWhenEnded = false;
    }
  }

  /// What is due next has moved on with the end, though Home is planned again
  /// only as the summary is left: never told of the workout just done.
  Future<void> _remindAgain() async {
    try {
      await DueReminder.sync(await _service.getHome());
    } catch (e) {
      AppLogger.instance.warn('Workout', 'reminder not moved on', error: e);
    }
  }

  bool _ending = false;

  /// The summary was left before the end had settled: home comes now.
  void leaveWhenEnded() => _leaveWhenEnded = _ending;
  bool _leaveWhenEnded = false;

  Future<void> _endWorkout(
    bool fireEndedCallback,
    int? endedAtMs,
    int? rating,
  ) async {
    final at = endedAtMs ?? Clock.nowMs();
    try {
      // Every sample heard is written before the end, which records them.
      await _saveHeartRate();
      await _quiet();
      final userId = _userId;
      // Owed before the end is recorded, so there is no moment the app can
      // close with the workout ended and nothing owed. Until the end is in
      // the account, a retry leaves it owed and writes nothing.
      if (userId != null) {
        await _healthSaves?.owe(
          userId,
          _workoutId,
          bodyWeightKg: _bodyWeightKg,
        );
      }
      final response = await _service.endWorkout(
        _workoutId,
        endedAtMs: at,
        rating: rating,
      );
      final ended = response.workout;
      final endedWorkout = await _service.getWorkout(ended.id);
      _stopMoments();
      if (!_sandbox && userId != null) {
        _firstWorkoutDone = true;
        unawaited(FirstWorkout.markDone(userId));
      }
      // The summary first, sliding in over the workout as it was: the
      // provider still holds it under way, so the pages under it (rebuilt
      // once as it's pushed) find nothing changed. Once it is in place
      // they're told; home's plans come when the summary is left.
      if (fireEndedCallback) await onWorkoutEnded?.call(ended.id);
      // Signed out, or gone some other way, while the summary slid in.
      if (_workout?.id != ended.id) return;
      _applyWorkoutResponse(endedWorkout);
      notifyListeners();
      if (!_sandbox) unawaited(_remindAgain());

      _flushHealthSaves(announce: ended.id);
      if (_leaveWhenEnded) await dismissEndedWorkout();
    } catch (e) {
      _handleError(e);
    }
  }

  /// Throw the workout under way away: gone from the account, nothing
  /// written to Health, home on screen. Returns whether it was.
  Future<bool> discardWorkout() async {
    final workout = _workout;
    if (workout == null) return false;
    try {
      await _service.discardWorkout(workout.id);
      await _quiet();
      _stopMoments();
      _unsavedHeartRate.clear();
      _clearWorkout();
      _resetWearHeartRateBuffer();
      _setHome(await _service.getHome());
      notifyListeners();
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  /// Leave a finished workout behind (its summary was closed): home is
  /// what's on screen now, with the plans the end moved on to, fetched
  /// here, while the summary still covers it.
  Future<void> dismissEndedWorkout() async {
    if (hasActiveWorkout) return;
    final id = _workout?.id;
    await _quiet();
    // The plans moved on with the end: home shows them as it comes back.
    try {
      _setHome(await _service.getHome());
    } catch (e) {
      _handleError(e);
    }
    // Another begun meanwhile stays.
    if (_workout?.id != id) return;
    _clearWorkout();
    _resetWearHeartRateBuffer();
    notifyListeners();
  }

  /// Forget everything: the account was closed (signed out).
  Future<void> clear() async {
    // The account is forgotten before anything is waited on: the next
    // account opens straight after this is called, and Home must not show
    // it this one's state meanwhile (it would take this one's walkthrough
    // and setup for its own).
    _ends?.clear();
    _clearWorkout();
    _resetWearHeartRateBuffer();
    _setHome(null);
    _userId = null;
    notifyListeners();
    if (!_sandbox) await NotificationService.cancelAll();
  }

  // ── Heart rate from the watch ──

  void _resetWearHeartRateBuffer() {
    _wearHeartRateSamples.clear();
    _beatOld?.cancel();
    _latestBeat.value = null;
    _wearHeartRateBatchIds.clear();
    _wearHeartRateSampleTimestamps.clear();
    _unsavedHeartRate.clear();
    _heartRateSaving = null;
  }

  void _resetWearHeartRateBufferIfWorkoutChanged(String? nextWorkoutId) {
    if (_workout?.id != nextWorkoutId) _resetWearHeartRateBuffer();
  }

  /// Samples already in the account, for the chart after a restart.
  void _mergeHeartRate(List<WorkoutHeartRatePoint> stored) {
    // An older watch's 0 bpm may be in the account: never shown.
    for (final point in plausibleHeartRate(stored)) {
      if (!_wearHeartRateSampleTimestamps.add(point.sampledAtMs.toInt())) {
        continue;
      }
      _wearHeartRateSamples.add(point);
    }
    _wearHeartRateSamples.sort(
      (a, b) => a.sampledAtMs.compareTo(b.sampledAtMs),
    );
    _trimHeartRate();
  }

  void _trimHeartRate() {
    if (_wearHeartRateSamples.length <= _maxWearHeartRateSamplesInMemory) {
      return;
    }
    final removeCount =
        _wearHeartRateSamples.length - _maxWearHeartRateSamplesInMemory;
    for (final s in _wearHeartRateSamples.take(removeCount)) {
      _wearHeartRateSampleTimestamps.remove(s.sampledAtMs.toInt());
    }
    _wearHeartRateSamples.removeRange(0, removeCount);
  }

  void ingestWearHeartRateBatch(WearSensorBatch batch) {
    if (_workout == null) return;
    if (batch.workoutId != _workout!.id) return;
    if (batch.batchId.isEmpty) return;
    if (!_wearHeartRateBatchIds.add(batch.batchId)) return;

    final wasEmpty = _wearHeartRateSamples.isEmpty;
    var insertedAny = false;
    // Nothing a heart can't give is kept: an older watch sends the sensor's
    // 0 before its first reading.
    for (final sample in plausibleHeartRate(batch.heartRate)) {
      if (!_wearHeartRateSampleTimestamps.add(sample.sampledAtMs.toInt())) {
        continue;
      }
      _insertHeartRateSample(sample);
      _unsavedHeartRate.add(sample);
      insertedAny = true;
    }
    if (!insertedAny) return;
    _trimHeartRate();
    // The bar's figure listens to the newest; the live chart reads the
    // samples on its own repaint. Only the first one changes what is built
    // (the chart appears).
    _showBeat(_wearHeartRateSamples.last);
    if (wasEmpty) notifyListeners();
    unawaited(_saveHeartRate());
  }

  /// How long a reading stands for the heart now: a watch off the wrist, or
  /// out of reach, sends no more, and its last is not the heart's.
  /// A dimmed watch sends them in bursts, well apart.
  static const _beatLasts = Duration(minutes: 2);
  Timer? _beatOld;

  void _showBeat(WorkoutHeartRatePoint beat) {
    final age = Duration(
      milliseconds: Clock.nowMs() - beat.sampledAtMs.toInt(),
    );
    _beatOld?.cancel();
    _latestBeat.value = age < _beatLasts ? beat : null;
    if (_latestBeat.value == null) return;
    _beatOld = Timer(_beatLasts - age, () => _latestBeat.value = null);
  }

  /// Insert [sample] in time order: appended when it is the newest, as a
  /// live sample is.
  void _insertHeartRateSample(WorkoutHeartRatePoint sample) {
    final samples = _wearHeartRateSamples;
    if (samples.isEmpty || samples.last.sampledAtMs <= sample.sampledAtMs) {
      samples.add(sample);
      return;
    }
    var lo = 0;
    var hi = samples.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (samples[mid].sampledAtMs <= sample.sampledAtMs) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    samples.insert(lo, sample);
  }

  /// Write the heart rate heard into the account's store as it comes. The
  /// watch counts a batch delivered once the app has it and won't send it
  /// again, so it is on disk within a call, not held here for later (the
  /// store gathers it and records it as one event when the workout ends).
  /// One write at a time; what arrives meanwhile goes in the next.
  Future<void> _saveHeartRate() {
    final saving = _heartRateSaving;
    if (saving != null) return saving;
    if (!_heartRateToSave) return Future.value();
    return _heartRateSaving = _drainHeartRate();
  }

  bool get _heartRateToSave {
    final workout = _workout;
    return _unsavedHeartRate.isNotEmpty &&
        workout != null &&
        workout.endedAtMs == Int64.ZERO;
  }

  Future<void> _drainHeartRate() async {
    try {
      while (_heartRateToSave) {
        final batch = List<WorkoutHeartRatePoint>.of(_unsavedHeartRate);
        _unsavedHeartRate.clear();
        if (!await _appendHeartRate(_workout!.id, batch)) break;
      }
    } finally {
      _heartRateSaving = null;
    }
  }

  /// Heart rate that came after its workout ended joins what is kept. Only
  /// where this phone keeps some, or the workout is just over: the whole is
  /// recorded again, and readings alone would replace what the server has
  /// and this phone hasn't been sent yet.
  Future<void> saveLateHeartRate(
    String workoutId,
    List<WorkoutHeartRatePoint> samples,
  ) async {
    final readings = plausibleHeartRate(samples).toList();
    if (readings.isEmpty) return;
    try {
      final workout = (await _service.getWorkout(workoutId)).workout;
      final endedAtMs = workout.endedAtMs.toInt();
      final justOver =
          endedAtMs != 0 &&
          Clock.nowMs() - endedAtMs < const Duration(hours: 1).inMilliseconds;
      if (!justOver &&
          (await _service.getWorkoutHeartRate(workoutId)).isEmpty) {
        return;
      }
      await _service.appendWorkoutHeartRate(workoutId, readings);
      // Recorded, and sent to the server, by the next call.
      await _service.getWorkout(workoutId);
    } catch (e) {
      // Thrown away since, or another account's.
      AppLogger.instance.warn('Workout', 'late heart rate not kept', error: e);
    }
  }

  /// Whether [batch] was written; if not it waits for the next save.
  Future<bool> _appendHeartRate(
    String workoutId,
    List<WorkoutHeartRatePoint> batch,
  ) async {
    try {
      await _service.appendWorkoutHeartRate(workoutId, batch);
      return true;
    } catch (e) {
      _unsavedHeartRate.insertAll(0, batch);
      AppLogger.instance.warn('Workout', 'heart rate not kept', error: e);
      return false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!_sandbox) PermissionsService.instance.removeListener(_onPermissions);
    _stopMoments();
    _askedTimer?.cancel();
    _toldTimer?.cancel();
    if (_sandbox) timers.keepOnly(null);
    timers
      ..onRunning = null
      ..onStopped = null
      ..onRanOut = null;
    _beatOld?.cancel();
    _latestBeat.dispose();
    _onboarded.dispose();
    _started.dispose();
    super.dispose();
  }
}
