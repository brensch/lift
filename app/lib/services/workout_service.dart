import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:protobuf/protobuf.dart' show GeneratedMessage;
import 'package:fixnum/fixnum.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/account.pb.dart';
import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import 'local_core.dart';
import '../logic/clock.dart';

/// Where the account is: the signed-in user's file once it's open, or a
/// sandbox (the tutorial's in-memory account).
abstract class CoreSource {
  Future<LocalCore> get ready;

  /// Bumped on every account change (sign in or out). A call that sees it
  /// move while it was in flight knows its answer is from an account that is
  /// no longer open.
  int get generation;
}

/// Thrown when the account changed while a core call was in flight, so the
/// result belongs to an account that is no longer open.
class StaleAccountError extends SaidError {
  const StaleAccountError();
  @override
  String get words => copy.errors.accountChanged;
}

/// A [CoreSource] that is already open.
class FixedCore implements CoreSource {
  final LocalCore core;

  const FixedCore(this.core);

  @override
  Future<LocalCore> get ready => Future.value(core);

  @override
  int get generation => 0;
}

/// The app's workout calls, answered by the core on this phone (see
/// [LocalCore]): instant, and the same offline as on.
class WorkoutServiceWrapper {
  final CoreSource _source;

  WorkoutServiceWrapper(this._source);

  /// [method] answered by the core.
  Future<T> _call<T extends GeneratedMessage>(
    String method,
    GeneratedMessage request,
    T Function(List<int>) parse,
  ) async {
    final generation = _source.generation;
    final result = await (await _source.ready).call(method, request, parse);
    // The account switched while this was in flight: its answer is from the
    // account that is gone, not the one now open. Don't hand it back.
    if (_source.generation != generation) {
      throw const StaleAccountError();
    }
    return result;
  }

  Future<StartWorkoutResponse> startWorkout(
    String name, {
    String templateId = '',
    List<String> exercises = const [],
    String motivation = '',
    String motivationBy = '',
    int startedAtMs = 0,
  }) => _call(
    'StartWorkout',
    StartWorkoutRequest()
      ..startedAtMs = Int64(startedAtMs)
      ..name = name
      ..motivation = motivation
      ..motivationBy = motivationBy
      ..exercises.addAll(exercises)
      ..templateId = templateId,
    StartWorkoutResponse.fromBuffer,
  );

  Future<GetWorkoutResponse> getWorkout(String workoutId) => _call(
    'GetWorkout',
    GetWorkoutRequest()..workoutId = workoutId,
    GetWorkoutResponse.fromBuffer,
  );

  Future<Workout?> getActiveWorkout() async {
    final response = await _call(
      'GetActiveWorkout',
      GetActiveWorkoutRequest(),
      GetActiveWorkoutResponse.fromBuffer,
    );
    return response.hasWorkout() ? response.workout : null;
  }

  Future<List<WorkoutWithSummary>> listWorkoutSummaries() async => (await _call(
    'ListWorkoutSummaries',
    ListWorkoutSummariesRequest(),
    ListWorkoutSummariesResponse.fromBuffer,
  )).workouts;

  /// Every note on a set of [exercise], newest first.
  Future<List<PastNote>> listExerciseNotes(String exercise) async =>
      (await _call(
        'ListExerciseNotes',
        ListExerciseNotesRequest(exercise: exercise),
        ListExerciseNotesResponse.fromBuffer,
      )).notes;

  Future<GetExerciseProgressResponse> getExerciseProgress() => _call(
    'GetExerciseProgress',
    GetExerciseProgressRequest(),
    GetExerciseProgressResponse.fromBuffer,
  );

  Future<AppendWorkoutHeartRateResponse> appendWorkoutHeartRate(
    String workoutId,
    List<WorkoutHeartRatePoint> samples,
  ) => _call(
    'AppendWorkoutHeartRate',
    AppendWorkoutHeartRateRequest()
      ..workoutId = workoutId
      ..samples.addAll(samples),
    AppendWorkoutHeartRateResponse.fromBuffer,
  );

  /// The finished workouts this phone keeps no heart rate for (not even
  /// "none"), newest first: what to ask the server for.
  Future<List<String>> workoutsWithoutHeartRate() async => (await _call(
    'ListHeartRates',
    ListHeartRatesRequest(),
    ListHeartRatesResponse.fromBuffer,
  )).workoutIds;

