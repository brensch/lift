// Direct access to the same backend the app talks to. Two uses:
//  1. Read backend state: an account as the server holds it (pulled and
//     folded by the core, exactly as a reinstalled phone would).
//  2. Drive *API peers* — additional users (Bob, Carol) who act like phones:
//     their own in-memory core, their events pushed over Sync. The app under
//     test sees them exactly as it would see real phones.
//
// A peer logged in as the app's own user only reads, so what the app shows is
// the app's own doing.
//
// The backend is at 127.0.0.1, on the app's own port.

import 'dart:async';

import 'package:fixnum/fixnum.dart';
import 'package:grpc/grpc.dart';
import 'package:protobuf/protobuf.dart' show GeneratedMessage;
import 'package:schlift/gen/workout/v1/account.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/assistant.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/auth.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/group.pbgrpc.dart';
import 'package:schlift/gen/workout/v1/settings.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/main.dart' show serverPort;
import 'package:schlift/services/local_core.dart';

/// A gRPC connection to the backend, plus helpers to seed state and assert it.
class Api {
  Api._(this._channel);

  final ClientChannel _channel;
  late final AuthServiceClient auth = AuthServiceClient(_channel);
  late final SyncServiceClient sync = SyncServiceClient(_channel);
  late final MultiplayerServiceClient multiplayer = MultiplayerServiceClient(
    _channel,
  );
  late final AssistantServiceClient assistants = AssistantServiceClient(
    _channel,
  );

  static Api connect() {
    final channel = ClientChannel(
      '127.0.0.1',
      port: serverPort,
      options: const ChannelOptions(
        credentials: ChannelCredentials.insecure(),
        idleTimeout: Duration(seconds: 5),
      ),
    );
    return Api._(channel);
  }

  Future<void> close() => _channel.shutdown();

  /// What a peer says its app is: one newer than any the server asks for. It
  /// has none of its own, and a server that asks for a version lets in no
  /// caller without one.
  static const version = {'x-app-version': '99.1.0'};

  CallOptions _authed(String token) =>
      CallOptions(metadata: {'x-session-token': token, ...version});

  /// Dev-login (test-auth) as [username]; returns the peer's session.
  Future<Peer> login(String username) async {
    final resp = await auth.testLogin(TestLoginRequest(username: username));
    return Peer(this, username, resp.sessionToken, resp.userId);
  }
}

/// A user acting like a phone of their own, entirely through the API.
class Peer {
  Peer(this._api, this.username, this.token, this.userId);

  final Api _api;
  final String username;
  final String token;
  final String userId;
  String? workoutId;

  /// Set once this peer has adopted the app's own workout: from then on it
  /// only reads.
  bool _readOnly = false;

  LocalCore? _core;

  CallOptions get _opts => _api._authed(token);

  /// This peer's copy of the account, level with the server's: one sync,
  /// as the app's stream does it. It opens with what this peer holds and the
  /// server sends the rest; what it recorded goes up and comes back placed.
  /// Done once it holds everything the server does and nothing waits.
  Future<LocalCore> _synced() async {
    final core = _core ??= await LocalCore.memory(userId);
    final up = StreamController<SyncRequest>();
    final down = _api.sync.sync(up.stream, options: _opts);
    up.add(
      SyncRequest(
        open: SyncOpen(
          afterSeq: Int64(await core.opensAfter()),
          fold: await LocalCore.foldRules(),
          pendingIds: await core.pendingIds(),
          lastId: await core.confirmedId(),
        ),
      ),
    );
    final (packed, _) = await core.outbox(0);
    if (packed.isNotEmpty) up.add(SyncRequest(events: packed));
    await for (final message in down) {
      // A peer behind or new is sent the account whole, as of a seq, and
      // nothing after it until something changes; one level with the
      // server hears the head.
      final int head;
      if (message.hasAccount()) {
        final account = message.account;
        await core.receiveAccount(
          account.snapshot,
          account.seq.toInt(),
          account.lastId,
          account.placedIds,
        );
        head = account.seq.toInt();
      } else if (message.hasEvents()) {
        head = message.events.head.toInt();
        await core.receive(message.events.packed);
      } else {
        continue;
      }
      // A workout under way waits on the server until it ends: nothing
      // else may wait.
      if (await core.oldestPendingAtMs() == 0 &&
          await core.confirmed() >= head) {
        break;
      }
    }
    await up.close();
    return core;
  }

