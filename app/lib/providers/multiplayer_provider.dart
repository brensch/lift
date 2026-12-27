import 'dart:async';

import 'package:fixnum/fixnum.dart';
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:grpc/grpc.dart' show GrpcError, StatusCode;
import '../logic/say_error.dart';
import '../services/toast.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../logic/exercises.dart';
import '../logic/utils.dart' show retryDelay;
import '../services/account_sync.dart';
import '../services/app_logger.dart';
import '../services/error_modal_service.dart';
import '../services/multiplayer_service.dart';
import '../logic/clock.dart';

/// The caller's multiplayer session and the requests to join them.
///
/// Membership lives on the server; the Sync stream ([AccountSync]) brings
/// who is in the session whenever that changes, and each partner's workout
/// as events, which this phone's core folds into where they're up to. This
/// provider only reflects them, and makes the online-only calls (join,
/// leave, ask).
class MultiplayerProvider extends ChangeNotifier {
  final MultiplayerServiceWrapper _service;
  final AccountSync? _feed;

  String? _sessionId;
  List<ParticipantStatus> _participants = const [];
  String? _myInviteToken;
  bool _disposed = false;
  bool _syncEnabled = false;

  /// [feed] is the signed-in account's Sync stream; null for the tutorial,
  /// which trains alone.
  MultiplayerProvider(this._service, {AccountSync? feed}) : _feed = feed {
    _feed?.addListener(_heard);
    _motivationsHeard = _feed?.motivations.listen(_motivated);
  }

  StreamSubscription<Motivation>? _motivationsHeard;
  final List<Motivation> _motivations = [];

  /// The most waiting to be thanked for: more, after an hour with the
  /// phone away, would be a chore.
  static const _motivationsKept = 5;

  /// The words from a gym bro on show over the app, until thanked; then
  /// the next, if more came meanwhile.
  Motivation? get motivation => _motivations.firstOrNull;

  void _motivated(Motivation motivation) {
    if (_motivations.length >= _motivationsKept ||
        _motivations.any((m) => m.id == motivation.id)) {
      return;
    }
    _motivations.add(motivation);
    _dropOldMotivations();
    if (!_disposed) notifyListeners();
  }

  /// Words are for the set in hand: not shown to someone long done, back in
  /// the app after it.
  static const _motivationLasts = Duration(minutes: 10);

  bool _dropOldMotivations() {
    final since = Clock.nowMs() - _motivationLasts.inMilliseconds;
    final before = _motivations.length;
    _motivations.removeWhere(
      (m) => m.sentAtMs != Int64.ZERO && m.sentAtMs.toInt() < since,
    );
    return _motivations.length != before;
  }

  /// The app is back on screen: what ran out while it was away goes.
  void cameBack() {
    _showRequests(_incomingRequests);
    if (_dropOldMotivations() && !_disposed) notifyListeners();
  }

  /// Thanked: the words on show go.
  void thank() {
    if (_motivations.isEmpty) return;
    _motivations.removeAt(0);
    if (!_disposed) notifyListeners();
  }

  /// How long before someone can be motivated again (the server's
  /// MOTIVATIONS), and when each next can be, from sending one here or
  /// from the server with their stats.
  static const _motivateEvery = Duration(minutes: 5);
  final Map<String, DateTime> _motivateFrom = {};

  /// Not motivated in the last five minutes: they can be again.
  bool canMotivate(String userId) {
    final from = _motivateFrom[userId];
    return from == null || !Clock.now().isBefore(from);
  }

  /// Send a gym bro who is training [text]. Null when sent, else why not.
  Future<String?> motivate(String userId, String text) async {
    try {
      await _service.motivate(userId, text.trim());
      _motivateFrom[userId] = Clock.now().add(_motivateEvery);
      return null;
    } catch (e) {
      return sayError(e);
    }
  }

  /// Your gym bros' stats ([only] that one, or all) and your own, weeks
  /// and months on this phone's clock.
  Future<GetGymBroStatsResponse> gymBroStats({String? only}) async {
    final response = await _service.getGymBroStats([
      ?only,
    ], Clock.now().timeZoneOffset.inSeconds);
    for (final bro in response.bros) {
      _motivateFrom[bro.user.id] = Clock.now().add(
        Duration(seconds: bro.motivateInSeconds),
      );
    }
    return response;
  }

  String? get sessionId => _sessionId;

  /// The partners on show, each as their workout's events fold.
  List<ParticipantStatus> get participants => _participants;
  bool get isInSession => sessionId != null;
  String? get myInviteToken => _myInviteToken;