  /// Heart rate the server sent, kept on this phone; and [none], the
  /// workouts it holds none for.
  Future<void> keepHeartRates({
    Iterable<RecordedHeartRate> heartRates = const [],
    Iterable<String> none = const [],
  }) => _call(
    'KeepHeartRates',
    KeepHeartRatesRequest(heartRates: heartRates, none: none),
    KeepHeartRatesResponse.fromBuffer,
  );

  /// The server's rosters of [sessionIds], kept on this phone (one it left
  /// out as nobody).
  Future<void> keepSessionRosters(
    Iterable<String> sessionIds,
    Iterable<SessionRoster> rosters,
  ) => _call(
    'KeepSessionRosters',
    KeepSessionRostersRequest(sessionIds: sessionIds, rosters: rosters),
    KeepSessionRostersResponse.fromBuffer,
  );

  /// The rosters this phone keeps of [sessionIds]; one not kept is left
  /// out.
  Future<List<SessionRoster>> keptSessionRosters(
    Iterable<String> sessionIds,
  ) async => (await _call(
    'KeptSessionRosters',
    GetSessionRostersRequest(sessionIds: sessionIds),
    GetSessionRostersResponse.fromBuffer,
  )).rosters;

  Future<List<WorkoutHeartRatePoint>> getWorkoutHeartRate(
    String workoutId,
  ) async => (await _call(
    'GetWorkoutHeartRate',
    GetWorkoutHeartRateRequest()..workoutId = workoutId,
    GetWorkoutHeartRateResponse.fromBuffer,
  )).samples;

  /// What a finished workout earned, as this phone can tell: not what takes
  /// others, or being first, which the server says.
  Future<List<Achievement>> getAchievementsWon(String workoutId) async =>
      (await _call(
        'GetAchievementsWon',
        GetAchievementsWonRequest(
          workoutId: workoutId,
          utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
        ),
        GetAchievementsWonResponse.fromBuffer,
      )).achievements;

  /// The training of the calendar [year], on this phone's clock.
  Future<GetYearResponse> getYear(int year) => _call(
    'GetYear',
    GetYearRequest(
      fromMs: Int64(DateTime(year).millisecondsSinceEpoch),
      toMs: Int64(DateTime(year + 1).millisecondsSinceEpoch),
      utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
    ),
    GetYearResponse.fromBuffer,
  );

  /// A finished workout as a TCX file other training apps import.
  Future<GetWorkoutFileResponse> getWorkoutFile(String workoutId) => _call(
    'GetWorkoutFile',
    GetWorkoutFileRequest()..workoutId = workoutId,
    GetWorkoutFileResponse.fromBuffer,
  );

  /// Changes to a workout, applied in order; one that can't apply is
  /// skipped. Answers with the workout after them.
  Future<AppendWorkoutMutationsResponse> appendWorkoutMutations(
    List<WorkoutMutation> mutations,
  ) => _call(
    'AppendWorkoutMutations',
    AppendWorkoutMutationsRequest()..mutations.addAll(mutations),
    AppendWorkoutMutationsResponse.fromBuffer,
  );

  /// Changes to the workout under way as they were asked for, all or none;
  /// [check] works them out without making them.
  Future<EditLiveResponse> editLive(
    String workoutId,
    List<LiveEdit> edits, {
    bool check = false,
  }) => _call(
    'EditLive',
    EditLiveRequest(workoutId: workoutId, edits: edits, check_4: check),
    EditLiveResponse.fromBuffer,
  );

  /// Take a change to the workout under way back whole, with the programme
  /// it set.
  Future<RevertChangeResponse> revertChange(
    String workoutId,
    LastChange last,
  ) => _call(
    'RevertChange',
    RevertChangeRequest(
      workoutId: workoutId,
      eventIds: last.eventIds,
      programId: last.programId,
    ),
    RevertChangeResponse.fromBuffer,
  );

  /// What the programme would change to match the workout under way, and
  /// with [apply] that change made.
  Future<MatchProgramResponse> matchProgram(
    String workoutId, {
    bool apply = false,
  }) => _call(
    'MatchProgram',
    MatchProgramRequest(workoutId: workoutId, apply: apply),
    MatchProgramResponse.fromBuffer,
  );