  /// The last seq of the account's log as the server holds it.
  Future<int> serverSeq() async => (await _synced()).confirmed();

  Future<T> _read<T extends GeneratedMessage>(
    String method,
    GeneratedMessage request,
    T Function(List<int>) parse,
  ) async => (await _current()).call(method, request, parse);

  /// While [offline] runs, this peer's phone has no signal: its writes are
  /// recorded on its core and read back from it, and none is synced.
  bool _offline = false;

  /// The account as this peer holds it: level with the server, or while
  /// offline as it recorded it.
  Future<LocalCore> _current() async =>
      _offline && _core != null ? _core! : await _synced();

  /// Run [writes] as a phone with no signal would, then sync once: a
  /// history seeded in one go instead of a round trip a set. What it
  /// records reaches the server, and the app, all at once at the end.
  Future<void> offline(Future<void> Function() writes) async {
    await _synced();
    _offline = true;
    try {
      await writes();
    } finally {
      _offline = false;
    }
    await _synced();
  }

  /// A write, as this peer's phone would make it: recorded on its core,
  /// then synced until the server has placed it.
  Future<T> _write<T extends GeneratedMessage>(
    String method,
    GeneratedMessage request,
    T Function(List<int>) parse,
  ) async {
    if (_readOnly) {
      throw StateError(
        'one phone records an account: $username is the app under test',
      );
    }
    final core = await _current();
    final response = await core.call(method, request, parse);
    if (!_offline) await _synced();
    return response;
  }

  /// Set up the account as onboarding's defaults do (pounds, the library's
  /// default workouts), recorded on this peer's phone and placed: an app
  /// signing in as it lands on home.
  Future<void> onboard() => _write(
    'CompleteOnboarding',
    CompleteOnboardingRequest()..unit = WeightUnit.WEIGHT_UNIT_LB,
    CompleteOnboardingResponse.fromBuffer,
  );

  Future<String> inviteToken() async {
    final r = await _api.multiplayer.getMyInviteToken(
      GetMyInviteTokenRequest(),
      options: _opts,
    );
    return r.inviteToken;
  }

  /// Join the session that [inviteToken] belongs to.
  Future<void> joinViaInvite(String inviteToken) async {
    await _api.multiplayer.joinViaInvite(
      JoinViaInviteRequest(inviteToken: inviteToken),
      options: _opts,
    );
  }

  /// Full detail (proposed + completed sets) for the adopted workout, as the
  /// server holds it.
  Future<GetWorkoutResponse?> workoutDetail() async {
    if (workoutId == null) return null;
    return _read(
      'GetWorkout',
      GetWorkoutRequest(workoutId: workoutId),
      GetWorkoutResponse.fromBuffer,
    );
  }

