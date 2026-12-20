// This is a generated file - do not edit.
//
// Generated from workout/v1/workout.proto.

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

import 'workout.pb.dart' as $0;

export 'workout.pb.dart';

/// What the server answers about workouts: reads for the web, from the
/// account the phone syncs. Every write is an Event (account.proto), made on
/// the phone by the core and synced.
@$pb.GrpcServiceName('workout.v1.WorkoutService')
class WorkoutServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  WorkoutServiceClient(super.channel, {super.options, super.interceptors});

  /// Finished workouts with their summaries (history).
  $grpc.ResponseFuture<$0.ListWorkoutSummariesResponse> listWorkoutSummaries(
    $0.ListWorkoutSummariesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listWorkoutSummaries, request, options: options);
  }

  /// Per-exercise progress series, everything precomputed.
  $grpc.ResponseFuture<$0.GetExerciseProgressResponse> getExerciseProgress(
    $0.GetExerciseProgressRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getExerciseProgress, request, options: options);
  }

  /// A finished workout's heart rate, by its id, as the server stores it:
  /// for a phone that doesn't hold it (one restored from the account whole,
  /// which leaves heart rate out), and the website.
  $grpc.ResponseFuture<$0.GetWorkoutHeartRateResponse> getWorkoutHeartRate(
    $0.GetWorkoutHeartRateRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getWorkoutHeartRate, request, options: options);
  }

  /// Which of the caller's workouts the server holds heart rate for, and
  /// then theirs in batches: a phone filling in what a restore left out.
  $grpc.ResponseFuture<$0.ListHeartRatesResponse> listHeartRates(
    $0.ListHeartRatesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listHeartRates, request, options: options);
  }

  $grpc.ResponseFuture<$0.GetHeartRatesResponse> getHeartRates(
    $0.GetHeartRatesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getHeartRates, request, options: options);
  }

  // method descriptors

  static final _$listWorkoutSummaries = $grpc.ClientMethod<
          $0.ListWorkoutSummariesRequest, $0.ListWorkoutSummariesResponse>(
      '/workout.v1.WorkoutService/ListWorkoutSummaries',
      ($0.ListWorkoutSummariesRequest value) => value.writeToBuffer(),
      $0.ListWorkoutSummariesResponse.fromBuffer);
  static final _$getExerciseProgress = $grpc.ClientMethod<
          $0.GetExerciseProgressRequest, $0.GetExerciseProgressResponse>(
      '/workout.v1.WorkoutService/GetExerciseProgress',
      ($0.GetExerciseProgressRequest value) => value.writeToBuffer(),
      $0.GetExerciseProgressResponse.fromBuffer);
  static final _$getWorkoutHeartRate = $grpc.ClientMethod<
          $0.GetWorkoutHeartRateRequest, $0.GetWorkoutHeartRateResponse>(
      '/workout.v1.WorkoutService/GetWorkoutHeartRate',
      ($0.GetWorkoutHeartRateRequest value) => value.writeToBuffer(),
      $0.GetWorkoutHeartRateResponse.fromBuffer);
  static final _$listHeartRates =
      $grpc.ClientMethod<$0.ListHeartRatesRequest, $0.ListHeartRatesResponse>(
          '/workout.v1.WorkoutService/ListHeartRates',
          ($0.ListHeartRatesRequest value) => value.writeToBuffer(),
          $0.ListHeartRatesResponse.fromBuffer);
  static final _$getHeartRates =
      $grpc.ClientMethod<$0.GetHeartRatesRequest, $0.GetHeartRatesResponse>(
          '/workout.v1.WorkoutService/GetHeartRates',
          ($0.GetHeartRatesRequest value) => value.writeToBuffer(),
          $0.GetHeartRatesResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.WorkoutService')
abstract class WorkoutServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.WorkoutService';

  WorkoutServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.ListWorkoutSummariesRequest,
            $0.ListWorkoutSummariesResponse>(
        'ListWorkoutSummaries',
        listWorkoutSummaries_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListWorkoutSummariesRequest.fromBuffer(value),
        ($0.ListWorkoutSummariesResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetExerciseProgressRequest,
            $0.GetExerciseProgressResponse>(
        'GetExerciseProgress',
        getExerciseProgress_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetExerciseProgressRequest.fromBuffer(value),
        ($0.GetExerciseProgressResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetWorkoutHeartRateRequest,
            $0.GetWorkoutHeartRateResponse>(
        'GetWorkoutHeartRate',
        getWorkoutHeartRate_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetWorkoutHeartRateRequest.fromBuffer(value),
        ($0.GetWorkoutHeartRateResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ListHeartRatesRequest,
            $0.ListHeartRatesResponse>(
        'ListHeartRates',
        listHeartRates_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListHeartRatesRequest.fromBuffer(value),
        ($0.ListHeartRatesResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.GetHeartRatesRequest, $0.GetHeartRatesResponse>(
            'GetHeartRates',
            getHeartRates_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.GetHeartRatesRequest.fromBuffer(value),
            ($0.GetHeartRatesResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.ListWorkoutSummariesResponse> listWorkoutSummaries_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListWorkoutSummariesRequest> $request) async {
    return listWorkoutSummaries($call, await $request);
  }

  $async.Future<$0.ListWorkoutSummariesResponse> listWorkoutSummaries(
      $grpc.ServiceCall call, $0.ListWorkoutSummariesRequest request);

  $async.Future<$0.GetExerciseProgressResponse> getExerciseProgress_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetExerciseProgressRequest> $request) async {
    return getExerciseProgress($call, await $request);
  }

  $async.Future<$0.GetExerciseProgressResponse> getExerciseProgress(
      $grpc.ServiceCall call, $0.GetExerciseProgressRequest request);

  $async.Future<$0.GetWorkoutHeartRateResponse> getWorkoutHeartRate_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetWorkoutHeartRateRequest> $request) async {
    return getWorkoutHeartRate($call, await $request);
  }

  $async.Future<$0.GetWorkoutHeartRateResponse> getWorkoutHeartRate(
      $grpc.ServiceCall call, $0.GetWorkoutHeartRateRequest request);

  $async.Future<$0.ListHeartRatesResponse> listHeartRates_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListHeartRatesRequest> $request) async {
    return listHeartRates($call, await $request);
  }

  $async.Future<$0.ListHeartRatesResponse> listHeartRates(
      $grpc.ServiceCall call, $0.ListHeartRatesRequest request);

  $async.Future<$0.GetHeartRatesResponse> getHeartRates_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetHeartRatesRequest> $request) async {
    return getHeartRates($call, await $request);
  }

  $async.Future<$0.GetHeartRatesResponse> getHeartRates(
      $grpc.ServiceCall call, $0.GetHeartRatesRequest request);
}

@$pb.GrpcServiceName('workout.v1.UserService')
class UserServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  UserServiceClient(super.channel, {super.options, super.interceptors});

  /// The authenticated user.
  $grpc.ResponseFuture<$0.GetUserResponse> getUser(
    $0.GetUserRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getUser, request, options: options);
  }

  /// Update the authenticated user's profile metadata.
  $grpc.ResponseFuture<$0.UpdateMyProfileResponse> updateMyProfile(
    $0.UpdateMyProfileRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$updateMyProfile, request, options: options);
  }

  /// Report a bug, with the app's recent log: kept, and sent to the owner.
  $grpc.ResponseFuture<$0.ReportBugResponse> reportBug(
    $0.ReportBugRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$reportBug, request, options: options);
  }

  /// What the authenticated user sent with ReportBug, and what came back.
  $grpc.ResponseFuture<$0.ListMyTicketsResponse> listMyTickets(
    $0.ListMyTicketsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listMyTickets, request, options: options);
  }

  /// Suggest a motivational quote, see what became of theirs, and read
  /// everyone's accepted ones (which an app keeps, and reads again at most
  /// twice a day).
  $grpc.ResponseFuture<$0.SuggestQuoteResponse> suggestQuote(
    $0.SuggestQuoteRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$suggestQuote, request, options: options);
  }

  $grpc.ResponseFuture<$0.ListMyQuotesResponse> listMyQuotes(
    $0.ListMyQuotesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listMyQuotes, request, options: options);
  }

  $grpc.ResponseFuture<$0.ListQuotesResponse> listQuotes(
    $0.ListQuotesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listQuotes, request, options: options);
  }

  /// The photo sent with one of their own.
  $grpc.ResponseFuture<$0.GetMyTicketPhotoResponse> getMyTicketPhoto(
    $0.GetMyTicketPhotoRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getMyTicketPhoto, request, options: options);
  }

  /// This phone can be sent notifications, with this token: sent on each
  /// sign-in and launch (a token can change), kept until it stops working.
  $grpc.ResponseFuture<$0.RegisterPushTokenResponse> registerPushToken(
    $0.RegisterPushTokenRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$registerPushToken, request, options: options);
  }

  /// Send this phone nothing more: signing out of it.
  $grpc.ResponseFuture<$0.UnregisterPushTokenResponse> unregisterPushToken(
    $0.UnregisterPushTokenRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$unregisterPushToken, request, options: options);
  }

  // method descriptors

  static final _$getUser =
      $grpc.ClientMethod<$0.GetUserRequest, $0.GetUserResponse>(
          '/workout.v1.UserService/GetUser',
          ($0.GetUserRequest value) => value.writeToBuffer(),
          $0.GetUserResponse.fromBuffer);
  static final _$updateMyProfile =
      $grpc.ClientMethod<$0.UpdateMyProfileRequest, $0.UpdateMyProfileResponse>(
          '/workout.v1.UserService/UpdateMyProfile',
          ($0.UpdateMyProfileRequest value) => value.writeToBuffer(),
          $0.UpdateMyProfileResponse.fromBuffer);
  static final _$reportBug =
      $grpc.ClientMethod<$0.ReportBugRequest, $0.ReportBugResponse>(
          '/workout.v1.UserService/ReportBug',
          ($0.ReportBugRequest value) => value.writeToBuffer(),
          $0.ReportBugResponse.fromBuffer);
  static final _$listMyTickets =
      $grpc.ClientMethod<$0.ListMyTicketsRequest, $0.ListMyTicketsResponse>(
          '/workout.v1.UserService/ListMyTickets',
          ($0.ListMyTicketsRequest value) => value.writeToBuffer(),
          $0.ListMyTicketsResponse.fromBuffer);
  static final _$suggestQuote =
      $grpc.ClientMethod<$0.SuggestQuoteRequest, $0.SuggestQuoteResponse>(
          '/workout.v1.UserService/SuggestQuote',
          ($0.SuggestQuoteRequest value) => value.writeToBuffer(),
          $0.SuggestQuoteResponse.fromBuffer);
  static final _$listMyQuotes =
      $grpc.ClientMethod<$0.ListMyQuotesRequest, $0.ListMyQuotesResponse>(
          '/workout.v1.UserService/ListMyQuotes',
          ($0.ListMyQuotesRequest value) => value.writeToBuffer(),
          $0.ListMyQuotesResponse.fromBuffer);
  static final _$listQuotes =
      $grpc.ClientMethod<$0.ListQuotesRequest, $0.ListQuotesResponse>(
          '/workout.v1.UserService/ListQuotes',
          ($0.ListQuotesRequest value) => value.writeToBuffer(),
          $0.ListQuotesResponse.fromBuffer);
  static final _$getMyTicketPhoto = $grpc.ClientMethod<
          $0.GetMyTicketPhotoRequest, $0.GetMyTicketPhotoResponse>(
      '/workout.v1.UserService/GetMyTicketPhoto',
      ($0.GetMyTicketPhotoRequest value) => value.writeToBuffer(),
      $0.GetMyTicketPhotoResponse.fromBuffer);
  static final _$registerPushToken = $grpc.ClientMethod<
          $0.RegisterPushTokenRequest, $0.RegisterPushTokenResponse>(
      '/workout.v1.UserService/RegisterPushToken',
      ($0.RegisterPushTokenRequest value) => value.writeToBuffer(),
      $0.RegisterPushTokenResponse.fromBuffer);
  static final _$unregisterPushToken = $grpc.ClientMethod<
          $0.UnregisterPushTokenRequest, $0.UnregisterPushTokenResponse>(
      '/workout.v1.UserService/UnregisterPushToken',
      ($0.UnregisterPushTokenRequest value) => value.writeToBuffer(),
      $0.UnregisterPushTokenResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.UserService')
abstract class UserServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.UserService';

  UserServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.GetUserRequest, $0.GetUserResponse>(
        'GetUser',
        getUser_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.GetUserRequest.fromBuffer(value),
        ($0.GetUserResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.UpdateMyProfileRequest,
            $0.UpdateMyProfileResponse>(
        'UpdateMyProfile',
        updateMyProfile_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.UpdateMyProfileRequest.fromBuffer(value),
        ($0.UpdateMyProfileResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ReportBugRequest, $0.ReportBugResponse>(
        'ReportBug',
        reportBug_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.ReportBugRequest.fromBuffer(value),
        ($0.ReportBugResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.ListMyTicketsRequest, $0.ListMyTicketsResponse>(
            'ListMyTickets',
            listMyTickets_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.ListMyTicketsRequest.fromBuffer(value),
            ($0.ListMyTicketsResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.SuggestQuoteRequest, $0.SuggestQuoteResponse>(
            'SuggestQuote',
            suggestQuote_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.SuggestQuoteRequest.fromBuffer(value),
            ($0.SuggestQuoteResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.ListMyQuotesRequest, $0.ListMyQuotesResponse>(
            'ListMyQuotes',
            listMyQuotes_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.ListMyQuotesRequest.fromBuffer(value),
            ($0.ListMyQuotesResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ListQuotesRequest, $0.ListQuotesResponse>(
        'ListQuotes',
        listQuotes_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.ListQuotesRequest.fromBuffer(value),
        ($0.ListQuotesResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetMyTicketPhotoRequest,
            $0.GetMyTicketPhotoResponse>(
        'GetMyTicketPhoto',
        getMyTicketPhoto_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetMyTicketPhotoRequest.fromBuffer(value),
        ($0.GetMyTicketPhotoResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RegisterPushTokenRequest,
            $0.RegisterPushTokenResponse>(
        'RegisterPushToken',
        registerPushToken_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.RegisterPushTokenRequest.fromBuffer(value),
        ($0.RegisterPushTokenResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.UnregisterPushTokenRequest,
            $0.UnregisterPushTokenResponse>(
        'UnregisterPushToken',
        unregisterPushToken_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.UnregisterPushTokenRequest.fromBuffer(value),
        ($0.UnregisterPushTokenResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.GetUserResponse> getUser_Pre($grpc.ServiceCall $call,
      $async.Future<$0.GetUserRequest> $request) async {
    return getUser($call, await $request);
  }

  $async.Future<$0.GetUserResponse> getUser(
      $grpc.ServiceCall call, $0.GetUserRequest request);

  $async.Future<$0.UpdateMyProfileResponse> updateMyProfile_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.UpdateMyProfileRequest> $request) async {
    return updateMyProfile($call, await $request);
  }

  $async.Future<$0.UpdateMyProfileResponse> updateMyProfile(
      $grpc.ServiceCall call, $0.UpdateMyProfileRequest request);

  $async.Future<$0.ReportBugResponse> reportBug_Pre($grpc.ServiceCall $call,
      $async.Future<$0.ReportBugRequest> $request) async {
    return reportBug($call, await $request);
  }

  $async.Future<$0.ReportBugResponse> reportBug(
      $grpc.ServiceCall call, $0.ReportBugRequest request);

  $async.Future<$0.ListMyTicketsResponse> listMyTickets_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListMyTicketsRequest> $request) async {
    return listMyTickets($call, await $request);
  }

  $async.Future<$0.ListMyTicketsResponse> listMyTickets(
      $grpc.ServiceCall call, $0.ListMyTicketsRequest request);

  $async.Future<$0.SuggestQuoteResponse> suggestQuote_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.SuggestQuoteRequest> $request) async {
    return suggestQuote($call, await $request);
  }

  $async.Future<$0.SuggestQuoteResponse> suggestQuote(
      $grpc.ServiceCall call, $0.SuggestQuoteRequest request);

  $async.Future<$0.ListMyQuotesResponse> listMyQuotes_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListMyQuotesRequest> $request) async {
    return listMyQuotes($call, await $request);
  }

  $async.Future<$0.ListMyQuotesResponse> listMyQuotes(
      $grpc.ServiceCall call, $0.ListMyQuotesRequest request);

  $async.Future<$0.ListQuotesResponse> listQuotes_Pre($grpc.ServiceCall $call,
      $async.Future<$0.ListQuotesRequest> $request) async {
    return listQuotes($call, await $request);
  }

  $async.Future<$0.ListQuotesResponse> listQuotes(
      $grpc.ServiceCall call, $0.ListQuotesRequest request);

  $async.Future<$0.GetMyTicketPhotoResponse> getMyTicketPhoto_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetMyTicketPhotoRequest> $request) async {
    return getMyTicketPhoto($call, await $request);
  }

  $async.Future<$0.GetMyTicketPhotoResponse> getMyTicketPhoto(
      $grpc.ServiceCall call, $0.GetMyTicketPhotoRequest request);

  $async.Future<$0.RegisterPushTokenResponse> registerPushToken_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RegisterPushTokenRequest> $request) async {
    return registerPushToken($call, await $request);
  }

  $async.Future<$0.RegisterPushTokenResponse> registerPushToken(
      $grpc.ServiceCall call, $0.RegisterPushTokenRequest request);

  $async.Future<$0.UnregisterPushTokenResponse> unregisterPushToken_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.UnregisterPushTokenRequest> $request) async {
    return unregisterPushToken($call, await $request);
  }

  $async.Future<$0.UnregisterPushTokenResponse> unregisterPushToken(
      $grpc.ServiceCall call, $0.UnregisterPushTokenRequest request);
}