  /// The last try for the invite token failed: it's asked for again later,
  /// or now ([retryInviteToken]).
  bool get inviteTokenFailed => _inviteTokenFailed;
  bool _inviteTokenFailed = false;

  Future<void> retryInviteToken() async {
    _inviteTokenFailed = false;
    notifyListeners();
    await _ensureInviteToken();
  }

  /// Ask for the invite token again: removing a gym bro, here or on another
  /// phone, replaces it. The one held stays on show until then.
  Future<void> refreshInviteToken() async {
    try {
      final token = await _service.getMyInviteToken();
      if (_disposed || token == _myInviteToken) return;
      AppLogger.instance.keepOut(token);
      _myInviteToken = token;
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn(
        'Multiplayer',
        'refreshInviteToken failed',
        error: e,
      );
    }
  }

  List<TrainingPartner> _trainingPartners = [];
  List<TrainingPartner> get trainingPartners => _trainingPartners;

  List<JoinRequest> _incomingRequests = [];
  List<JoinRequest> get incomingRequests => _incomingRequests;

  /// How long a request to join can be answered (the server's
  /// JOIN_REQUEST_TTL_MS): an older one is not shown.
  static const _requestsLast = Duration(seconds: 120);

  /// Set for when the first request on show can no longer be answered.
  Timer? _expiry;

  /// The stream brought something down.
  void _heard() {
    final feed = _feed;
    if (feed == null || !_syncEnabled) return;
    unawaited(_refresh(feed));
    _showRequests(feed.joinRequests.requests);
  }

  /// Show those of [requests] that can still be answered, until the first
  /// of them can't.
  void _showRequests(List<JoinRequest> requests) {
    final now = Clock.nowMs();
    final since = now - _requestsLast.inMilliseconds;
    requests = requests.where((r) => r.createdAtMs.toInt() >= since).toList();
    final changed =
        requests.map((r) => r.requestId).join(',') !=
        _incomingRequests.map((r) => r.requestId).join(',');
    _incomingRequests = requests;
    _expiry?.cancel();
    _expiry = null;
    if (requests.isNotEmpty && !_disposed) {
      final first = requests
          .map((r) => r.createdAtMs.toInt())
          .reduce((a, b) => a < b ? a : b);
      // The moment after the last one the server still answers it in.
      final gone = first + _requestsLast.inMilliseconds + 1;
      _expiry = Timer(
        Duration(milliseconds: gone - now),
        () => _showRequests(_incomingRequests),
      );
    }
    if (changed && !_disposed) notifyListeners();
  }

  int _refreshes = 0;

  /// The session as the stream last brought it, each partner's status
  /// folded from their events (null ones are off show).
  Future<void> _refresh(AccountSync feed) async {
    final refresh = ++_refreshes;
    final session = feed.session;
    final participants = <ParticipantStatus>[];
    for (final member in session.members) {
      final status = await feed.partnerStatus(member);
      if (status == null) continue;
      // A partner's own lifts are named by their program.
      ExerciseCatalog.learn(status.exercises.map(CatalogExercise.from));
      participants.add(status..user = member.user);
    }
    if (refresh != _refreshes || _disposed) return;
    final id = session.sessionId.isEmpty ? null : session.sessionId;
    if (id == _sessionId && listEquals(participants, _participants)) return;
    final joined = !setEquals(
      _memberIds(participants),
      _memberIds(_participants),
    );
    _sessionId = id;
    _participants = participants;
    notifyListeners();
    // Someone new trained with you is a gym bro now: fetch them.
    if (joined) unawaited(loadTrainingPartners());
  }

  static Set<String> _memberIds(List<ParticipantStatus> participants) => {
    for (final p in participants) p.user.id,
  };

  void _clearSession() {
    _refreshes++;
    if (_sessionId == null && _participants.isEmpty) return;
    final had = _participants.isNotEmpty;
    _sessionId = null;
    _participants = const [];
    if (_disposed) return;
    notifyListeners();
    // Those you trained with come back to the gym bros: fetched again, in
    // case they are new.
    if (had) unawaited(loadTrainingPartners());
  }

  var _partnersAsked = 0;

  /// Load the caller's training-partner history (people they've trained with),
  /// so the pairing UI can offer familiar faces for a one-tap re-pair.
  Future<void> loadTrainingPartners() async {
    // Asked again before an answer came: only the last asked is kept, so
    // an older answer landing late never puts back who has changed since.
    final asked = ++_partnersAsked;
    try {
      final partners = await _service.getTrainingPartners();
      if (asked != _partnersAsked) return;
      _trainingPartners = partners;
      notifyListeners();
    } catch (e) {
      AppLogger.instance.warn(
        'Multiplayer',
        'getTrainingPartners failed',
        error: e,
      );
    }
  }

