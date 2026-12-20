import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:grpc/grpc.dart' show CallOptions;
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/workout.pbgrpc.dart';
import 'grpc_client.dart';

class UserServiceWrapper {
  final GrpcClient _client;

  UserServiceWrapper(this._client);

  /// The signed-in user, and what the server lets the app do.
  Future<GetUserResponse> getMe() => retryReadAfterReconnect(
    operation: 'GetUser',
    resetChannel: _client.resetChannel,
    rpc: () => _client.userService.getUser(GetUserRequest()),
  );

  /// The signed-in user.
  Future<User?> getUser() async {
    final response = await getMe();
    return response.hasUser() ? response.user : null;
  }

  Future<User> updateMyProfile({
    required String profileEmoji,
    required String profileColorHex,
    double? bodyWeightKg,
  }) async {
    final response = await _client.userService.updateMyProfile(
      UpdateMyProfileRequest(
        profileEmoji: profileEmoji,
        profileColorHex: profileColorHex,
        bodyWeightKg: bodyWeightKg != null && bodyWeightKg > 0
            ? bodyWeightKg.toDouble()
            : null,
      ),
    );
    return response.user;
  }

  /// Set the body weight: one the user typed ([measuredAt] null) is set
  /// now and always counts; one read from Health is set when Health
  /// measured it, and the server takes it only if that is after the weight
  /// the user has.
  Future<User> updateMyBodyWeight({
    required double bodyWeightKg,
    DateTime? measuredAt,
  }) async {
    final response = await _client.userService.updateMyProfile(
      UpdateMyProfileRequest(
        bodyWeightKg: bodyWeightKg,
        bodyWeightMeasuredAtMs: measuredAt == null
            ? null
            : Int64(measuredAt.millisecondsSinceEpoch),
      ),
    );
    return response.user;
  }

  /// Send a bug or a feature request, with the app's recent log and a photo
  /// (a small JPEG) if there is one.
  /// The number of the ticket it became.
  Future<int> reportBug({
    required String title,
    required String body,
    required String logs,
    Uint8List? photo,
  }) async {
    final response = await _client.userService.reportBug(
      ReportBugRequest(title: title, body: body, logs: logs, photo: photo),
      // The log and photo go up with it, maybe over a slow connection.
      options: CallOptions(timeout: const Duration(seconds: 45)),
    );
    return response.ticketId.toInt();
  }

  /// Suggest a motivational quote.
  Future<void> suggestQuote(String text) =>
      _client.userService.suggestQuote(SuggestQuoteRequest(text: text));

  /// The quotes this person suggested, newest first.
  Future<List<Quote>> myQuotes() => retryReadAfterReconnect(
    operation: 'ListMyQuotes',
    resetChannel: _client.resetChannel,
    rpc: () async =>
        (await _client.userService.listMyQuotes(ListMyQuotesRequest())).quotes,
  );

  /// Everyone's accepted quotes.
  Future<ListQuotesResponse> quotes() => retryReadAfterReconnect(
    operation: 'ListQuotes',
    resetChannel: _client.resetChannel,
    rpc: () => _client.userService.listQuotes(ListQuotesRequest()),
  );

  /// The photo sent with one of their tickets; empty for none.
  Future<Uint8List> myTicketPhoto(int ticket) => retryReadAfterReconnect(
    operation: 'GetMyTicketPhoto',
    resetChannel: _client.resetChannel,
    rpc: () async => Uint8List.fromList(
      (await _client.userService.getMyTicketPhoto(
        GetMyTicketPhotoRequest(ticketId: Int64(ticket)),
      )).photo,
    ),
  );

  /// The bugs and feature requests this person sent, newest first, with
  /// what came back.
  Future<List<Ticket>> myTickets() => retryReadAfterReconnect(
    operation: 'ListMyTickets',
    resetChannel: _client.resetChannel,
    rpc: () async => (await _client.userService.listMyTickets(
      ListMyTicketsRequest(),
    )).tickets,
  );
}