  /// What every app reads, as the server last told this phone: the newer
  /// ways of doing a set, and a change taken back. Given, they are what it
  /// says now.
  Future<PhoneOptionsResponse> phoneOptions({
    bool? setOptions,
    bool? revertChanges,
  }) => _call(
    'PhoneOptions',
    PhoneOptionsRequest(setOptions: setOptions, revertChanges: revertChanges),
    PhoneOptionsResponse.fromBuffer,
  );

  /// Ends the workout at [endedAtMs], with how it went (0 to 4; null not
  /// said).
  Future<EndWorkoutResponse> endWorkout(
    String workoutId, {
    required int endedAtMs,
    int? rating,
  }) => _call(
    'EndWorkout',
    EndWorkoutRequest(
      workoutId: workoutId,
      endedAtMs: Int64(endedAtMs),
      rating: rating,
    ),
    EndWorkoutResponse.fromBuffer,
  );

  /// Throw a workout away, under way or finished: gone from the account.
  Future<void> discardWorkout(String workoutId) => _call(
    'DiscardWorkout',
    DiscardWorkoutRequest()..workoutId = workoutId,
    DiscardWorkoutResponse.fromBuffer,
  );

  /// Everything the home screen needs in one call. Home, and the program's exercises with it: the catalog every screen
  /// names lifts from follows the program as Home does.
  Future<GetHomeResponse> getHome() async {
    final home = await _call(
      'GetHome',
      GetHomeRequest(
        // Which day it is here, for a program that schedules by the day.
        utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
      ),
      GetHomeResponse.fromBuffer,
    );
    _small = home.smallMuscles;
    await loadExercises();
    return home;
  }

  /// The program: who set it and why, the document, the earlier ones.
  Future<GetProgramResponse> getProgram() =>
      _call('GetProgram', GetProgramRequest(), GetProgramResponse.fromBuffer);

  /// Changes others sent: waiting first (oldest first), then the answered.
  Future<GetChangesResponse> getChanges() =>
      _call('GetChanges', GetChangesRequest(), GetChangesResponse.fromBuffer);

  /// Accept (all of it recorded, or none) or decline a change.
  /// [ids] answered together: all of them, or (accepting, one that
  /// doesn't apply) none.
  Future<AnswerChangeResponse> answerChanges(List<String> ids, bool accept) =>
      _call(
        'AnswerChange',
        AnswerChangeRequest(changeIds: ids, accept: accept),
        AnswerChangeResponse.fromBuffer,
      );

  /// One earlier program, its document included.
  Future<GetProgramVersionResponse> getProgramVersion(String id) => _call(
    'GetProgramVersion',
    GetProgramVersionRequest(id: id),
    GetProgramVersionResponse.fromBuffer,
  );

  /// Make [json] (a whole document) the program, as set by hand; its
  /// problems come back, and with an error nothing was set. Phases it
  /// gains start now, their weeks counted in this phone's time.
  /// What setting [json] would meet, without setting it.
  Future<ValidateProgramResponse> validateProgram(String json) => _call(
    'ValidateProgram',
    ValidateProgramRequest(programJson: json),
    ValidateProgramResponse.fromBuffer,
  );

  Future<SetProgramResponse> setProgram(String json, {String note = ''}) =>
      _call(
        'SetProgram',
        SetProgramRequest(
          programJson: json,
          note: note,
          utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
        ),
        SetProgramResponse.fromBuffer,
      );

  /// Run the phases from [phaseId] now, or a deload now ([deload]): back
  /// where they were after it. Where they are then.
  Future<PhaseStatus> startPhase({
    String phaseId = '',
    bool deload = false,
  }) async {
    final started = await _call(
      'StartPhase',
      StartPhaseRequest(
        phaseId: phaseId,
        deload: deload,
        utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
      ),
      StartPhaseResponse.fromBuffer,
    );
    return started.phase;
  }

  /// Back to the built-in rules, or to the earlier program [to]'s, the
  /// workouts as they are now kept.
  Future<void> resetProgram({String to = ''}) => _call(
    'ResetProgram',
    ResetProgramRequest(to: to),
    ResetProgramResponse.fromBuffer,
  );

