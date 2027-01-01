// An AI assistant connected to a peer's account the way a real one is: it
// registers itself (OAuth dynamic registration), the peer allows it (the
// /connect page's own RPC, with a PKCE challenge), and it trades the code
// for a token. Then it calls the MCP tools over HTTP, as Claude does.
//
// The backend is at 127.0.0.1, on the app's own port: its HTTP routes
// (/api/oauth/*, /api/mcp) share the port with gRPC.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:grpc/grpc.dart';
import 'package:schlift/gen/workout/v1/assistant.pbgrpc.dart';
import 'package:schlift/main.dart' show serverPort;

import 'api.dart';

/// A tool's answer: its JSON, and whether the tool refused.
typedef ToolAnswer = ({Map<String, dynamic> json, bool refused});

class Assistant {
  Assistant._(this._token, this.name);

  final String _token;

  /// The name it registered with: what the person's app says it came via.
  final String name;

  static final _base = 'http://127.0.0.1:$serverPort';
  static const _redirect = 'http://127.0.0.1:9/callback';

  /// [person]'s assistant called [name], allowed by them.
  static Future<Assistant> connect(
    Api api,
    Peer person, {
    String name = 'Claude',
  }) async {
    final registered = await _post(
      '/api/oauth/register',
      jsonEncode({
        'client_name': name,
        'redirect_uris': [_redirect],
      }),
      contentType: 'application/json',
    );
    final clientId = registered['client_id'] as String;
    final random = Random.secure();
    final verifier = base64Url
        .encode(List<int>.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final answer = await api.assistants.answerConnect(
      AnswerConnectRequest(
        request: ConnectRequest(
          clientId: clientId,
          redirectUri: _redirect,
          codeChallenge: challenge,
          codeChallengeMethod: 'S256',
          state: 'e2e',
        ),
        allow: true,
      ),
      options: CallOptions(
        metadata: {'x-session-token': person.token, ...Api.version},
      ),
    );
    final code = Uri.parse(answer.redirectTo).queryParameters['code']!;
    final tokens = await _post(
      '/api/oauth/token',
      Uri(
        queryParameters: {
          'grant_type': 'authorization_code',
          'code': code,
          'client_id': clientId,
          'redirect_uri': _redirect,
          'code_verifier': verifier,
        },
      ).query,
      contentType: 'application/x-www-form-urlencoded',
    );
    return Assistant._(tokens['access_token'] as String, name);
  }

  /// Calls [tool] with [arguments], as an MCP client does.
  Future<ToolAnswer> call(String tool, Map<String, Object?> arguments) async {
    final reply = await _post(
      '/api/mcp',
      jsonEncode({
        'jsonrpc': '2.0',
        'id': 1,
        'method': 'tools/call',
        'params': {'name': tool, 'arguments': arguments},
      }),
      contentType: 'application/json',
      bearer: _token,
    );
    if (reply['error'] != null) {
      throw StateError('$tool: ${reply['error']}');
    }
    final result = reply['result'] as Map<String, dynamic>;
    final text = ((result['content'] as List).first as Map)['text'] as String;
    final refused = result['isError'] == true;
    final decoded = refused ? null : jsonDecode(text);
    return (
      json: decoded is Map<String, dynamic> ? decoded : {'text': text},
      refused: refused,
    );
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    String body, {
    required String contentType,
    String? bearer,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse('$_base$path'));
      request.headers
        ..set(HttpHeaders.contentTypeHeader, contentType)
        ..set(HttpHeaders.acceptHeader, 'application/json, text/event-stream');
      if (bearer != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
      }
      request.write(body);
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 300) {
        throw StateError('$path: ${response.statusCode} $text');
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } finally {
      client.close();
    }
  }
}
