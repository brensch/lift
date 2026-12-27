// This is a generated file - do not edit.
//
// Generated from workout/v1/analytics.proto.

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

import 'analytics.pb.dart' as $0;

export 'analytics.pb.dart';

@$pb.GrpcServiceName('workout.v1.AnalyticsService')
class AnalyticsServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  AnalyticsServiceClient(super.channel, {super.options, super.interceptors});

  /// Batched upload from the app's page tracker. Authenticated like every
  /// other write: views seen before login are held on-device until a session
  /// exists.
  $grpc.ResponseFuture<$0.RecordPageViewsResponse> recordPageViews(
    $0.RecordPageViewsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$recordPageViews, request, options: options);
  }

  /// What went wrong in the app since it last said, sent the same way.
  $grpc.ResponseFuture<$0.RecordFailuresResponse> recordFailures(
    $0.RecordFailuresRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$recordFailures, request, options: options);
  }

  // method descriptors

  static final _$recordPageViews =
      $grpc.ClientMethod<$0.RecordPageViewsRequest, $0.RecordPageViewsResponse>(
          '/workout.v1.AnalyticsService/RecordPageViews',
          ($0.RecordPageViewsRequest value) => value.writeToBuffer(),
          $0.RecordPageViewsResponse.fromBuffer);
  static final _$recordFailures =
      $grpc.ClientMethod<$0.RecordFailuresRequest, $0.RecordFailuresResponse>(
          '/workout.v1.AnalyticsService/RecordFailures',
          ($0.RecordFailuresRequest value) => value.writeToBuffer(),
          $0.RecordFailuresResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.AnalyticsService')
abstract class AnalyticsServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.AnalyticsService';

  AnalyticsServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.RecordPageViewsRequest,
            $0.RecordPageViewsResponse>(
        'RecordPageViews',
        recordPageViews_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.RecordPageViewsRequest.fromBuffer(value),
        ($0.RecordPageViewsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RecordFailuresRequest,
            $0.RecordFailuresResponse>(
        'RecordFailures',
        recordFailures_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.RecordFailuresRequest.fromBuffer(value),
        ($0.RecordFailuresResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.RecordPageViewsResponse> recordPageViews_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RecordPageViewsRequest> $request) async {
    return recordPageViews($call, await $request);
  }

  $async.Future<$0.RecordPageViewsResponse> recordPageViews(
      $grpc.ServiceCall call, $0.RecordPageViewsRequest request);

  $async.Future<$0.RecordFailuresResponse> recordFailures_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.RecordFailuresRequest> $request) async {
    return recordFailures($call, await $request);
  }

  $async.Future<$0.RecordFailuresResponse> recordFailures(
      $grpc.ServiceCall call, $0.RecordFailuresRequest request);
}

@$pb.GrpcServiceName('workout.v1.AdminService')
class AdminServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  AdminServiceClient(super.channel, {super.options, super.interceptors});

  /// Whether the caller is an admin. Lets the website decide whether to show
  /// the stats link; the real gate is on GetStats.
  $grpc.ResponseFuture<$0.GetAdminStatusResponse> getAdminStatus(
    $0.GetAdminStatusRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getAdminStatus, request, options: options);
  }

  /// Admin only: PERMISSION_DENIED for everyone else.
  $grpc.ResponseFuture<$0.GetStatsResponse> getStats(
    $0.GetStatsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getStats, request, options: options);
  }

  /// Admin only. Everyone's accounts and finished workouts, folded from their
  /// events for this answer and not kept.
  $grpc.ResponseFuture<$0.GetTrainingStatsResponse> getTrainingStats(
    $0.GetTrainingStatsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getTrainingStats, request, options: options);
  }

  /// Admin only.
  $grpc.ResponseFuture<$0.ListRecoveriesResponse> listRecoveries(
    $0.ListRecoveriesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listRecoveries, request, options: options);
  }

  /// The waiting request a code belongs to, and the account it asks for: what
  /// the admin reads before approving. NOT_FOUND for a code nothing waits under.
  $grpc.ResponseFuture<$0.GetRecoveryResponse> getRecovery(
    $0.GetRecoveryRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getRecovery, request, options: options);
  }

  $grpc.ResponseFuture<$0.DecideRecoveryResponse> decideRecovery(
    $0.DecideRecoveryRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$decideRecovery, request, options: options);
  }

  /// Admin only. What assistants said about the MCP tools (send_feedback),
  /// newest first.
  $grpc.ResponseFuture<$0.ListAssistantFeedbackResponse> listAssistantFeedback(
    $0.ListAssistantFeedbackRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listAssistantFeedback, request, options: options);
  }

  /// Admin only. Who uses the MCP tools, which, and how it went.
  $grpc.ResponseFuture<$0.GetAssistantStatsResponse> getAssistantStats(
    $0.GetAssistantStatsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getAssistantStats, request, options: options);
  }

  /// Admin only. What fails in the app, by version, and what the app's log
  /// said of one of them.
  $grpc.ResponseFuture<$0.GetFailuresResponse> getFailures(
    $0.GetFailuresRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getFailures, request, options: options);
  }

  $grpc.ResponseFuture<$0.GetFailureLogsResponse> getFailureLogs(
    $0.GetFailureLogsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getFailureLogs, request, options: options);
  }

  /// Admin only. The motivational quotes people suggested, and whether each
  /// is given to everyone. Either can be decided again. Whoever suggested it
  /// is sent a notification.
  $grpc.ResponseFuture<$0.ListSuggestedQuotesResponse> listSuggestedQuotes(
    $0.ListSuggestedQuotesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listSuggestedQuotes, request, options: options);
  }

  $grpc.ResponseFuture<$0.DecideQuoteResponse> decideQuote(
    $0.DecideQuoteRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$decideQuote, request, options: options);
  }

  /// Admin only. The bugs and feature requests people sent.
  $grpc.ResponseFuture<$0.ListTicketsResponse> listTickets(
    $0.ListTicketsRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listTickets, request, options: options);
  }

  $grpc.ResponseFuture<$0.GetTicketFilesResponse> getTicketFiles(
    $0.GetTicketFilesRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getTicketFiles, request, options: options);
  }

  /// Say something on a ticket, close it or open it again. Whoever sent it
  /// is sent a notification, unless nothing was said and it wasn't closed.
  $grpc.ResponseFuture<$0.AnswerTicketResponse> answerTicket(
    $0.AnswerTicketRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$answerTicket, request, options: options);
  }

  // method descriptors

  static final _$getAdminStatus =
      $grpc.ClientMethod<$0.GetAdminStatusRequest, $0.GetAdminStatusResponse>(
          '/workout.v1.AdminService/GetAdminStatus',
          ($0.GetAdminStatusRequest value) => value.writeToBuffer(),
          $0.GetAdminStatusResponse.fromBuffer);
  static final _$getStats =
      $grpc.ClientMethod<$0.GetStatsRequest, $0.GetStatsResponse>(
          '/workout.v1.AdminService/GetStats',
          ($0.GetStatsRequest value) => value.writeToBuffer(),
          $0.GetStatsResponse.fromBuffer);
  static final _$getTrainingStats = $grpc.ClientMethod<
          $0.GetTrainingStatsRequest, $0.GetTrainingStatsResponse>(
      '/workout.v1.AdminService/GetTrainingStats',
      ($0.GetTrainingStatsRequest value) => value.writeToBuffer(),
      $0.GetTrainingStatsResponse.fromBuffer);
  static final _$listRecoveries =
      $grpc.ClientMethod<$0.ListRecoveriesRequest, $0.ListRecoveriesResponse>(
          '/workout.v1.AdminService/ListRecoveries',
          ($0.ListRecoveriesRequest value) => value.writeToBuffer(),
          $0.ListRecoveriesResponse.fromBuffer);
  static final _$getRecovery =
      $grpc.ClientMethod<$0.GetRecoveryRequest, $0.GetRecoveryResponse>(
          '/workout.v1.AdminService/GetRecovery',
          ($0.GetRecoveryRequest value) => value.writeToBuffer(),
          $0.GetRecoveryResponse.fromBuffer);
  static final _$decideRecovery =
      $grpc.ClientMethod<$0.DecideRecoveryRequest, $0.DecideRecoveryResponse>(
          '/workout.v1.AdminService/DecideRecovery',
          ($0.DecideRecoveryRequest value) => value.writeToBuffer(),
          $0.DecideRecoveryResponse.fromBuffer);
  static final _$listAssistantFeedback = $grpc.ClientMethod<
          $0.ListAssistantFeedbackRequest, $0.ListAssistantFeedbackResponse>(
      '/workout.v1.AdminService/ListAssistantFeedback',
      ($0.ListAssistantFeedbackRequest value) => value.writeToBuffer(),
      $0.ListAssistantFeedbackResponse.fromBuffer);
  static final _$getAssistantStats = $grpc.ClientMethod<
          $0.GetAssistantStatsRequest, $0.GetAssistantStatsResponse>(
      '/workout.v1.AdminService/GetAssistantStats',
      ($0.GetAssistantStatsRequest value) => value.writeToBuffer(),
      $0.GetAssistantStatsResponse.fromBuffer);
  static final _$getFailures =
      $grpc.ClientMethod<$0.GetFailuresRequest, $0.GetFailuresResponse>(
          '/workout.v1.AdminService/GetFailures',
          ($0.GetFailuresRequest value) => value.writeToBuffer(),
          $0.GetFailuresResponse.fromBuffer);
  static final _$getFailureLogs =
      $grpc.ClientMethod<$0.GetFailureLogsRequest, $0.GetFailureLogsResponse>(
          '/workout.v1.AdminService/GetFailureLogs',
          ($0.GetFailureLogsRequest value) => value.writeToBuffer(),
          $0.GetFailureLogsResponse.fromBuffer);
  static final _$listSuggestedQuotes = $grpc.ClientMethod<
          $0.ListSuggestedQuotesRequest, $0.ListSuggestedQuotesResponse>(
      '/workout.v1.AdminService/ListSuggestedQuotes',
      ($0.ListSuggestedQuotesRequest value) => value.writeToBuffer(),
      $0.ListSuggestedQuotesResponse.fromBuffer);
  static final _$decideQuote =
      $grpc.ClientMethod<$0.DecideQuoteRequest, $0.DecideQuoteResponse>(
          '/workout.v1.AdminService/DecideQuote',
          ($0.DecideQuoteRequest value) => value.writeToBuffer(),
          $0.DecideQuoteResponse.fromBuffer);
  static final _$listTickets =
      $grpc.ClientMethod<$0.ListTicketsRequest, $0.ListTicketsResponse>(
          '/workout.v1.AdminService/ListTickets',
          ($0.ListTicketsRequest value) => value.writeToBuffer(),
          $0.ListTicketsResponse.fromBuffer);
  static final _$getTicketFiles =
      $grpc.ClientMethod<$0.GetTicketFilesRequest, $0.GetTicketFilesResponse>(
          '/workout.v1.AdminService/GetTicketFiles',
          ($0.GetTicketFilesRequest value) => value.writeToBuffer(),
          $0.GetTicketFilesResponse.fromBuffer);
  static final _$answerTicket =
      $grpc.ClientMethod<$0.AnswerTicketRequest, $0.AnswerTicketResponse>(
          '/workout.v1.AdminService/AnswerTicket',
          ($0.AnswerTicketRequest value) => value.writeToBuffer(),
          $0.AnswerTicketResponse.fromBuffer);
}