  /// The program's exercises, into the catalog; and the muscles and groups,
  /// for an account that counts by small muscles. Asked for with every
  /// Home, so an answer that is byte for byte the last one is not read
  /// again: with a thousand exercises, reading it is the most of it.
  Future<void> loadExercises() async {
    var listed = await _listExercises(light: _small);
    // Each one's words are asked for as it opens, but only where that is
    // how the screens are.
    if (listed.smallMuscles != _small) {
      _small = listed.smallMuscles;
      listed = await _listExercises(light: _small);
    }
    final muscles = _small ? await _listMuscles() : _noMuscles;
    if (identical(_shown.$1, listed) && identical(_shown.$2, muscles)) return;
    _shown = (listed, muscles);
    MuscleCatalog.set(listed.muscles, small: _small);
    Muscles.set(muscles);
    ExerciseCatalog.setProgram(listed.exercises.map(CatalogExercise.from));
  }

  /// Whether the account counts by small muscles, as of its last Home or
  /// list.
  bool _small = false;
  static final _noMuscles = ListMusclesResponse();
  final _exercisesRead = _Read(ListExercisesResponse.fromBuffer);
  final _musclesRead = _Read(ListMusclesResponse.fromBuffer);

  /// The lists the catalogs hold: the tutorial's account sets them too.
  static (Object?, Object?) _shown = (null, null);

  Future<ListExercisesResponse> _listExercises({required bool light}) => _call(
    'ListExercises',
    ListExercisesRequest(light: light),
    _exercisesRead.call,
  );

  Future<ListMusclesResponse> _listMuscles() =>
      _call('ListMuscles', ListMusclesRequest(), _musclesRead.call);

  /// The exercises [query]'s words find, loaded by [equipment] and working
  /// [region] (any when null), best first, by key: the search an assistant's
  /// is too. Near when nothing has every word. With [shortOf], what gives most
  /// of those sets first.
  Future<SearchExercisesResponse> searchExercises(
    String query, {
    EquipmentKind? equipment,
    String? region,
    List<MuscleWeight> shortOf = const [],
  }) => _call(
    'SearchExercises',
    SearchExercisesRequest(
      query: query,
      equipment: [?equipment],
      region: region,
      shortOf: shortOf,
    ),
    SearchExercisesResponse.fromBuffer,
  );

  /// One exercise whole, its words too, and its family.
  Future<GetExerciseResponse> getExercise(String key) => _call(
    'GetExercise',
    GetExerciseRequest(key: key),
    GetExerciseResponse.fromBuffer,
  );

  Future<GetMuscleGroupResponse> getMuscleGroup(String id) => _call(
    'GetMuscleGroup',
    GetMuscleGroupRequest(id: id),
    GetMuscleGroupResponse.fromBuffer,
  );

  /// [edits] to exercises and muscle groups, made at once: the ones an
  /// assistant sends (core/programs/GUIDE.md, "Editing"). With [check],
  /// only what they would do.
  Future<EditProgramResponse> editProgram(
    List<Map<String, Object?>> edits, {
    bool check = false,
  }) => _call(
    'EditProgram',
    EditProgramRequest(
      editsJson: [for (final e in edits) jsonEncode(e)],
      check_2: check,
    ),
    EditProgramResponse.fromBuffer,
  );

  /// What another app's export holds, and which lift each of its
  /// exercises is: its weights in [unit] if [unitChosen], else in the unit
  /// the file says, or [unit] when it says none.
  Future<PreviewImportResponse> previewImport(
    String csv,
    WeightUnit unit, {
    bool unitChosen = false,
  }) => _call(
    'PreviewImport',
    PreviewImportRequest(
      csv: csv,
      unit: unit,
      unitChosen: unitChosen,
      utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
    ),
    PreviewImportResponse.fromBuffer,
  );

  /// Bring in another app's export, its weights as for [previewImport]:
  /// [exercises] names each of its exercises' lift (empty: left out),
  /// [newExercises] are added first.
  Future<ImportFileResponse> importFile(
    String csv,
    WeightUnit unit,
    Map<String, String> exercises,
    List<ExerciseDraft> newExercises, {
    bool unitChosen = false,
  }) async {
    final done = await _call(
      'ImportFile',
      ImportFileRequest(
        csv: csv,
        unit: unit,
        unitChosen: unitChosen,
        utcOffsetSeconds: Clock.now().timeZoneOffset.inSeconds,
        exercises: exercises.entries,
        newExercises: newExercises,
      ),
      ImportFileResponse.fromBuffer,
    );
    await loadExercises();
    return done;
  }

  /// An imported lift sorted out: it was [into] all along (its workouts
  /// with it), or with [into] empty, a lift of its own. Returns the
  /// workouts that moved.
  Future<int> sortExercise(String exercise, String into) async {
    final done = await _call(
      'SortExercise',
      SortExerciseRequest(exercise: exercise, into: into),
      SortExerciseResponse.fromBuffer,
    );
    await loadExercises();
    return done.workouts;
  }