  /// Ask a known partner to train together. Returns null on success, or a
  /// human-readable message on failure. They must approve before you're paired.
  /// The friends asked to train and not yet heard from: each until its
  /// request runs out on the server ([_requestLifetime], as
  /// JOIN_REQUEST_TTL_MS there). A friend who accepts is in the session
  /// and no longer listed; one who declines isn't told to us, so their ask
  /// shows as pending until it runs out.
  final Map<String, DateTime> _askedUntil = {};
  final Map<String, Timer> _askExpiries = {};
  static const _requestLifetime = Duration(seconds: 120);

  /// Whether a request sent to [partnerUserId] is still waiting on them.
  bool isAskPending(String partnerUserId) =>
      _askedUntil[partnerUserId]?.isAfter(Clock.now()) ?? false;

  void _markAsked(String partnerUserId) {
    _askedUntil[partnerUserId] = Clock.now().add(_requestLifetime);
    _askExpiries[partnerUserId]?.cancel();
    _askExpiries[partnerUserId] = Timer(_requestLifetime, () {
      _askedUntil.remove(partnerUserId);
      _askExpiries.remove(partnerUserId);
      if (!_disposed) notifyListeners();
    });
    notifyListeners();
  }

  /// Leave the session you're in; your workout carries on, solo. The
  /// server sends the session without you down the Sync stream. Null when
  /// done, else why not.
  Future<String?> leaveSession() async {
    try {
      await _service.leaveCurrentSession();
      return null;
    } catch (e) {
      return sayError(e);
    }
  }

  /// Take [userId] off your friends: gone from the list at once, and put
  /// back if the server refuses. Null when done, else why not.
  Future<String?> removeFriend(String userId) async {
    final before = _trainingPartners;
    _trainingPartners = [
      for (final p in before)
        if (p.user.id != userId) p,
    ];
    notifyListeners();
    try {
      await _service.removeFriend(userId);
      // The server gave me a new invite link, so theirs opens nothing.
      unawaited(refreshInviteToken());
      return null;
    } catch (e) {
      _trainingPartners = before;
      notifyListeners();
      return sayError(e);
    }
  }

  /// Whether you're told when [partner] starts a workout.
  static bool toldOfStart(TrainingPartner partner) =>
      partner.alerts.contains(FriendAlert.FRIEND_ALERT_STARTED);

  /// Be told, or not, when [userId] starts a workout. Shown at once, and
  /// put back if the server refuses. Null when set, else why not.
  Future<String?> setStartAlert(String userId, bool on) async {
    void show(bool value) {
      _trainingPartners = [
        for (final p in _trainingPartners)
          if (p.user.id != userId)
            p
          else
            (p.deepCopy()
              ..alerts.remove(FriendAlert.FRIEND_ALERT_STARTED)
              ..alerts.addAll([if (value) FriendAlert.FRIEND_ALERT_STARTED])),
      ];
      notifyListeners();
    }

    show(on);
    try {
      await _service.setFriendAlert(
        userId,
        FriendAlert.FRIEND_ALERT_STARTED,
        on,
      );
      return null;
    } catch (e) {
      show(!on);
      return sayError(e);
    }
  }

  /// Whether my workout [templateId] has gone to this friend: each does
  /// once, as the server keeps it.
  bool sharedWith(String userId, String templateId) => _trainingPartners.any(
    (p) => p.user.id == userId && p.sharedTemplateIds.contains(templateId),
  );

  /// Shares one of my workouts with a friend, once: shared already, it
  /// does nothing.
  Future<String?> suggestWorkout(String userId, String templateId) async {
    if (sharedWith(userId, templateId)) return null;
    try {
      await _service.suggestWorkout(userId, templateId);
      _trainingPartners = [
        for (final p in _trainingPartners)
          if (p.user.id != userId)
            p
          else
            (p.deepCopy()..sharedTemplateIds.add(templateId)),
      ];
      notifyListeners();
      return null;
    } catch (e) {
      return sayError(e);
    }
  }

  Future<String?> requestJoinPartner(String partnerUserId) async {
    try {
      await _service.requestJoinPartner(partnerUserId);
      _markAsked(partnerUserId);
      return null;
    } catch (e) {
      AppLogger.instance.warn(
        'Multiplayer',
        'requestJoinPartner failed',
        error: e,
      );
      return sayError(e);
    }
  }