@$pb.GrpcServiceName('workout.v1.AdminService')
abstract class AdminServiceBase extends $grpc.Service {
  $core.String get $name => 'workout.v1.AdminService';

  AdminServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.GetAdminStatusRequest,
            $0.GetAdminStatusResponse>(
        'GetAdminStatus',
        getAdminStatus_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetAdminStatusRequest.fromBuffer(value),
        ($0.GetAdminStatusResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetStatsRequest, $0.GetStatsResponse>(
        'GetStats',
        getStats_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.GetStatsRequest.fromBuffer(value),
        ($0.GetStatsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetTrainingStatsRequest,
            $0.GetTrainingStatsResponse>(
        'GetTrainingStats',
        getTrainingStats_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetTrainingStatsRequest.fromBuffer(value),
        ($0.GetTrainingStatsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ListRecoveriesRequest,
            $0.ListRecoveriesResponse>(
        'ListRecoveries',
        listRecoveries_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListRecoveriesRequest.fromBuffer(value),
        ($0.ListRecoveriesResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.GetRecoveryRequest, $0.GetRecoveryResponse>(
            'GetRecovery',
            getRecovery_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.GetRecoveryRequest.fromBuffer(value),
            ($0.GetRecoveryResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.DecideRecoveryRequest,
            $0.DecideRecoveryResponse>(
        'DecideRecovery',
        decideRecovery_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.DecideRecoveryRequest.fromBuffer(value),
        ($0.DecideRecoveryResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ListAssistantFeedbackRequest,
            $0.ListAssistantFeedbackResponse>(
        'ListAssistantFeedback',
        listAssistantFeedback_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListAssistantFeedbackRequest.fromBuffer(value),
        ($0.ListAssistantFeedbackResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetAssistantStatsRequest,
            $0.GetAssistantStatsResponse>(
        'GetAssistantStats',
        getAssistantStats_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetAssistantStatsRequest.fromBuffer(value),
        ($0.GetAssistantStatsResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.GetFailuresRequest, $0.GetFailuresResponse>(
            'GetFailures',
            getFailures_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.GetFailuresRequest.fromBuffer(value),
            ($0.GetFailuresResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetFailureLogsRequest,
            $0.GetFailureLogsResponse>(
        'GetFailureLogs',
        getFailureLogs_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetFailureLogsRequest.fromBuffer(value),
        ($0.GetFailureLogsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.ListSuggestedQuotesRequest,
            $0.ListSuggestedQuotesResponse>(
        'ListSuggestedQuotes',
        listSuggestedQuotes_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.ListSuggestedQuotesRequest.fromBuffer(value),
        ($0.ListSuggestedQuotesResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.DecideQuoteRequest, $0.DecideQuoteResponse>(
            'DecideQuote',
            decideQuote_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.DecideQuoteRequest.fromBuffer(value),
            ($0.DecideQuoteResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.ListTicketsRequest, $0.ListTicketsResponse>(
            'ListTickets',
            listTickets_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.ListTicketsRequest.fromBuffer(value),
            ($0.ListTicketsResponse value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GetTicketFilesRequest,
            $0.GetTicketFilesResponse>(
        'GetTicketFiles',
        getTicketFiles_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.GetTicketFilesRequest.fromBuffer(value),
        ($0.GetTicketFilesResponse value) => value.writeToBuffer()));
    $addMethod(
        $grpc.ServiceMethod<$0.AnswerTicketRequest, $0.AnswerTicketResponse>(
            'AnswerTicket',
            answerTicket_Pre,
            false,
            false,
            ($core.List<$core.int> value) =>
                $0.AnswerTicketRequest.fromBuffer(value),
            ($0.AnswerTicketResponse value) => value.writeToBuffer()));
  }

  $async.Future<$0.GetAdminStatusResponse> getAdminStatus_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetAdminStatusRequest> $request) async {
    return getAdminStatus($call, await $request);
  }

  $async.Future<$0.GetAdminStatusResponse> getAdminStatus(
      $grpc.ServiceCall call, $0.GetAdminStatusRequest request);

  $async.Future<$0.GetStatsResponse> getStats_Pre($grpc.ServiceCall $call,
      $async.Future<$0.GetStatsRequest> $request) async {
    return getStats($call, await $request);
  }

  $async.Future<$0.GetStatsResponse> getStats(
      $grpc.ServiceCall call, $0.GetStatsRequest request);

  $async.Future<$0.GetTrainingStatsResponse> getTrainingStats_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetTrainingStatsRequest> $request) async {
    return getTrainingStats($call, await $request);
  }

  $async.Future<$0.GetTrainingStatsResponse> getTrainingStats(
      $grpc.ServiceCall call, $0.GetTrainingStatsRequest request);

  $async.Future<$0.ListRecoveriesResponse> listRecoveries_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListRecoveriesRequest> $request) async {
    return listRecoveries($call, await $request);
  }

  $async.Future<$0.ListRecoveriesResponse> listRecoveries(
      $grpc.ServiceCall call, $0.ListRecoveriesRequest request);

  $async.Future<$0.GetRecoveryResponse> getRecovery_Pre($grpc.ServiceCall $call,
      $async.Future<$0.GetRecoveryRequest> $request) async {
    return getRecovery($call, await $request);
  }

  $async.Future<$0.GetRecoveryResponse> getRecovery(
      $grpc.ServiceCall call, $0.GetRecoveryRequest request);

  $async.Future<$0.DecideRecoveryResponse> decideRecovery_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.DecideRecoveryRequest> $request) async {
    return decideRecovery($call, await $request);
  }

  $async.Future<$0.DecideRecoveryResponse> decideRecovery(
      $grpc.ServiceCall call, $0.DecideRecoveryRequest request);

  $async.Future<$0.ListAssistantFeedbackResponse> listAssistantFeedback_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListAssistantFeedbackRequest> $request) async {
    return listAssistantFeedback($call, await $request);
  }

  $async.Future<$0.ListAssistantFeedbackResponse> listAssistantFeedback(
      $grpc.ServiceCall call, $0.ListAssistantFeedbackRequest request);

  $async.Future<$0.GetAssistantStatsResponse> getAssistantStats_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetAssistantStatsRequest> $request) async {
    return getAssistantStats($call, await $request);
  }

  $async.Future<$0.GetAssistantStatsResponse> getAssistantStats(
      $grpc.ServiceCall call, $0.GetAssistantStatsRequest request);

  $async.Future<$0.GetFailuresResponse> getFailures_Pre($grpc.ServiceCall $call,
      $async.Future<$0.GetFailuresRequest> $request) async {
    return getFailures($call, await $request);
  }

  $async.Future<$0.GetFailuresResponse> getFailures(
      $grpc.ServiceCall call, $0.GetFailuresRequest request);

  $async.Future<$0.GetFailureLogsResponse> getFailureLogs_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetFailureLogsRequest> $request) async {
    return getFailureLogs($call, await $request);
  }

  $async.Future<$0.GetFailureLogsResponse> getFailureLogs(
      $grpc.ServiceCall call, $0.GetFailureLogsRequest request);

  $async.Future<$0.ListSuggestedQuotesResponse> listSuggestedQuotes_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.ListSuggestedQuotesRequest> $request) async {
    return listSuggestedQuotes($call, await $request);
  }

  $async.Future<$0.ListSuggestedQuotesResponse> listSuggestedQuotes(
      $grpc.ServiceCall call, $0.ListSuggestedQuotesRequest request);

  $async.Future<$0.DecideQuoteResponse> decideQuote_Pre($grpc.ServiceCall $call,
      $async.Future<$0.DecideQuoteRequest> $request) async {
    return decideQuote($call, await $request);
  }

  $async.Future<$0.DecideQuoteResponse> decideQuote(
      $grpc.ServiceCall call, $0.DecideQuoteRequest request);

  $async.Future<$0.ListTicketsResponse> listTickets_Pre($grpc.ServiceCall $call,
      $async.Future<$0.ListTicketsRequest> $request) async {
    return listTickets($call, await $request);
  }

  $async.Future<$0.ListTicketsResponse> listTickets(
      $grpc.ServiceCall call, $0.ListTicketsRequest request);

  $async.Future<$0.GetTicketFilesResponse> getTicketFiles_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.GetTicketFilesRequest> $request) async {
    return getTicketFiles($call, await $request);
  }

  $async.Future<$0.GetTicketFilesResponse> getTicketFiles(
      $grpc.ServiceCall call, $0.GetTicketFilesRequest request);

  $async.Future<$0.AnswerTicketResponse> answerTicket_Pre(
      $grpc.ServiceCall $call,
      $async.Future<$0.AnswerTicketRequest> $request) async {
    return answerTicket($call, await $request);
  }

  $async.Future<$0.AnswerTicketResponse> answerTicket(
      $grpc.ServiceCall call, $0.AnswerTicketRequest request);
}