  /// Create or update [template], one of the program's workouts.
  Future<WorkoutTemplate> saveTemplate(WorkoutTemplate template) async =>
      (await _call(
        'SaveTemplate',
        SaveTemplateRequest()..template = template,
        SaveTemplateResponse.fromBuffer,
      )).template;

  /// [exercises] planned as one workout, as starting a template of them
  /// would plan it: as workout [templateId] does them, when it's saved.
  Future<TemplatePlan> getTemplatePlan(
    List<String> exercises, {
    String templateId = '',
  }) async => (await _call(
    'GetTemplatePlan',
    GetTemplatePlanRequest(exercises: exercises, templateId: templateId),
    GetTemplatePlanResponse.fromBuffer,
  )).plan;

  /// The workout as moving [exercise] to [weightLb] (and [targetReps],
  /// [sets]; 0 leaves them) would leave it, without doing it: for the edit
  /// sheet to show the warmup a working weight leads to before Save.
  Future<GetWorkoutResponse> previewAdjustExercise(
    String workoutId,
    String exercise,
    double weightLb, {
    int targetReps = 0,
    int sets = 0,
  }) => _call(
    'PreviewAdjustExercise',
    AdjustExerciseWeightRequest()
      ..workoutId = workoutId
      ..exercise = exercise
      ..workingWeight = weightLb
      ..targetReps = targetReps
      ..sets = sets,
    GetWorkoutResponse.fromBuffer,
  );

  Future<void> deleteTemplate(String templateId) => _call(
    'DeleteTemplate',
    DeleteTemplateRequest()..templateId = templateId,
    DeleteTemplateResponse.fromBuffer,
  );

  /// The user's order of [templateIds]; with [rotationCount], the first
  /// that many are in rotation and the rest reserves.
  Future<void> reorderTemplates(
    List<String> templateIds, {
    int? rotationCount,
  }) {
    final request = ReorderTemplatesRequest()..templateIds.addAll(templateIds);
    if (rotationCount != null) request.rotationCount = rotationCount;
    return _call(
      'ReorderTemplates',
      request,
      ReorderTemplatesResponse.fromBuffer,
    );
  }

  /// The user's own weight and reps (and optionally sets) for one lift:
  /// the plan carries on from it. Reps of 0 removes it.
  Future<ExercisePlan> setOverride({
    required String exercise,
    required double weight,
    required int reps,
    int? sets,
  }) async {
    final request = SetOverrideRequest()
      ..exercise = exercise
      ..weight = weight
      ..reps = reps;
    if (sets != null) request.sets = sets;
    return (await _call(
      'SetOverride',
      request,
      SetOverrideResponse.fromBuffer,
    )).plan;
  }

  /// Finishes setup: saves the unit and copies the chosen library
  /// templates (the library's defaults when none are named).
  Future<void> completeOnboarding({
    required WeightUnit unit,
    List<String> libraryIds = const [],
  }) async {
    final request = CompleteOnboardingRequest()
      ..unit = unit
      ..libraryIds.addAll(libraryIds);
    await _call(
      'CompleteOnboarding',
      request,
      CompleteOnboardingResponse.fromBuffer,
    );
  }

  /// The template library everyone picks from.
  Future<List<LibraryTemplate>> listTemplateLibrary() async =>
      (await templateLibrary()).templates;

  /// The template library and the ready-made plans made from it. The
  /// same for everyone while the app runs (it is built into the core), so
  /// asked for once: a big answer, slow to decode, kept from then on.
  Future<ListTemplateLibraryResponse> templateLibrary() => _library ??=
      _call(
        'ListTemplateLibrary',
        ListTemplateLibraryRequest(),
        ListTemplateLibraryResponse.fromBuffer,
      )..catchError((Object _) {
        _library = null;
        return ListTemplateLibraryResponse();
      });
  Future<ListTemplateLibraryResponse>? _library;

  /// Makes a ready-made plan the rotation: entries the user lacks are
  /// added, the rest become reserves.
  Future<void> applyLibraryPlan(String planId) => _call(
    'ApplyLibraryPlan',
    ApplyLibraryPlanRequest(planId: planId),
    ApplyLibraryPlanResponse.fromBuffer,
  );

