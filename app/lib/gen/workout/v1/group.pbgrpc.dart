// This is a generated file - do not edit.
//
// Generated from workout/v1/group.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:async' as $async;
import 'dart:core' as $core;

import 'package:grpc/service_api.dart' as $grpc;
import 'package:protobuf/protobuf.dart' as $pb;

import 'group.pb.dart' as $0;

export 'group.pb.dart';

@$pb.GrpcServiceName('workout.v1.MultiplayerService')
class MultiplayerServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  MultiplayerServiceClient(super.channel, {super.options, super.interceptors});

  /// Join the group identified by an opaque per-user invite token (the value encoded in
  /// the target user's QR code). Resolves the token to the target user, then places both
  /// the caller and target into the same session (reusing the target's current session if
  /// present, otherwise creating a new one). Overwrites the caller's current session.
  $grpc.ResponseFuture<$0.JoinViaInviteResponse> joinViaInvite(
    $0.JoinViaInviteRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$joinViaInvite, request, options: options);
  }

  /// Fetch the caller's invite token so the client can render it into a QR code. If the
  /// caller has none yet, one is generated.
  $grpc.ResponseFuture<$0.GetMyInviteTokenResponse> getMyInviteToken(
    $0.GetMyInviteTokenRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getMyInviteToken, request, options: options);
  }

  /// Leave the caller's current session: out of it, and off show to the
  /// others, at once. The Sync stream (account.proto) carries the session
  /// itself: who is in it, and where each is up to.
  $grpc.ResponseFuture<$0.LeaveCurrentSessionResponse> leaveCurrentSession(
    $0.LeaveCurrentSessionRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$leaveCurrentSession, request, options: options);
  }

  /// Who else was in each of the given past sessions, in one call: History
  /// and a past workout's summary ("who did I train with").
  $grpc.ResponseFuture<$0.GetSessionRostersResponse> getSessionRosters(
    $0.GetSessionRostersRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getSessionRosters, request, options: options);
  }

  /// The caller's friends (made by training together, until either removes
  /// the other), most-recent first, with their sessions together from the
  /// durable session_members roster.
  $grpc.ResponseFuture<$0.GetTrainingPartnersResponse> getTrainingPartners(
    $0.GetTrainingPartnersRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getTrainingPartners, request, options: options);
  }

  /// Ask a partner the caller has trained with before to train together, without
  /// needing their QR again. Creates a pending request the partner must approve
  /// (see RespondJoinRequest). Gated on a prior pairing.
  $grpc.ResponseFuture<$0.RequestJoinPartnerResponse> requestJoinPartner(
    $0.RequestJoinPartnerRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$requestJoinPartner, request, options: options);
  }

  /// The caller's incoming (pending) join requests, read on demand. The Sync
  /// stream (account.proto) pushes the same list whenever it changes.
  $grpc.ResponseFuture<$0.GetJoinRequestsResponse> getJoinRequests(
    $0.GetJoinRequestsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getJoinRequests, request, options: options);
  }

  /// Approve or decline an incoming join request. On approve, the responder joins the
  /// requester's current session, or a fresh one if the requester has none.
  $grpc.ResponseFuture<$0.RespondJoinRequestResponse> respondJoinRequest(
    $0.RespondJoinRequestRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$respondJoinRequest, request, options: options);
  }

  /// Suggest one of the caller's workouts to a friend: it arrives in the
  /// friend's account as a suggestion they accept or decline.
  $grpc.ResponseFuture<$0.SuggestWorkoutResponse> suggestWorkout(
    $0.SuggestWorkoutRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$suggestWorkout, request, options: options);
  }

  /// Be told, or no longer, when a training partner does something: a
  /// notification on the caller's phones. Only someone the caller has
  /// trained with.
  $grpc.ResponseFuture<$0.SetFriendAlertResponse> setFriendAlert(
    $0.SetFriendAlertRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$setFriendAlert, request, options: options);
  }

  /// End a friendship, for both: neither is on the other's friends, sees
  /// the other's training, sends them changes or is told of them (what
  /// either sent the other that still waits is withdrawn), until the two
  /// train together again.
  $grpc.ResponseFuture<$0.RemoveFriendResponse> removeFriend(
    $0.RemoveFriendRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$removeFriend, request, options: options);
  }

  /// The caller's gym bros as their pages and the leaderboard show them, and
  /// the caller as well: streaks, days trained and how much huger each has
  /// got; for one asked for by id, all their page shows as well.
  /// Worked out when asked (schlift_core::gym_stats), only for the caller's
  /// gym bros, from the accounts friends may read already.
  $grpc.ResponseFuture<$0.GetGymBroStatsResponse> getGymBroStats(
    $0.GetGymBroStatsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getGymBroStats, request, options: options);
  }

  /// A few words to a gym bro who is training right now: down their Sync
  /// stream (account.proto) if it is open, and as a notification. Not kept
  /// anywhere. One every five minutes from one person to another.
  $grpc.ResponseFuture<$0.MotivateResponse> motivate(
    $0.MotivateRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$motivate, request, options: options);
  }

  /// What the caller just earned, by a workout or by something they did in
  /// the app outside one. The phone's core answers the same call for a
  /// workout, without what only the server knows (who else was there).
  $grpc.ResponseFuture<$0.GetAchievementsWonResponse> getAchievementsWon(
    $0.GetAchievementsWonRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getAchievementsWon, request, options: options);
  }

  // method descriptors

  static final _$joinViaInvite =
      $grpc.ClientMethod<$0.JoinViaInviteRequest, $0.JoinViaInviteResponse>(
          '/workout.v1.MultiplayerService/JoinViaInvite',
          ($0.JoinViaInviteRequest value) => value.writeToBuffer(),
          $0.JoinViaInviteResponse.fromBuffer);
  static final _$getMyInviteToken = $grpc.ClientMethod<
          $0.GetMyInviteTokenRequest, $0.GetMyInviteTokenResponse>(
      '/workout.v1.MultiplayerService/GetMyInviteToken',
      ($0.GetMyInviteTokenRequest value) => value.writeToBuffer(),
      $0.GetMyInviteTokenResponse.fromBuffer);
  static final _$leaveCurrentSession = $grpc.ClientMethod<
          $0.LeaveCurrentSessionRequest, $0.LeaveCurrentSessionResponse>(
      '/workout.v1.MultiplayerService/LeaveCurrentSession',
      ($0.LeaveCurrentSessionRequest value) => value.writeToBuffer(),
      $0.LeaveCurrentSessionResponse.fromBuffer);
  static final _$getSessionRosters = $grpc.ClientMethod<
          $0.GetSessionRostersRequest, $0.GetSessionRostersResponse>(
      '/workout.v1.MultiplayerService/GetSessionRosters',
      ($0.GetSessionRostersRequest value) => value.writeToBuffer(),
      $0.GetSessionRostersResponse.fromBuffer);
  static final _$getTrainingPartners = $grpc.ClientMethod<
          $0.GetTrainingPartnersRequest, $0.GetTrainingPartnersResponse>(
      '/workout.v1.MultiplayerService/GetTrainingPartners',
      ($0.GetTrainingPartnersRequest value) => value.writeToBuffer(),
      $0.GetTrainingPartnersResponse.fromBuffer);
  static final _$requestJoinPartner = $grpc.ClientMethod<
          $0.RequestJoinPartnerRequest, $0.RequestJoinPartnerResponse>(
      '/workout.v1.MultiplayerService/RequestJoinPartner',
      ($0.RequestJoinPartnerRequest value) => value.writeToBuffer(),
      $0.RequestJoinPartnerResponse.fromBuffer);
  static final _$getJoinRequests =
      $grpc.ClientMethod<$0.GetJoinRequestsRequest, $0.GetJoinRequestsResponse>(
          '/workout.v1.MultiplayerService/GetJoinRequests',
          ($0.GetJoinRequestsRequest value) => value.writeToBuffer(),
          $0.GetJoinRequestsResponse.fromBuffer);
  static final _$respondJoinRequest = $grpc.ClientMethod<
          $0.RespondJoinRequestRequest, $0.RespondJoinRequestResponse>(
      '/workout.v1.MultiplayerService/RespondJoinRequest',
      ($0.RespondJoinRequestRequest value) => value.writeToBuffer(),
      $0.RespondJoinRequestResponse.fromBuffer);
  static final _$suggestWorkout =
      $grpc.ClientMethod<$0.SuggestWorkoutRequest, $0.SuggestWorkoutResponse>(
          '/workout.v1.MultiplayerService/SuggestWorkout',
          ($0.SuggestWorkoutRequest value) => value.writeToBuffer(),
          $0.SuggestWorkoutResponse.fromBuffer);
  static final _$setFriendAlert =
      $grpc.ClientMethod<$0.SetFriendAlertRequest, $0.SetFriendAlertResponse>(
          '/workout.v1.MultiplayerService/SetFriendAlert',
          ($0.SetFriendAlertRequest value) => value.writeToBuffer(),
          $0.SetFriendAlertResponse.fromBuffer);
  static final _$removeFriend =
      $grpc.ClientMethod<$0.RemoveFriendRequest, $0.RemoveFriendResponse>(
          '/workout.v1.MultiplayerService/RemoveFriend',
          ($0.RemoveFriendRequest value) => value.writeToBuffer(),
          $0.RemoveFriendResponse.fromBuffer);
  static final _$getGymBroStats =
      $grpc.ClientMethod<$0.GetGymBroStatsRequest, $0.GetGymBroStatsResponse>(
          '/workout.v1.MultiplayerService/GetGymBroStats',
          ($0.GetGymBroStatsRequest value) => value.writeToBuffer(),
          $0.GetGymBroStatsResponse.fromBuffer);
  static final _$motivate =
      $grpc.ClientMethod<$0.MotivateRequest, $0.MotivateResponse>(
          '/workout.v1.MultiplayerService/Motivate',
          ($0.MotivateRequest value) => value.writeToBuffer(),
          $0.MotivateResponse.fromBuffer);
  static final _$getAchievementsWon = $grpc.ClientMethod<
          $0.GetAchievementsWonRequest, $0.GetAchievementsWonResponse>(
      '/workout.v1.MultiplayerService/GetAchievementsWon',
      ($0.GetAchievementsWonRequest value) => value.writeToBuffer(),
      $0.GetAchievementsWonResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.MultiplayerService')
abstract class MultiplayerServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.MultiplayerService';

  MultiplayerServiceBase() {
    $addMethod(
        $grpc.ServiceMethod<$0.JoinViaInviteRequest, $0.JoinViaInviteResponse>(
            'JoinViaInvite',
            joinViaInvite_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.JoinViaInviteRequest.fromBuffer(value),
            ($0.JoinViaInviteResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetMyInviteTokenRequest,
            $0.GetMyInviteTokenResponse>(
        'GetMyInviteToken',
        getMyInviteToken_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetMyInviteTokenRequest.fromBuffer(value),
        ($0.GetMyInviteTokenResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.LeaveCurrentSessionRequest,
            $0.LeaveCurrentSessionResponse>(
        'LeaveCurrentSession',
        leaveCurrentSession_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.LeaveCurrentSessionRequest.fromBuffer(value),
        ($0.LeaveCurrentSessionResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetSessionRostersRequest,
            $0.GetSessionRostersResponse>(
        'GetSessionRosters',
        getSessionRosters_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetSessionRostersRequest.fromBuffer(value),
        ($0.GetSessionRostersResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetTrainingPartnersRequest,
            $0.GetTrainingPartnersResponse>(
        'GetTrainingPartners',
        getTrainingPartners_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetTrainingPartnersRequest.fromBuffer(value),
        ($0.GetTrainingPartnersResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RequestJoinPartnerRequest,
            $0.RequestJoinPartnerResponse>(
        'RequestJoinPartner',
        requestJoinPartner_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.RequestJoinPartnerRequest.fromBuffer(value),
        ($0.RequestJoinPartnerResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetJoinRequestsRequest,
            $0.GetJoinRequestsResponse>(
        'GetJoinRequests',
        getJoinRequests_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetJoinRequestsRequest.fromBuffer(value),
        ($0.GetJoinRequestsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RespondJoinRequestRequest,
            $0.RespondJoinRequestResponse>(
        'RespondJoinRequest',
        respondJoinRequest_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.RespondJoinRequestRequest.fromBuffer(value),
        ($0.RespondJoinRequestResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SuggestWorkoutRequest,
            $0.SuggestWorkoutResponse>(
        'SuggestWorkout',
        suggestWorkout_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.SuggestWorkoutRequest.fromBuffer(value),
        ($0.SuggestWorkoutResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SetFriendAlertRequest,
            $0.SetFriendAlertResponse>(
        'SetFriendAlert',
        setFriendAlert_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.SetFriendAlertRequest.fromBuffer(value),
        ($0.SetFriendAlertResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.RemoveFriendRequest, $0.RemoveFriendResponse>(
            'RemoveFriend',
            removeFriend_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.RemoveFriendRequest.fromBuffer(value),
            ($0.RemoveFriendResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetGymBroStatsRequest,
            $0.GetGymBroStatsResponse>(
        'GetGymBroStats',
        getGymBroStats_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetGymBroStatsRequest.fromBuffer(value),
        ($0.GetGymBroStatsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MotivateRequest, $0.MotivateResponse>(
        'Motivate',
        motivate_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MotivateRequest.fromBuffer(value),
        ($0.MotivateResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetAchievementsWonRequest,
            $0.GetAchievementsWonResponse>(
        'GetAchievementsWon',
        getAchievementsWon_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetAchievementsWonRequest.fromBuffer(value),
        ($0.GetAchievementsWonResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.JoinViaInviteResponse> joinViaInvite_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.JoinViaInviteRequest> $request) async {
    return joinViaInvite($call, await $request);
  }

  $async.Future<$0.JoinViaInviteResponse> joinViaInvite(
      $grpc.ServiceCall call, $0.JoinViaInviteRequest request);

  $async.Future<$0.GetMyInviteTokenResponse> getMyInviteToken_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetMyInviteTokenRequest> $request) async {
    return getMyInviteToken($call, await $request);
  }

  $async.Future<$0.GetMyInviteTokenResponse> getMyInviteToken(
      $grpc.ServiceCall call, $0.GetMyInviteTokenRequest request);

  $async.Future<$0.LeaveCurrentSessionResponse> leaveCurrentSession_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.LeaveCurrentSessionRequest> $request) async {
    return leaveCurrentSession($call, await $request);
  }

  $async.Future<$0.LeaveCurrentSessionResponse> leaveCurrentSession(
      $grpc.ServiceCall call, $0.LeaveCurrentSessionRequest request);

  $async.Future<$0.GetSessionRostersResponse> getSessionRosters_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetSessionRostersRequest> $request) async {
    return getSessionRosters($call, await $request);
  }

  $async.Future<$0.GetSessionRostersResponse> getSessionRosters(
      $grpc.ServiceCall call, $0.GetSessionRostersRequest request);

  $async.Future<$0.GetTrainingPartnersResponse> getTrainingPartners_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetTrainingPartnersRequest> $request) async {
    return getTrainingPartners($call, await $request);
  }

  $async.Future<$0.GetTrainingPartnersResponse> getTrainingPartners(
      $grpc.ServiceCall call, $0.GetTrainingPartnersRequest request);

  $async.Future<$0.RequestJoinPartnerResponse> requestJoinPartner_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RequestJoinPartnerRequest> $request) async {
    return requestJoinPartner($call, await $request);
  }

  $async.Future<$0.RequestJoinPartnerResponse> requestJoinPartner(
      $grpc.ServiceCall call, $0.RequestJoinPartnerRequest request);

  $async.Future<$0.GetJoinRequestsResponse> getJoinRequests_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetJoinRequestsRequest> $request) async {
    return getJoinRequests($call, await $request);
  }

  $async.Future<$0.GetJoinRequestsResponse> getJoinRequests(
      $grpc.ServiceCall call, $0.GetJoinRequestsRequest request);

  $async.Future<$0.RespondJoinRequestResponse> respondJoinRequest_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RespondJoinRequestRequest> $request) async {
    return respondJoinRequest($call, await $request);
  }

  $async.Future<$0.RespondJoinRequestResponse> respondJoinRequest(
      $grpc.ServiceCall call, $0.RespondJoinRequestRequest request);

  $async.Future<$0.SuggestWorkoutResponse> suggestWorkout_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.SuggestWorkoutRequest> $request) async {
    return suggestWorkout($call, await $request);
  }

  $async.Future<$0.SuggestWorkoutResponse> suggestWorkout(
      $grpc.ServiceCall call, $0.SuggestWorkoutRequest request);

  $async.Future<$0.SetFriendAlertResponse> setFriendAlert_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.SetFriendAlertRequest> $request) async {
    return setFriendAlert($call, await $request);
  }

  $async.Future<$0.SetFriendAlertResponse> setFriendAlert(
      $grpc.ServiceCall call, $0.SetFriendAlertRequest request);

  $async.Future<$0.RemoveFriendResponse> removeFriend_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RemoveFriendRequest> $request) async {
    return removeFriend($call, await $request);
  }

  $async.Future<$0.RemoveFriendResponse> removeFriend(
      $grpc.ServiceCall call, $0.RemoveFriendRequest request);

  $async.Future<$0.GetGymBroStatsResponse> getGymBroStats_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetGymBroStatsRequest> $request) async {
    return getGymBroStats($call, await $request);
  }

  $async.Future<$0.GetGymBroStatsResponse> getGymBroStats(
      $grpc.ServiceCall call, $0.GetGymBroStatsRequest request);

  $async.Future<$0.MotivateResponse> motivate_Pre($grpc.ServiceCall $call,
      $async.Future<$0.MotivateRequest> $request) async {
    return motivate($call, await $request);
  }

  $async.Future<$0.MotivateResponse> motivate(
      $grpc.ServiceCall call, $0.MotivateRequest request);

  $async.Future<$0.GetAchievementsWonResponse> getAchievementsWon_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetAchievementsWonRequest> $request) async {
    return getAchievementsWon($call, await $request);
  }

  $async.Future<$0.GetAchievementsWonResponse> getAchievementsWon(
      $grpc.ServiceCall call, $0.GetAchievementsWonRequest request);
}
