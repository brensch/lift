import 'package:grpc/grpc.dart';

import '../gen/workout/v1/group.pb.dart';
import '../gen/workout/v1/group.pbgrpc.dart';
import 'grpc_client.dart';

class MultiplayerServiceWrapper {
  final GrpcClient _client;

  static final _defaultCallOptions = CallOptions(
    timeout: Duration(seconds: 10),
  );

  /// Someone is waiting on the answer: a dead connection is given up on
  /// sooner, and the answer sent again on a new one.
  static final _joinCallOptions = CallOptions(timeout: Duration(seconds: 5));

  MultiplayerServiceWrapper(this._client);

  Future<String> joinViaInvite(String inviteToken) async {
    final req = JoinViaInviteRequest()..inviteToken = inviteToken;
    final response = await _client.multiplayerService.joinViaInvite(
      req,
      options: _defaultCallOptions,
    );
    return response.sessionId;
  }

  Future<String> getMyInviteToken() async {
    final response = await retryReadAfterReconnect(
      operation: 'GetMyInviteToken',
      resetChannel: _client.resetChannel,
      rpc: () => _client.multiplayerService.getMyInviteToken(
        GetMyInviteTokenRequest(),
        options: _defaultCallOptions,
      ),
    );
    return response.inviteToken;
  }

  /// People the caller has trained with before (durable history), most recent first.
  Future<List<TrainingPartner>> getTrainingPartners() async {
    final response = await retryReadAfterReconnect(
      operation: 'GetTrainingPartners',
      resetChannel: _client.resetChannel,
      rpc: () => _client.multiplayerService.getTrainingPartners(
        GetTrainingPartnersRequest(),
        options: _defaultCallOptions,
      ),
    );
    return response.partners;
  }

  /// Leave the session you're in; your workout carries on, solo.
  Future<void> leaveCurrentSession() async {
    await _client.multiplayerService.leaveCurrentSession(
      LeaveCurrentSessionRequest(),
      options: _defaultCallOptions,
    );
  }

  /// Take [userId] off your friends until you train together again.
  Future<void> removeFriend(String userId) async {
    await _client.multiplayerService.removeFriend(
      RemoveFriendRequest(userId: userId),
      options: _defaultCallOptions,
    );
  }

  /// Be told, or no longer, when [userId] does [alert].
  Future<void> setFriendAlert(String userId, FriendAlert alert, bool on) async {
    await _client.multiplayerService.setFriendAlert(
      SetFriendAlertRequest(userId: userId, alert: alert, on: on),
      options: _defaultCallOptions,
    );
  }

  /// Suggest one of your workouts to a partner who lets you.
  Future<void> suggestWorkout(String userId, String templateId) async {
    await _client.multiplayerService.suggestWorkout(
      SuggestWorkoutRequest(userId: userId, templateId: templateId),
      options: _defaultCallOptions,
    );
  }

  /// Ask a known partner to train together (creates a request they must approve).
  Future<String> requestJoinPartner(String partnerUserId) async {
    final response = await _client.multiplayerService.requestJoinPartner(
      RequestJoinPartnerRequest()..partnerUserId = partnerUserId,
      options: _defaultCallOptions,
    );
    return response.requestId;
  }

  /// Approve or decline a join request. The session it makes comes down the
  /// stream. Often the first call after a notification is tapped, when the
  /// connection may have died in the background: tried again on a new one.
  Future<void> respondJoinRequest(String requestId, bool accept) =>
      retryOnceDone<void>(
        operation: 'RespondJoinRequest',
        resetChannel: _client.resetChannel,
        done: null,
        rpc: () => _client.multiplayerService.respondJoinRequest(
          RespondJoinRequestRequest()
            ..requestId = requestId
            ..accept = accept,
          options: _joinCallOptions,
        ),
      );

  /// What you just earned: by the workout [workoutId], or by [moment], which
  /// the server keeps and counts.
  Future<List<Achievement>> getAchievementsWon(
    int utcOffsetSeconds, {
    String workoutId = '',
    AppMoment moment = AppMoment.APP_MOMENT_UNSPECIFIED,
  }) async => (await _client.multiplayerService.getAchievementsWon(
    GetAchievementsWonRequest(
      workoutId: workoutId,
      moment: moment,
      utcOffsetSeconds: utcOffsetSeconds,
    ),
    options: _defaultCallOptions,
  )).achievements;

  /// Your gym bros' stats ([userIds] only, or all of them) and your own,
  /// weeks and months on this phone's clock.
  Future<GetGymBroStatsResponse> getGymBroStats(
    Iterable<String> userIds,
    int utcOffsetSeconds,
  ) => retryReadAfterReconnect(
    operation: 'GetGymBroStats',
    resetChannel: _client.resetChannel,
    rpc: () => _client.multiplayerService.getGymBroStats(
      GetGymBroStatsRequest(
        userIds: userIds,
        utcOffsetSeconds: utcOffsetSeconds,
      ),
      options: _defaultCallOptions,
    ),
  );

  /// A few words to a gym bro who is training.
  Future<void> motivate(String userId, String text) async {
    await _client.multiplayerService.motivate(
      MotivateRequest(userId: userId, text: text),
      options: _defaultCallOptions,
    );
  }

  /// Who else was in each of [sessionIds] the caller was in, in one call.
  Future<List<SessionRoster>> getSessionRosters(
    Iterable<String> sessionIds,
  ) async {
    final response = await retryReadAfterReconnect(
      operation: 'GetSessionRosters',
      resetChannel: _client.resetChannel,
      rpc: () => _client.multiplayerService.getSessionRosters(
        GetSessionRostersRequest(sessionIds: sessionIds),
        options: _defaultCallOptions,
      ),
    );
    return response.rosters;
  }
}