  /// Adds library entries to the user's templates, following the library,
  /// into the rotation or (by default) as reserves; ones the user already
  /// has are skipped.
  Future<void> addLibraryTemplates(
    List<String> libraryIds, {
    bool inRotation = false,
  }) => _call(
    'AddLibraryTemplates',
    AddLibraryTemplatesRequest(libraryIds: libraryIds, inRotation: inRotation),
    AddLibraryTemplatesResponse.fromBuffer,
  );

  /// Brings in [history] as it was (an account moving here).
  Future<void> importHistory(ImportHistory history) =>
      _call('ImportHistory', history, ImportHistoryResponse.fromBuffer);

  Future<List<UserSetting>> getSettings() async => (await _call(
    'GetSettings',
    GetSettingsRequest(),
    GetSettingsResponse.fromBuffer,
  )).settings;

  /// The foods a total can be counted in, the default first, and the one
  /// the account's are counted in (the core's choice).
  Future<ListFoodsResponse> listFoods() =>
      _call('ListFoods', ListFoodsRequest(), ListFoodsResponse.fromBuffer);

  Future<void> updateSetting(UserSetting setting) => _call(
    'UpdateSetting',
    UpdateSettingRequest(setting: setting),
    UpdateSettingResponse.fromBuffer,
  );

  /// Every body weight the account holds, oldest first.
  Future<List<BodyWeightReading>> getBodyWeight() async => (await _call(
    'GetBodyWeight',
    GetBodyWeightRequest(),
    GetBodyWeightResponse.fromBuffer,
  )).readings;

  /// Record a body weight measured at [measuredAtMs]. With [ifNewer] (one
  /// from Health, or the profile's) the core records it only when it was
  /// measured after the account's latest. Whether it was recorded.
  Future<bool> recordBodyWeight(
    double kg, {
    required int measuredAtMs,
    bool fromHealth = false,
    bool ifNewer = false,
  }) async => (await _call(
    'RecordBodyWeight',
    RecordBodyWeightRequest(
      weightKg: kg,
      measuredAtMs: Int64(measuredAtMs),
      fromHealth: fromHealth,
      ifNewer: ifNewer,
    ),
    RecordBodyWeightResponse.fromBuffer,
  )).recorded;

  /// Everything else the person measures of their body, in the order they
  /// added it, each with its readings oldest first.
  Future<List<BodyMeasure>> getBodyMeasures() async => (await _call(
    'GetBodyMeasures',
    GetBodyMeasuresRequest(),
    GetBodyMeasuresResponse.fromBuffer,
  )).measures;

  /// Start measuring something: its id.
  Future<String> addBodyMeasure(String name, String unit) async => (await _call(
    'AddBodyMeasure',
    AddBodyMeasureRequest(name: name, unit: unit),
    AddBodyMeasureResponse.fromBuffer,
  )).id;

  Future<void> editBodyMeasure(String id, String name, String unit) => _call(
    'EditBodyMeasure',
    EditBodyMeasureRequest(id: id, name: name, unit: unit),
    EditBodyMeasureResponse.fromBuffer,
  );

  Future<void> removeBodyMeasure(String id) => _call(
    'RemoveBodyMeasure',
    RemoveBodyMeasureRequest(id: id),
    RemoveBodyMeasureResponse.fromBuffer,
  );

  /// What was measured at [measuredAtMs]: the weight in kg (null: not
  /// weighed) and the measures' values by id, all recorded or none.
  Future<void> recordMeasurements({
    required int measuredAtMs,
    double? weightKg,
    Map<String, double> values = const {},
  }) => _call(
    'RecordMeasurements',
    RecordMeasurementsRequest(
      measuredAtMs: Int64(measuredAtMs),
      weightKg: weightKg ?? 0,
      values: [
        for (final MapEntry(:key, :value) in values.entries)
          BodyMeasureValue(id: key, value: value),
      ],
    ),
    RecordMeasurementsResponse.fromBuffer,
  );
}

/// An answer read once for as long as it stays the same, byte for byte.
class _Read<T> {
  final T Function(List<int>) _parse;
  List<int> _bytes = const [];
  T? _answer;

  _Read(this._parse);

  T call(List<int> bytes) {
    if (_answer case final answer? when listEquals(bytes, _bytes)) {
      return answer;
    }
    _bytes = bytes;
    return _answer = _parse(bytes);
  }
}