  /// The adopted workout as the server holds it once it has ended: written
  /// with the batch after its end, so waited for.
  Future<GetWorkoutResponse> endedWorkoutDetail({int seconds = 20}) async {
    Object? last;
    for (var i = 0; i < seconds; i++) {
      try {
        final detail = await workoutDetail();
        if (detail != null && detail.workout.endedAtMs != Int64.ZERO) {
          return detail;
        }
      } catch (e) {
        last = e; // not written yet: the peer's account doesn't hold it
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw StateError(
      'the server never held workout $workoutId ended (${last ?? "not ended"})',
    );
  }

  /// The home payload: templates, plans, volume, suggestion.
  Future<GetHomeResponse> home() =>
      _read('GetHome', GetHomeRequest(), GetHomeResponse.fromBuffer);

  /// One exercise's plan (what the next workout gives it).
  Future<ExercisePlan?> planFor(String exercise) async {
    final response = await home();
    for (final plan in response.plans) {
      if (plan.decision.exercise == exercise) return plan;
    }
    return null;
  }

  /// The user's own numbers for [exercise]: the next start gives it
  /// exactly these.
  Future<void> _setOverride(
    String exercise,
    double weight, {
    required int reps,
    required int sets,
  }) => _write(
    'SetOverride',
    SetOverrideRequest(
      exercise: exercise,
      weight: weight,
      reps: reps,
      sets: sets,
    ),
    SetOverrideResponse.fromBuffer,
  );

  /// Start a simple one-exercise workout (used to give a peer visible
  /// activity). The core plans everything, so the weight is set by hand
  /// first.
  Future<void> startWorkout(
    String name,
    String exercise,
    double weight,
    int sets,
  ) async {
    await _setOverride(exercise, weight, reps: 5, sets: sets);
    final resp = await _write(
      'StartWorkout',
      StartWorkoutRequest()
        ..name = name
        ..exercises.add(exercise),
      StartWorkoutResponse.fromBuffer,
    );
    workoutId = resp.workout.id;
  }

  /// Follow the app's workout [id] (the same user), to read what the
  /// server holds of it once it has ended. Read-only from here on.
  void adoptWorkout(String id) {
    _readOnly = true;
    workoutId = id;
  }

  /// Run a whole workout end to end: start it with the given lifts (each
  /// `exercise` at `weight`), complete every working set, and end it. Used
  /// to seed a peer's workout history.
  Future<void> doWorkout(
    String name,
    List<MapEntry<String, double>> lifts, {
    int sets = 5,
    int reps = 5,
  }) async {
    final req = StartWorkoutRequest()..name = name;
    for (final lift in lifts) {
      await _setOverride(lift.key, lift.value, reps: reps, sets: sets);
      req.exercises.add(lift.key);
    }
    final resp = await _write(
      'StartWorkout',
      req,
      StartWorkoutResponse.fromBuffer,
    );
    workoutId = resp.workout.id;
    await completeAllWorkingSets();
    await endWorkout();
  }

  /// Complete every pending working (non-warmup) set at its target, a
  /// calibration rung answered "right" so the working sets follow.
  Future<int> completeAllWorkingSets() async {
    if (workoutId == null) return 0;
    var done = 0;
    for (var i = 0; i < 50; i++) {
      final w = (await workoutDetail())!;
      final pending = w.proposedSets.where(
        (set) =>
            !set.warmup &&
            !set.cancelled &&
            !w.completedSets.any((c) => c.proposedSetId == set.id),
      );
      if (pending.isEmpty) break;
      final set = pending.first;
      await _complete(set, set.targetReps);
      done++;
    }
    return done;
  }

  Future<void> _complete(ProposedSet set, int reps) => _write(
    'AppendWorkoutMutations',
    AppendWorkoutMutationsRequest(
      mutations: [
        WorkoutMutation(
          completeSet: CompleteSetRequest()
            ..workoutId = workoutId!
            ..proposedSetId = set.id
            ..actualReps = reps
            ..actualWeight = set.targetWeight,
        ),
      ],
    ),
    AppendWorkoutMutationsResponse.fromBuffer,
  );

  /// Complete the next pending working set of the peer's workout.
  Future<void> completeNextSet(int reps) async {
    if (workoutId == null) return;
    final w = (await workoutDetail())!;
    final pending = w.proposedSets.where(
      (s) =>
          !s.warmup &&
          !s.cancelled &&
          !w.completedSets.any((c) => c.proposedSetId == s.id),
    );
    if (pending.isEmpty) return;
    await _complete(pending.first, reps);
  }

  /// Whether [exercise] has ever been performed (a session behind its
  /// plan). Before that, a loaded exercise opens with a calibration ramp
  /// instead of warmups + working sets.
  Future<bool> hasPerformed(String exercise) async {
    final plan = await planFor(exercise);
    return plan != null && plan.lastPerformedAtMs > Int64.ZERO;
  }

  Future<void> endWorkout() async {
    if (workoutId == null) return;
    await _write(
      'EndWorkout',
      EndWorkoutRequest(workoutId: workoutId),
      EndWorkoutResponse.fromBuffer,
    );
  }

  Future<void> leaveSession() async {
    await _api.multiplayer.leaveCurrentSession(
      LeaveCurrentSessionRequest(),
      options: _opts,
    );
  }

  /// People this user has trained with (durable session history).
  Future<List<TrainingPartner>> trainingPartners() async {
    final r = await _api.multiplayer.getTrainingPartners(
      GetTrainingPartnersRequest(),
      options: _opts,
    );
    return r.partners;
  }

  /// Ask a known partner to train together (they must approve).
  Future<String> requestJoinPartner(String partnerUserId) async {
    final r = await _api.multiplayer.requestJoinPartner(
      RequestJoinPartnerRequest(partnerUserId: partnerUserId),
      options: _opts,
    );
    return r.requestId;
  }
}