  /// Approve or decline an incoming request. On approve the stream brings
  /// the shared session down as soon as it exists.
  /// A failed accept is shown, as no session forms.
  Future<void> respondToJoinRequest(String requestId, bool accept) async {
    try {
      await _service.respondJoinRequest(requestId, accept);
    } catch (e) {
      AppLogger.instance.warn(
        'Multiplayer',
        'respondJoinRequest failed',
        error: e,
      );
      if (accept && !_toldTwoGroups(e)) {
        ErrorModalService.showError(
          e is GrpcError && e.code == StatusCode.notFound
              ? copy.joinRequest.expired
              : sayError(e),
        );
      }
    }
    _incomingRequests = _incomingRequests
        .where((r) => r.requestId != requestId)
        .toList();
    if (!_disposed) notifyListeners();
  }

  void startSync() {
    if (_disposed) return;
    AppLogger.instance.info('Multiplayer', 'startSync');
    _syncEnabled = true;
    unawaited(_ensureInviteToken());
    // Read now, so the gym bros are there the first time the page opens.
    unawaited(loadTrainingPartners());
    _heard();
  }

  /// The server stopped accepting this phone's session: nothing more is
  /// asked of it until [startSync] again.
  void stopSync() {
    _syncEnabled = false;
  }

  bool _inviteTokenRetryScheduled = false;
  int _inviteTokenFailures = 0;

  /// Lazily load the caller's invite token (stable across calls unless rotated).
  Future<String?> _ensureInviteToken() async {
    if (_myInviteToken != null) return _myInviteToken;
    try {
      final token = await _service.getMyInviteToken();
      AppLogger.instance.keepOut(token);
      _myInviteToken = token;
      _inviteTokenFailures = 0;
      _inviteTokenFailed = false;
      if (!_disposed) notifyListeners();
      return token;
    } catch (e) {
      // A lapsed session won't get better by asking again.
      final retry = !(e is GrpcError && e.code == StatusCode.unauthenticated);
      AppLogger.instance.warn(
        'Multiplayer',
        retry
            ? 'getMyInviteToken failed, will retry'
            : 'getMyInviteToken failed',
        error: e,
      );
      _inviteTokenFailed = true;
      if (!_disposed) notifyListeners();
      if (retry) _scheduleInviteTokenRetry();
      return null;
    }
  }

  void _scheduleInviteTokenRetry() {
    if (_inviteTokenRetryScheduled || _disposed || !_syncEnabled) return;
    _inviteTokenRetryScheduled = true;
    Timer(retryDelay(_inviteTokenFailures++), () {
      _inviteTokenRetryScheduled = false;
      if (!_disposed && _syncEnabled) {
        unawaited(_ensureInviteToken());
      }
    });
  }

  /// Accepts either a raw invite token or a share URL containing `?join=<token>`.
  Future<String?> joinViaInvite(String tokenOrUrl) async {
    final token = _extractToken(tokenOrUrl);
    if (token.isEmpty) {
      final msg = copy.invite.invalid;
      ErrorModalService.showError(msg);
      return msg;
    }
    AppLogger.instance.keepOut(token);
    try {
      await _service.joinViaInvite(token);
      _syncEnabled = true;
      // The session fills in where they are: nothing to toast.
      return null;
    } catch (e) {
      AppLogger.instance.error('Multiplayer', 'joinViaInvite failed', error: e);
      if (_toldTwoGroups(e)) return copy.multiplayer.twoGroups;
      final cleanError = sayError(e);
      ErrorModalService.showError(cleanError);
      return cleanError;
    }
  }

  /// When [e] is the server refusing to join two groups (both of you are
  /// in one), says so in a toast. Whether it was.
  static bool _toldTwoGroups(Object e) {
    final two =
        e is GrpcError &&
        e.code == StatusCode.failedPrecondition &&
        e.message == 'two_groups';
    if (two) showToast(msg: copy.multiplayer.twoGroups);
    return two;
  }

  String _extractToken(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.queryParameters['join'] != null) {
      return uri.queryParameters['join']!.trim();
    }
    return trimmed;
  }

  void clear() {
    _syncEnabled = false;
    _clearSession();
    _myInviteToken = null;
    _inviteTokenFailed = false;
    // The next account on this phone sees nothing of this one's, nor an
    // answer still on its way.
    _partnersAsked++;
    _trainingPartners = [];
    _incomingRequests = [];
    _motivations.clear();
    _motivateFrom.clear();
    _expiry?.cancel();
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    for (final timer in _askExpiries.values) {
      timer.cancel();
    }
    _feed?.removeListener(_heard);
    unawaited(_motivationsHeard?.cancel());
    super.dispose();
  }
}
